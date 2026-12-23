#!/usr/bin/env python3
import traceback
import http.client
import sys, json, time, os
import urllib.request, urllib.parse

QS_RUN_WP = os.environ.get("QS_RUN_WALLPAPER", "/tmp/quickshell/wallpaper")
CONTROL_FILE = os.path.join(QS_RUN_WP, "ddg_search_control")
PAUSE_TIMEOUT = 600
MAX_PAGES = 50

def get_state():
    try:
        with open(CONTROL_FILE, "r") as f:
            return f.read().strip()
    except OSError:
        return "run"

def main():
    if len(sys.argv) < 2:
        return

    query = sys.argv[1].strip()
    headers = {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Accept": "application/json"
    }

    seen_urls = set()
    last_page = MAX_PAGES

    for page in range(1, MAX_PAGES + 1):
        if page > last_page:
            break

        state = get_state()
        if state == "stop":
            break

        paused_at = time.monotonic()
        while state == "pause":
            if time.monotonic() - paused_at >= PAUSE_TIMEOUT:
                sys.exit(0)
            time.sleep(1)
            state = get_state()

        params = {
            "q": query,
            "categories": "111",
            "purity": "100",
            "atleast": "1920x1080",
            "sorting": "relevance",
            "page": str(page)
        }
        url = "https://wallhaven.cc/api/v1/search?" + urllib.parse.urlencode(params)

        data = None
        for _ in range(3):
            try:
                req = urllib.request.Request(url, headers=headers)
                data = json.loads(urllib.request.urlopen(req, timeout=10).read().decode("utf-8"))
                break
            except BrokenPipeError:
                os._exit(0)
            except (OSError, ValueError, http.client.HTTPException):
                time.sleep(2)

        if not data:
            sys.exit(1)

        last_page = int(data.get("meta", {}).get("last_page", page))

        for res in data.get("data", []):
            full = res.get("path")
            thumb = res.get("thumbs", {}).get("large")
            if full and thumb and full not in seen_urls:
                seen_urls.add(full)
                try:
                    sys.stdout.write(f"{thumb}|{full}\n")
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
