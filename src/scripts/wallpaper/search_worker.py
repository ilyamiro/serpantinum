#!/usr/bin/env python3
import traceback
import argparse
import concurrent.futures
import http.client
import json
import os
import queue
import re
import shutil
import signal
import ssl
import subprocess
import sys
import threading
import time
import urllib.parse
import urllib.request

SCRIPT_DIR = os.path.dirname(os.path.realpath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import get_bing_links
import get_ddg_links

USER_AGENT = get_ddg_links.USER_AGENT
STOP_EVENT = threading.Event()
PAUSED_EVENT = threading.Event()
WAKE_EVENT = threading.Event()
PAGES = queue.Queue()
PAGE_TIMEOUT = 30
STATE_LOCK = threading.Lock()
THREAD_LOCAL = threading.local()
SSL_CONTEXT = ssl.create_default_context()
IDLE_TIMEOUT = 600


def handle_signal(_signum, _frame):
    STOP_EVENT.set()
    WAKE_EVENT.set()


def detect_image_ext(data):
    if not data or len(data) < 512:
        return None
    if data[:3] == b"\xff\xd8\xff":
        return "jpg"
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "gif"
    if data[:2] == b"BM":
        return "bmp"
    return None


def get_host_conn(scheme, host, port):
    pool = getattr(THREAD_LOCAL, "conns", None)
    if pool is None:
        pool = {}
        THREAD_LOCAL.conns = pool
    key = (scheme, host, port)
    conn = pool.get(key)
    if conn is not None:
        return conn
    if scheme == "https":
        conn = http.client.HTTPSConnection(host, port or 443, timeout=4, context=SSL_CONTEXT)
    else:
        conn = http.client.HTTPConnection(host, port or 80, timeout=4)
    pool[key] = conn
    return conn


def drop_host_conn(scheme, host, port):
    pool = getattr(THREAD_LOCAL, "conns", None)
    if not pool:
        return
    key = (scheme, host, port)
    conn = pool.pop(key, None)
    if conn is not None:
        try:
            conn.close()
        except OSError:
            pass


def fetch_bytes(url, referer=None, max_redirects=3):
    current = url
    for _ in range(max_redirects + 1):
        if STOP_EVENT.is_set():
            return None
        parsed = urllib.parse.urlsplit(current)
        if parsed.scheme not in ("http", "https") or not parsed.hostname:
            return None
        path = parsed.path or "/"
        if parsed.query:
            path = f"{path}?{parsed.query}"
        headers = {
            "User-Agent": USER_AGENT,
            "Accept": "image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
            "Connection": "keep-alive",
        }
        if referer:
            headers["Referer"] = referer

        for attempt in range(2):
            conn = get_host_conn(parsed.scheme, parsed.hostname, parsed.port)
            try:
                conn.request("GET", path, headers=headers)
                resp = conn.getresponse()
                status = resp.status
                loc = resp.getheader("Location")
                body = resp.read(3 * 1024 * 1024)
                if status in (301, 302, 303, 307, 308) and loc:
                    current = urllib.parse.urljoin(current, loc)
                    break
                if status == 200 and body:
                    return body
                return None
            except (OSError, http.client.HTTPException, ValueError):
                drop_host_conn(parsed.scheme, parsed.hostname, parsed.port)
                if attempt == 1:
                    return None
        else:
            return None
    return None


def full_image_reachable(url, referer=None):
    curl_bin = shutil.which("curl")
    if not curl_bin:
        return True
    for ref in dict.fromkeys((referer or "", "")):
        cmd = [
            curl_bin, "-s", "-f", "-L",
            "--connect-timeout", "8",
            "--max-time", "12",
            "-r", "0-4095",
            "-A", USER_AGENT,
            "-H", "Accept: image/avif,image/webp,image/apng,image/*,*/*;q=0.8",
        ]
        if ref:
            cmd.extend(["-e", ref])
        cmd.append(url)
        try:
            proc = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=15)
        except (OSError, subprocess.SubprocessError):
            return True
        if proc.returncode == 6:
            return False
        if proc.returncode not in (0, 22):
            return True
        head = proc.stdout[:4096]
        if detect_image_ext(head) or (len(head) >= 12 and head[4:8] == b"ftyp"):
            return True
    return False


def emit_event(payload):
    try:
        sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        STOP_EVENT.set()


def is_stopped(control_file):
    if STOP_EVENT.is_set():
        return True
    if get_ddg_links.get_state(control_file) == "stop":
        STOP_EVENT.set()
        WAKE_EVENT.set()
        return True
    return False


def is_paused(control_file):
    return PAUSED_EVENT.is_set() or get_ddg_links.get_state(control_file) == "pause"


