#!/usr/bin/env python3
import zlib
import traceback
import gzip
import http.client
import json
import os
import re
import ssl
import sys
import time
import urllib.parse

QS_RUN_WP = os.environ.get("QS_RUN_WALLPAPER", "/tmp/quickshell/wallpaper")
CONTROL_FILE = os.path.join(QS_RUN_WP, "ddg_search_control")
PAUSE_TIMEOUT = 600
USER_AGENT = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
SSL_CONTEXT = ssl.create_default_context()

BLOCKED_DOMAINS = (
    "shutterstock.com",
    "gettyimages.com",
    "alamy.com",
    "dreamstime.com",
    "istockphoto.com",
    "123rf.com",
    "depositphotos.com",
    "vecteezy.com",
    "freepik.com",
    "pinterest.com",
    "pinimg.com",
    "stock.adobe.com",
    "canstockphoto.com",
    "bigstockphoto.com",
    "pond5.com",
    "ftcdn.net",
    "plus.unsplash.com",
    "canva.com",
    "redbubble.net",
    "etsy.com",
    "etsystatic.com",
    "amazon.com",
    "media-amazon.com",
    "ebayimg.com",
    "walmartimages.com",
)

PREFERRED_DOMAINS = (
    "images.unsplash.com",
    "w.wallhaven.cc",
    "images.pexels.com",
    "4kwallpapers.com",
    "images.hdqwalls.com",
    "uhdpaper.com",
    "wallpaperswide.com",
    "alphacoders.com",
    "i.redd.it",
    "cdn.pixabay.com",
    "raw.githubusercontent.com",
    "rare-gallery.com",
    "wallpapershome.com",
    "hdwallpapers.in",
)

NOISY_DOMAINS = (
    "wallpapercave.com",
    "wallpaperaccess.com",
    "wallpapersafari.com",
    "wallpaperbat.com",
    "wallpaperdog.com",
    "peakpx.com",
)

BAD_PATH_MARKERS = (
    "watermark",
    "/thumbnails/",
    "/thumb/",
    "shutterstock",
    "gettyimages",
    "istockphoto",
)

BAD_EXTENSIONS = (".gif", ".svg", ".ico")


