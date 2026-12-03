#!/usr/bin/env python3
import html
import json
import re
import time
import urllib.parse

from get_ddg_links import (
    CONTROL_FILE,
    USER_AGENT,
    DdgHttpClient,
    build_query,
    rank_page,
    wait_if_paused,
)

PAGE_SIZE = 35
MAX_PAGES = 30

ITEM_RE = re.compile(r'\sm="([^"]+)"')
DIMS_RE = re.compile(r'nowrap">\s*(\d+)\s*(?:&#215;|×|x)\s*(\d+)')


def parse_page(body):
    results = []
    for chunk in body.split('class="iusc"')[1:]:
        meta_match = ITEM_RE.search(chunk)
        dims_match = DIMS_RE.search(chunk)
        if not meta_match or not dims_match:
            continue
        try:
            meta = json.loads(html.unescape(meta_match.group(1)))
        except (json.JSONDecodeError, ValueError):
            continue
        results.append({
            "image": meta.get("murl") or "",
            "thumbnail": meta.get("turl") or "",
            "url": meta.get("purl") or "",
            "title": meta.get("t") or "",
            "width": int(dims_match.group(1)),
            "height": int(dims_match.group(2)),
        })
    return results


def iter_bing_results(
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
    aspect = "wide" if target_ar >= 1.0 else "tall"
    page_limit = max_pages if max_pages > 0 else MAX_PAGES

    client = DdgHttpClient()
    headers = {
        "User-Agent": USER_AGENT,
        "Accept": "text/html,application/xhtml+xml,*/*;q=0.8",
        "Accept-Language": "en-US,en;q=0.5",
        "Referer": "https://www.bing.com/images/search?q=" + urllib.parse.quote(query),
    }
    emitted = 0
    rate_limited = False
    had_error = False
    seen_raw = set()
    seen_urls = set()
    seen_titles = set()
    domain_totals = {}

    def is_stopped():
        return stop_event is not None and stop_event.is_set()

    try:
        for page_idx in range(page_limit):
            if is_stopped() or not wait_if_paused(control_file):
                return
            if max_results > 0 and emitted >= max_results:
                return
            if page_idx > 0:
                if stop_event is not None:
                    if stop_event.wait(1.0):
                        return
                else:
                    time.sleep(1.0)

            params = {
                "q": query,
                "first": str(1 + page_idx * PAGE_SIZE),
                "count": str(PAGE_SIZE),
                "qft": f"+filterui:imagesize-wallpaper+filterui:aspect-{aspect}",
                "adlt": "moderate",
                "mmasync": "1",
            }
            url = "https://www.bing.com/images/async?" + urllib.parse.urlencode(params)
            status, body = client.get(url, headers, timeout=12)
            if status in (403, 429):
                rate_limited = True
                return
            if status != 200:
                had_error = True
                return

            raw_results = parse_page(body)
            if not raw_results:
                return
            new_results = [r for r in raw_results if r["image"] and r["image"] not in seen_raw]
            if not new_results:
                return

            ranked = rank_page(
                new_results,
                screen_w,
                screen_h,
                target_ar,
                seen_urls,
                seen_titles,
                domain_totals,
            )
            seen_raw.update(r["image"] for r in new_results)

            for item in ranked:
                if is_stopped():
                    return
                if max_results > 0 and emitted >= max_results:
                    return
                emitted += 1
                yield item
    finally:
        client.close()
        if status_out is not None:
            if emitted > 0:
                status_out["state"] = "done"
            elif rate_limited:
                status_out["state"] = "rate_limited"
            elif had_error:
                status_out["state"] = "error"
            else:
                status_out["state"] = "empty"