def wait_control(control_file):
    if is_stopped(control_file):
        return False
    if not is_paused(control_file):
        return True
    paused_at = time.monotonic()
    while is_paused(control_file):
        if is_stopped(control_file):
            return False
        if time.monotonic() - paused_at >= IDLE_TIMEOUT:
            STOP_EVENT.set()
            return False
        WAKE_EVENT.wait(0.25)
        WAKE_EVENT.clear()
    return not is_stopped(control_file)


def start_stdin_reader(demand_state, default_batch):
    def reader():
        try:
            for raw_line in sys.stdin:
                line = raw_line.strip()
                if not line:
                    continue
                parts = line.split()
                cmd = parts[0].lower()
                if cmd == "stop":
                    STOP_EVENT.set()
                    WAKE_EVENT.set()
                    return
                if cmd == "pause":
                    PAUSED_EVENT.set()
                    WAKE_EVENT.set()
                elif cmd in ("run", "resume"):
                    PAUSED_EVENT.clear()
                    WAKE_EVENT.set()
                elif cmd == "page":
                    try:
                        PAGES.put(json.loads(line[len(cmd):]))
                    except ValueError:
                        PAGES.put(None)
                elif cmd == "more":
                    step = default_batch
                    if len(parts) >= 2:
                        try:
                            step = max(1, min(60, int(parts[1])))
                        except ValueError:
                            step = default_batch
                    with STATE_LOCK:
                        base = max(demand_state["target"], demand_state["saved"])
                        demand_state["target"] = base + step
                    WAKE_EVENT.set()
        except (OSError, ValueError):
            pass
        STOP_EVENT.set()
        WAKE_EVENT.set()

    t = threading.Thread(target=reader, daemon=True)
    t.start()


def iter_wallhaven_results(query, run_dir, status_out, max_results=0):
    script_path = os.path.join(SCRIPT_DIR, "get_wallhaven_links.py")
    env = os.environ.copy()
    env["QS_RUN_WALLPAPER"] = run_dir
    proc = None
    emitted = 0
    try:
        proc = subprocess.Popen(
            [sys.executable, "-u", script_path, query],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            env=env,
        )
        for line in proc.stdout:
            if STOP_EVENT.is_set() or (max_results > 0 and emitted >= max_results):
                break
            line = line.strip()
            if not line or "|" not in line:
                continue
            thumb, full = line.split("|", 1)
            thumb = thumb.strip()
            full = full.strip()
            if not thumb or not full:
                continue
            emitted += 1
            yield {
                "thumb": thumb,
                "image": full,
                "referer": "https://wallhaven.cc/",
                "width": 0,
                "height": 0,
                "title": "",
            }
        else:
            if proc.wait() != 0 and emitted == 0:
                status_out["state"] = "error"
    except (OSError, ValueError):
        if emitted == 0:
            status_out["state"] = "error"
    finally:
        if proc is not None:
            try:
                proc.terminate()
                proc.wait(timeout=2)
            except (subprocess.TimeoutExpired, OSError):
                try:
                    proc.kill()
                except OSError:
                    pass
    if "state" not in status_out:
        status_out["state"] = "done" if emitted > 0 else "empty"


def wait_page(control_file):
    asked_at = time.monotonic()
    while not is_stopped(control_file) and time.monotonic() - asked_at < PAGE_TIMEOUT:
        try:
            return PAGES.get(timeout=0.25)
        except queue.Empty:
            continue
    return None


def iter_plugin_results(session, control_file, status_out):
    seen = set()
    page = 0
    while not is_stopped(control_file):
        page += 1
        emit_event({"type": "page", "page": page, "sessionId": session})
        items = wait_page(control_file)
        if items is None and not seen:
            status_out["state"] = "error"
        found = len(seen)
        for item in items or []:
            key = get_ddg_links.normalize_url(item["image"])
            if key in seen:
                continue
            seen.add(key)
            yield item
        if len(seen) == found:
            return


def iter_web_results(query, screen_w, screen_h, max_pages, control_file, status_out):
    seen = set()
    engines = (get_ddg_links.iter_ddg_results, get_bing_links.iter_bing_results)
    for engine in engines:
        for item in engine(
            query,
            screen_w=screen_w,
            screen_h=screen_h,
            max_results=0,
            max_pages=max_pages,
            control_file=control_file,
            status_out=status_out,
            stop_event=STOP_EVENT,
        ):
            key = get_ddg_links.normalize_url(item["image"])
            if key in seen:
                continue
            seen.add(key)
            yield item
        if STOP_EVENT.is_set() or status_out.get("state") not in ("rate_limited", "error"):
            return