def get_state(control_file=CONTROL_FILE):
    try:
        with open(control_file, "r", encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return "run"


def wait_if_paused(control_file=CONTROL_FILE):
    state = get_state(control_file)
    if state == "stop":
        return False
    paused_at = time.monotonic()
    while state == "pause":
        if time.monotonic() - paused_at >= PAUSE_TIMEOUT:
            return False
        time.sleep(0.5)
        state = get_state(control_file)
        if state == "stop":
            return False
    return True


def build_query(raw_query):
    cleaned = " ".join(raw_query.strip().split())
    if not cleaned:
        return ""
    if re.search(r"\bwallpapers?\b", cleaned, re.IGNORECASE):
        return cleaned
    return f"{cleaned} wallpaper"


def domain_matches(host, domain_list):
    for d in domain_list:
        if host == d or host.endswith("." + d):
            return True
    return False


def normalize_url(url):
    try:
        parsed = urllib.parse.urlsplit(url)
    except ValueError:
        return url
    host = parsed.netloc.lower()
    if host.startswith("www."):
        host = host[4:]
    path = parsed.path
    has_img_ext = bool(re.search(r"\.(jpe?g|png|webp|bmp)$", path, re.IGNORECASE))
    if has_img_ext:
        return f"{host}{path}"
    query_pairs = urllib.parse.parse_qsl(parsed.query, keep_blank_values=False)
    filtered = [(k, v) for k, v in query_pairs if not k.lower().startswith("utm_")]
    q = urllib.parse.urlencode(filtered)
    return f"{host}{path}?{q}" if q else f"{host}{path}"


def normalize_title(title):
    return re.sub(r"[^a-z0-9]+", "", (title or "").lower())


def parse_host(url):
    try:
        host = urllib.parse.urlsplit(url).netloc.lower()
        return host[4:] if host.startswith("www.") else host
    except ValueError:
        return ""


def score_candidate(res, screen_w, screen_h, target_ar, pos=0):
    width = int(res.get("width") or 0)
    height = int(res.get("height") or 0)
    image_url = res.get("image") or ""
    thumb_url = res.get("thumbnail") or ""
    if not image_url or not thumb_url or width <= 0 or height <= 0:
        return None

    is_landscape = target_ar >= 1.0
    ar = width / float(height)
    if is_landscape:
        max_ar = 3.6 if target_ar >= 2.1 else 2.65
        if width < 1920 or height < 1080 or width <= height or ar < 1.25 or ar > max_ar:
            return None
    else:
        if height < 1920 or width < 1080 or height <= width or ar < 0.38 or ar > 0.8:
            return None

    host = parse_host(image_url)
    if not host or domain_matches(host, BLOCKED_DOMAINS):
        return None

    lower_path = urllib.parse.urlsplit(image_url).path.lower()
    if any(lower_path.endswith(ext) for ext in BAD_EXTENSIONS):
        return None
    lower_url = image_url.lower()
    if any(marker in lower_url for marker in BAD_PATH_MARKERS):
        return None

    long_side = max(width, height)
    short_side = min(width, height)

    score = max(0.0, 40.0 - pos * 0.5)
    if long_side >= 3840 and short_side >= 2160:
        score += 4.0
    elif long_side >= 2560 and short_side >= 1440:
        score += 2.0

    ar_diff = abs(ar - target_ar)
    score += 15.0 * max(0.0, 1.0 - ar_diff / 0.5)

    enc = (res.get("encoding_format") or "").lower()
    if enc == "png" or lower_path.endswith(".png"):
        score += 2.0
    elif enc in ("jpeg", "jpg") or lower_path.endswith((".jpg", ".jpeg")):
        score += 1.0

    if domain_matches(host, PREFERRED_DOMAINS):
        score += 5.0
    elif domain_matches(host, NOISY_DOMAINS):
        score -= 6.0

    return {
        "thumb": thumb_url,
        "image": image_url,
        "referer": res.get("url") or f"https://{host}/",
        "width": width,
        "height": height,
        "title": (res.get("title") or "").strip(),
        "host": host,
        "score": score,
    }


def rank_page(raw_results, screen_w, screen_h, target_ar, seen_urls, seen_titles, domain_totals, max_per_domain=10):
    candidates = []
    for pos, res in enumerate(raw_results):
        item = score_candidate(res, screen_w, screen_h, target_ar, pos=pos)
        if not item:
            continue
        norm = normalize_url(item["image"])
        if norm in seen_urls:
            continue
        title_key = normalize_title(item["title"])
        dedupe_title = (title_key, item["width"], item["height"]) if len(title_key) >= 12 else None
        if dedupe_title and dedupe_title in seen_titles:
            continue
        seen_urls.add(norm)
        if dedupe_title:
            seen_titles.add(dedupe_title)
        candidates.append(item)

    candidates.sort(key=lambda x: x["score"], reverse=True)

    page_domain_counts = {}
    diversified = []
    overflow = []
    for item in candidates:
        h = item["host"]
        total_for_host = domain_totals.get(h, 0)
        page_idx = page_domain_counts.get(h, 0)
        if max_per_domain > 0 and page_idx >= max_per_domain:
            overflow.append(item)
            continue
        item["rank_score"] = item["score"] - (10.0 * page_idx) - min(12.0, 1.5 * total_for_host)
        page_domain_counts[h] = page_idx + 1
        diversified.append(item)

    if len(diversified) < 12 and overflow:
        for item in overflow[: 12 - len(diversified)]:
            item["rank_score"] = item["score"] - 40.0
            diversified.append(item)

    diversified.sort(key=lambda x: x["rank_score"], reverse=True)
    for item in diversified:
        h = item["host"]
        domain_totals[h] = domain_totals.get(h, 0) + 1
    return diversified


class DdgHttpClient:
    def __init__(self):
        self.cookies = {}
        self.conns = {}

    def _get_conn(self, scheme, host, port, timeout):
        key = (scheme, host, port)
        conn = self.conns.get(key)
        if conn is not None:
            if conn.sock is not None:
                try:
                    conn.sock.settimeout(timeout)
                except OSError:
                    pass
            return conn
        if scheme == "https":
            conn = http.client.HTTPSConnection(host, port or 443, timeout=timeout, context=SSL_CONTEXT)
        else:
            conn = http.client.HTTPConnection(host, port or 80, timeout=timeout)
        self.conns[key] = conn
        return conn

    def _drop_conn(self, scheme, host, port):
        conn = self.conns.pop((scheme, host, port), None)
        if conn is not None:
            try:
                conn.close()
            except OSError:
                pass

    def close(self):
        for conn in list(self.conns.values()):
            try:
                conn.close()
            except OSError:
                pass
        self.conns.clear()

    def _store_cookies(self, resp):
        for header_val in resp.headers.get_all("Set-Cookie") or ():
            pair = header_val.split(";", 1)[0].strip()
            if "=" in pair:
                k, v = pair.split("=", 1)
                k = k.strip()
                if k:
                    self.cookies[k] = v.strip()

    def get(self, url, headers, timeout=10, max_redirects=3):
        current = url
        for _ in range(max_redirects + 1):
            parsed = urllib.parse.urlsplit(current)
            if parsed.scheme not in ("http", "https") or not parsed.hostname:
                return 0, ""
            path = parsed.path or "/"
            if parsed.query:
                path = f"{path}?{parsed.query}"

            req_headers = dict(headers)
            req_headers.setdefault("Accept-Encoding", "gzip")
            req_headers.setdefault("Connection", "keep-alive")
            if self.cookies:
                req_headers["Cookie"] = "; ".join(f"{k}={v}" for k, v in self.cookies.items())

            for attempt in range(2):
                conn = self._get_conn(parsed.scheme, parsed.hostname, parsed.port, timeout)
                try:
                    conn.request("GET", path, headers=req_headers)
                    resp = conn.getresponse()
                    self._store_cookies(resp)
                    status = resp.status
                    loc = resp.getheader("Location")
                    encoding = (resp.getheader("Content-Encoding") or "").lower()
                    raw = resp.read()
                    if status in (301, 302, 303, 307, 308) and loc:
                        current = urllib.parse.urljoin(current, loc)
                        break
                    if encoding == "gzip" and raw:
                        try:
                            raw = gzip.decompress(raw)
                        except (OSError, EOFError, zlib.error):
                            pass
                    return status, raw.decode("utf-8", errors="replace")
                except (OSError, http.client.HTTPException, ValueError):
                    self._drop_conn(parsed.scheme, parsed.hostname, parsed.port)
                    if attempt == 1:
                        return 0, ""
            else:
                return 0, ""
        return 0, ""


def fetch_vqd(client, query):
    search_url = f"https://duckduckgo.com/?q={urllib.parse.quote(query)}&iar=images&iax=images&ia=images&kp=1"
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8",
        "Accept-Language": "en-US,en;q=0.5",
        "Referer": "https://duckduckgo.com/",
    }
    last_status = 0
    for attempt in range(2):
        status, html = client.get(search_url, headers, timeout=12)
        last_status = status
        if status == 200 and html:
            match = (
                re.search(r'vqd=([0-9a-zA-Z_-]+)', html)
                or re.search(r'vqd[\'"]?\s*[:=]\s*[\'"]([0-9a-zA-Z_-]+)[\'"]', html)
            )
            if match:
                return match.group(1), search_url, 200
        if status in (403, 418):
            break
        if status in (202, 429):
            client.close()
            if attempt == 0:
                time.sleep(1.5)
                continue
            break
        time.sleep(1.0 + attempt)
    return None, search_url, last_status


