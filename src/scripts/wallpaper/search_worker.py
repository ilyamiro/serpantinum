#!/usr/bin/env python3
import argparse
import concurrent.futures
import http.client
import json
import os
import re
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

import get_ddg_links

USER_AGENT = get_ddg_links.USER_AGENT
STOP_EVENT = threading.Event()
THREAD_LOCAL = threading.local()
SSL_CONTEXT = ssl.create_default_context()


def handle_signal(_signum, _frame):
    STOP_EVENT.set()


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
        except Exception:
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
            except Exception:
                drop_host_conn(parsed.scheme, parsed.hostname, parsed.port)
                if attempt == 1:
                    return None
        else:
            return None
    return None


def emit_event(payload):
    try:
        sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        STOP_EVENT.set()


def wait_control(control_file):
    if STOP_EVENT.is_set():
        return False
    return get_ddg_links.wait_if_paused(control_file)


def iter_wallhaven_results(query, run_dir, status_out, max_results=80):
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
            if STOP_EVENT.is_set() or emitted >= max_results:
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
    except Exception:
        if emitted == 0:
            status_out["state"] = "error"
    finally:
        if proc is not None:
            try:
                proc.terminate()
                proc.wait(timeout=2)
            except Exception:
                try:
                    proc.kill()
                except Exception:
                    pass
    if "state" not in status_out:
        status_out["state"] = "done" if emitted > 0 else "empty"


def write_meta_atomic(meta_path, session_id, items):
    tmp_path = f"{meta_path}.tmp.{os.getpid()}"
    payload = {"sessionId": session_id, "items": items}
    try:
        with open(tmp_path, "w", encoding="utf-8") as f:
            json.dump(payload, f, ensure_ascii=False)
        os.replace(tmp_path, meta_path)
    except Exception:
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
    return candidate, raw, ext


def run_search(args):
    os.makedirs(args.search_dir, exist_ok=True)
    os.makedirs(args.cache_dir, exist_ok=True)
    os.makedirs(args.run_dir, exist_ok=True)

    control_file = os.path.join(args.run_dir, "ddg_search_control")
    map_file = os.path.join(args.cache_dir, "search_map.txt")
    meta_file = os.path.join(args.cache_dir, "search_meta.json")
    session_file = os.path.join(args.cache_dir, "current_search_session")

    clear_previous_cache(args.search_dir, args.cache_dir)

    with open(session_file, "w", encoding="utf-8") as f:
        f.write(f"{args.session}\n")
    with open(control_file, "w", encoding="utf-8") as f:
        f.write("run\n")

    emit_event({"type": "status", "state": "searching", "sessionId": args.session})

    status_out = {}
    if args.provider == "wallhaven":
        source_iter = iter_wallhaven_results(args.query, args.run_dir, status_out, max_results=args.max_results)
    else:
        source_iter = get_ddg_links.iter_ddg_results(
            args.query,
            screen_w=args.width,
            screen_h=args.height,
            max_results=args.max_results,
            max_pages=args.max_pages,
            control_file=control_file,
            status_out=status_out,
        )

    saved_items = []
    item_index = 0
    unsaved_meta = 0
    max_workers = 12
    max_in_flight = 16
    pid = os.getpid()

    def handle_completed(done_futures):
        nonlocal item_index, unsaved_meta
        for fut in done_futures:
            if STOP_EVENT.is_set() or get_ddg_links.get_state(control_file) == "stop":
                STOP_EVENT.set()
                return
            try:
                res = fut.result()
            except Exception:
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
            except Exception:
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
            unsaved_meta += 1
            emit_event({"type": "item", "sessionId": args.session, "item": record})
            if unsaved_meta >= 8:
                write_meta_atomic(meta_file, args.session, saved_items)
                unsaved_meta = 0

    pool = concurrent.futures.ThreadPoolExecutor(max_workers=max_workers)
    in_flight = set()
    try:
        for cand in source_iter:
            if not wait_control(control_file):
                STOP_EVENT.set()
                break
            in_flight.add(pool.submit(download_thumb_task, cand))
            while len(in_flight) >= max_in_flight:
                if STOP_EVENT.is_set() or get_ddg_links.get_state(control_file) == "stop":
                    STOP_EVENT.set()
                    break
                done, in_flight = concurrent.futures.wait(
                    in_flight,
                    timeout=0.5,
                    return_when=concurrent.futures.FIRST_COMPLETED,
                )
                if done:
                    handle_completed(done)
            if STOP_EVENT.is_set():
                break

        while in_flight and not STOP_EVENT.is_set():
            if not wait_control(control_file):
                STOP_EVENT.set()
                break
            done, in_flight = concurrent.futures.wait(
                in_flight,
                timeout=0.5,
                return_when=concurrent.futures.FIRST_COMPLETED,
            )
            if done:
                handle_completed(done)
    finally:
        if STOP_EVENT.is_set():
            for fut in in_flight:
                fut.cancel()
            pool.shutdown(wait=False, cancel_futures=True)
        else:
            pool.shutdown(wait=True)

    write_meta_atomic(meta_file, args.session, saved_items)

    if STOP_EVENT.is_set() or get_ddg_links.get_state(control_file) == "stop":
        return

    final_count = len(saved_items)
    if final_count > 0:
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
    parser.add_argument("--provider", choices=("ddg", "wallhaven"), default="ddg")
    parser.add_argument("--search-dir", required=True)
    parser.add_argument("--cache-dir", required=True)
    parser.add_argument("--run-dir", required=True)
    parser.add_argument("--width", type=int, default=1920)
    parser.add_argument("--height", type=int, default=1080)
    parser.add_argument("--max-results", type=int, default=40)
    parser.add_argument("--max-pages", type=int, default=2)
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
        emit_event({"type": "status", "state": "error", "count": 0})
        os._exit(1)