def write_meta_atomic(meta_path, session_id, items):
    tmp_path = f"{meta_path}.tmp.{os.getpid()}"
    payload = {"sessionId": session_id, "items": items}
    try:
        with open(tmp_path, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False)
        os.replace(tmp_path, meta_path)
    except (OSError, TypeError, ValueError) as exc:
        print(f"search_worker: could not write search metadata: {exc}", file=sys.stderr)
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


def clear_previous_cache(search_dir, cache_dir):
    if os.path.isdir(search_dir):
        for entry in os.scandir(search_dir):
            if entry.is_file() or entry.is_symlink():
                try:
                    os.unlink(entry.path)
                except OSError:
                    pass
    for name in ("search_map.txt", "search_meta.json"):
        p = os.path.join(cache_dir, name)
        try:
            os.unlink(p)
        except OSError:
            pass


def download_thumb_task(candidate):
    if STOP_EVENT.is_set():
        return None
    raw = fetch_bytes(candidate["thumb"], referer=candidate.get("referer"))
    ext = detect_image_ext(raw)
    if not ext:
        return None
    if not full_image_reachable(candidate["image"], referer=candidate.get("referer")):
        return None
    return candidate, raw, ext


def run_search(args):
    os.makedirs(args.search_dir, exist_ok=True)
    os.makedirs(args.cache_dir, exist_ok=True)
    os.makedirs(args.run_dir, exist_ok=True)

    meta_dir = args.run_dir or args.cache_dir
    control_file = os.path.join(args.run_dir, "ddg_search_control")
    map_file = os.path.join(meta_dir, "search_map.txt")
    meta_file = os.path.join(meta_dir, "search_meta.json")
    session_file = os.path.join(meta_dir, "current_search_session")

    clear_previous_cache(args.search_dir, meta_dir)

    with open(session_file, "w", encoding="utf-8") as f:
        f.write(f"{args.session}\n")
    with open(control_file, "w", encoding="utf-8") as f:
        f.write("run\n")

    emit_event({"type": "status", "state": "searching", "sessionId": args.session})

    max_saved = max(0, int(args.max_results or 0))
    initial_target = args.batch_size if args.on_demand else max_saved
    if max_saved > 0 and args.on_demand:
        initial_target = min(initial_target, max_saved)

    demand_state = {
        "target": initial_target,
        "saved": 0,
    }
    if args.on_demand:
        start_stdin_reader(demand_state, args.batch_size)

    status_out = {}
    if args.provider == "plugin":
        source_iter = iter_plugin_results(args.session, control_file, status_out)
    elif args.provider == "wallhaven":
        source_iter = iter_wallhaven_results(args.query, args.run_dir, status_out, max_results=0)
    else:
        source_iter = iter_web_results(args.query, args.width, args.height, args.max_pages, control_file, status_out)

    saved_items = []
    item_index = 0
    unsaved_meta = 0
    max_workers = 12
    max_in_flight = 16
    pid = os.getpid()

    def hit_limit():
        return max_saved > 0 and len(saved_items) >= max_saved

    def needed_count():
        if hit_limit():
            return 0
        if not args.on_demand:
            return max_in_flight if max_saved <= 0 else min(max_in_flight, max_saved - len(saved_items))
        with STATE_LOCK:
            target = demand_state["target"]
        if max_saved > 0:
            target = min(target, max_saved)
        return max(0, target - len(saved_items))

    def handle_completed(done_futures):
        nonlocal item_index, unsaved_meta
        for fut in done_futures:
            if is_stopped(control_file) or hit_limit():
                return
            try:
                res = fut.result()
            except Exception as exc:
                print(f"search_worker: candidate fetch failed: {exc}", file=sys.stderr)
                res = None
            if not res:
                continue
            cand, raw, ext = res
            item_index += 1
            filename = f"ddg_{args.session}_{item_index:04d}.{ext}"
            filepath = os.path.join(args.search_dir, filename)
            tmppath = os.path.join(args.search_dir, f".tmp_{pid}_{item_index}")
            try:
                with open(tmppath, "wb") as f:
                    f.write(raw)
                with open(map_file, "a", encoding="utf-8") as mf:
                    mf.write(f"{filename}|{cand['image']}|{cand.get('referer', '')}\n")
                os.replace(tmppath, filepath)
            except OSError as exc:
                print(f"search_worker: could not save {filename}: {exc}", file=sys.stderr)
                try:
                    os.unlink(tmppath)
                except OSError:
                    pass
                continue

            record = {
                "fileName": filename,
                "filePath": filepath,
                "fileUrl": "file://" + urllib.parse.quote(filepath, safe="/"),
                "fullUrl": cand["image"],
                "referer": cand.get("referer", ""),
                "width": int(cand.get("width") or 0),
                "height": int(cand.get("height") or 0),
                "title": cand.get("title") or "",
            }
            saved_items.append(record)
            with STATE_LOCK:
                demand_state["saved"] = len(saved_items)
            unsaved_meta += 1
            emit_event({"type": "item", "sessionId": args.session, "item": record})
            if unsaved_meta >= 8:
                write_meta_atomic(meta_file, args.session, saved_items)
                unsaved_meta = 0

    pool = concurrent.futures.ThreadPoolExecutor(max_workers=max_workers)
    source_gen = iter(source_iter)
    source_exhausted = False
    in_flight = set()
    waiting_emitted = False
    try:
        while not is_stopped(control_file):
            if hit_limit():
                break
            if not wait_control(control_file):
                break

            if args.on_demand and needed_count() <= 0 and not in_flight:
                if source_exhausted or hit_limit():
                    break
                if unsaved_meta > 0:
                    write_meta_atomic(meta_file, args.session, saved_items)
                    unsaved_meta = 0
                if not waiting_emitted:
                    emit_event({
                        "type": "status",
                        "state": "waiting",
                        "count": len(saved_items),
                        "sessionId": args.session,
                    })
                    waiting_emitted = True
                idle_started = time.monotonic()
                while not is_stopped(control_file):
                    if not is_paused(control_file) and needed_count() > 0:
                        break
                    if time.monotonic() - idle_started >= IDLE_TIMEOUT:
                        STOP_EVENT.set()
                        break
                    WAKE_EVENT.wait(0.25)
                    WAKE_EVENT.clear()
                if is_stopped(control_file):
                    break
                waiting_emitted = False
                emit_event({"type": "status", "state": "searching", "sessionId": args.session})

            while not source_exhausted and not is_stopped(control_file) and not is_paused(control_file) and not hit_limit():
                rem = needed_count()
                if rem <= 0:
                    break
                window_limit = min(max_in_flight, rem + 3) if (args.on_demand or max_saved > 0) else max_in_flight
                if len(in_flight) >= window_limit:
                    break
                try:
                    cand = next(source_gen)
                except StopIteration:
                    source_exhausted = True
                    break
                in_flight.add(pool.submit(download_thumb_task, cand))

            if in_flight:
                done, in_flight = concurrent.futures.wait(
                    in_flight,
                    timeout=0.25,
                    return_when=concurrent.futures.FIRST_COMPLETED,
                )
                if done:
                    if not wait_control(control_file):
                        break
                    handle_completed(done)
            elif source_exhausted or hit_limit():
                break
    finally:
        if STOP_EVENT.is_set() or hit_limit():
            for fut in in_flight:
                fut.cancel()
            pool.shutdown(wait=False, cancel_futures=True)
        else:
            pool.shutdown(wait=True)

    if unsaved_meta > 0 or not os.path.isfile(meta_file):
        write_meta_atomic(meta_file, args.session, saved_items)

    if is_stopped(control_file):
        return

    final_count = len(saved_items)
    if status_out.get("state") == "rate_limited":
        final_state = "rate_limited"
    elif final_count > 0:
        final_state = "done"
    else:
        final_state = status_out.get("state", "empty")
        if final_state == "done":
            final_state = "empty"

    emit_event({
        "type": "status",
        "state": final_state,
        "count": final_count,
        "sessionId": args.session,
    })


def parse_args():
    parser = argparse.ArgumentParser()
    parser.add_argument("--query", required=True)
    parser.add_argument("--session", type=int, default=0)
    parser.add_argument("--provider", choices=("ddg", "wallhaven", "plugin"), default="ddg")
    parser.add_argument("--search-dir", required=True)
    parser.add_argument("--cache-dir", required=True)
    parser.add_argument("--run-dir", required=True)
    parser.add_argument("--width", type=int, default=1920)
    parser.add_argument("--height", type=int, default=1080)
    parser.add_argument("--max-results", type=int, default=40)
    parser.add_argument("--max-pages", type=int, default=2)
    parser.add_argument("--batch-size", type=int, default=20)
    parser.add_argument("--on-demand", action="store_true")
    return parser.parse_args()


def main():
    signal.signal(signal.SIGTERM, handle_signal)
    signal.signal(signal.SIGINT, handle_signal)
    args = parse_args()
    run_search(args)


if __name__ == "__main__":
    try:
        main()
    except BrokenPipeError:
        os._exit(0)
    except KeyboardInterrupt:
        os._exit(0)
    except Exception:
        traceback.print_exc()
        emit_event({"type": "status", "state": "error", "count": 0})
        os._exit(1)