def build_next_url(next_path, vqd, f_param):
    if next_path.startswith("http://") or next_path.startswith("https://"):
        url = next_path
    elif next_path.startswith("/"):
        url = "https://duckduckgo.com" + next_path
    else:
        url = "https://duckduckgo.com/" + next_path
    if "p=1" not in url:
        url += "&p=1"
    if "vqd=" not in url:
        url += f"&vqd={urllib.parse.quote(vqd)}"
    if "&f=" not in url and "?f=" not in url:
        url += f"&f={urllib.parse.quote(f_param)}"
    return url


def fetch_page(client, url, search_url):
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "application/json, text/javascript, */*; q=0.01",
        "Accept-Language": "en-US,en;q=0.5",
        "Referer": search_url,
    }
    return client.get(url, headers, timeout=12)


def iter_ddg_results(
    raw_query,
    screen_w=1920,
    screen_h=1080,
    max_results=0,
    max_pages=0,
    control_file=CONTROL_FILE,
    status_out=None,
    stop_event=None,
):
    query = build_query(raw_query)
    if not query:
        if status_out is not None:
            status_out["state"] = "empty"
        return

    screen_w = max(1, int(screen_w or 1920))
    screen_h = max(1, int(screen_h or 1080))
    target_ar = screen_w / float(screen_h)
    layout = "Wide" if target_ar >= 1.0 else "Tall"
    primary_f = f",size:Large,,layout:{layout},,"
    fallback_f = f",,,layout:{layout},,"

    client = DdgHttpClient()
    emitted = 0
    rate_limited = False
    had_error = False
    last_page_fetch_at = 0.0

    def is_stopped():
        return stop_event is not None and stop_event.is_set()

    try:
        vqd, search_url, vqd_status = fetch_vqd(client, query)
        if not vqd:
            if vqd_status in (202, 403, 418, 429):
                rate_limited = True
            else:
                had_error = True
            return

        seen_urls = set()
        seen_titles = set()
        domain_totals = {}
        f_param = primary_f
        next_url = None
        used_fallback_filter = False

        page_idx = 0
        while (max_pages <= 0 or page_idx < max_pages) and (max_results <= 0 or emitted < max_results):
            if is_stopped() or not wait_if_paused(control_file):
                return

            if last_page_fetch_at > 0.0:
                gap = 1.5 - (time.monotonic() - last_page_fetch_at)
                if gap > 0.0:
                    if stop_event is not None:
                        if stop_event.wait(gap):
                            return
                    else:
                        time.sleep(gap)

            if next_url:
                url = build_next_url(next_url, vqd, f_param)
            else:
                params = {
                    "l": "us-en",
                    "o": "json",
                    "q": query,
                    "vqd": vqd,
                    "f": f_param,
                    "p": "1",
                    "ex": "-1",
                }
                url = "https://duckduckgo.com/i.js?" + urllib.parse.urlencode(params)

            data = None
            for attempt in range(2):
                if is_stopped():
                    return
                last_page_fetch_at = time.monotonic()
                status, body = fetch_page(client, url, search_url)
                if status == 200 and body:
                    try:
                        parsed = json.loads(body)
                    except json.JSONDecodeError:
                        parsed = None
                    if isinstance(parsed, dict) and "challenge" in parsed:
                        rate_limited = True
                        client.close()
                        if attempt == 0:
                            time.sleep(1.5)
                            continue
                        break
                    if isinstance(parsed, dict):
                        data = parsed
                        break
                if status in (403, 418):
                    rate_limited = True
                    break
                if status in (202, 429):
                    rate_limited = True
                    client.close()
                    if attempt == 0:
                        time.sleep(1.5)
                        continue
                    break
                had_error = True
                if attempt == 0:
                    time.sleep(1.0)

            if not data:
                break

            rate_limited = False
            raw_results = data.get("results", [])
            ranked = rank_page(
                raw_results,
                screen_w,
                screen_h,
                target_ar,
                seen_urls,
                seen_titles,
                domain_totals,
            )

            for item in ranked:
                if is_stopped():
                    return
                if max_results > 0 and emitted >= max_results:
                    break
                emitted += 1
                yield item

            if page_idx == 0 and emitted < 8 and not used_fallback_filter:
                used_fallback_filter = True
                f_param = fallback_f
                next_url = None
                continue

            next_url = data.get("next")
            page_idx += 1
            if not next_url or (max_results > 0 and emitted >= max_results):
                break
    finally:
        client.close()
        if status_out is not None:
            if rate_limited:
                status_out["state"] = "rate_limited"
            elif emitted > 0:
                status_out["state"] = "done"
            elif had_error:
                status_out["state"] = "error"
            else:
                status_out["state"] = "empty"


def main():
    if len(sys.argv) < 2:
        return
    raw_query = sys.argv[1]
    screen_w = int(sys.argv[2]) if len(sys.argv) >= 3 and sys.argv[2].isdigit() else 1920
    screen_h = int(sys.argv[3]) if len(sys.argv) >= 4 and sys.argv[3].isdigit() else 1080
    as_json = os.environ.get("DDG_JSON_OUTPUT") == "1"

    for item in iter_ddg_results(raw_query, screen_w=screen_w, screen_h=screen_h):
        try:
            if as_json:
                sys.stdout.write(json.dumps(item, ensure_ascii=False) + "\n")
            else:
                sys.stdout.write(f"{item['thumb']}|{item['image']}\n")
            sys.stdout.flush()
        except BrokenPipeError:
            os._exit(0)


if __name__ == "__main__":
    try:
        main()
        sys.stdout.flush()
    except BrokenPipeError:
        os._exit(0)
    except KeyboardInterrupt:
        os._exit(1)
    except Exception:
        traceback.print_exc()
        os._exit(1)
