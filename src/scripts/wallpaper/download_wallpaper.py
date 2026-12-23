#!/usr/bin/env python3
import http.client
import argparse
import json
import os
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request

USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
ACCEPT_HEADER = "image/avif,image/webp,image/apng,image/*,*/*;q=0.8"


def sniff_image_type(path):
    try:
        size = os.path.getsize(path)
        if size < 1024:
            return None
        with open(path, "rb") as f:
            head = f.read(32)
    except OSError:
        return None

    if len(head) < 12:
        return None
    if head[:3] == b"\xff\xd8\xff":
        return "jpg"
    if head[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "webp"
    if head[:2] == b"BM":
        return "bmp"
    if head[4:8] == b"ftyp" and any(b in head[8:16] for b in (b"avif", b"avis", b"heic", b"heix", b"mif1")):
        return "avif"
    return None


def resolve_from_cache(cache_dir, filename):
    if not cache_dir or not filename:
        return "", ""
    meta_path = os.path.join(cache_dir, "search_meta.json")
    if os.path.isfile(meta_path):
        try:
            with open(meta_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            for item in data.get("items", []):
                if item.get("fileName") == filename:
                    return item.get("fullUrl", ""), item.get("referer", "")
        except (OSError, ValueError, AttributeError):
            pass
    map_path = os.path.join(cache_dir, "search_map.txt")
    if os.path.isfile(map_path):
        try:
            with open(map_path, "r", encoding="utf-8") as f:
                for line in f:
                    parts = line.rstrip("\r\n").split("|")
                    if len(parts) >= 2 and parts[0] == filename:
                        return parts[1], parts[2] if len(parts) >= 3 else ""
        except (OSError, ValueError):
            pass
    return "", ""


def download_attempt(url, out_path, referer):
    curl_bin = shutil.which("curl")
    if curl_bin:
        cmd = [
            curl_bin,
            "-sS",
            "-f",
            "-L",
            "--compressed",
            "--connect-timeout",
            "8",
            "--max-time",
            "25",
            "--retry",
            "1",
            "--retry-delay",
            "1",
            "-A",
            USER_AGENT,
            "-H",
            f"Accept: {ACCEPT_HEADER}",
            "-o",
            out_path,
        ]
        if referer:
            cmd.extend(["-e", referer])
        cmd.append(url)
        try:
            proc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=30)
            return proc.returncode == 0
        except (OSError, subprocess.SubprocessError):
            return False

    headers = {"User-Agent": USER_AGENT, "Accept": ACCEPT_HEADER}
    if referer:
        headers["Referer"] = referer
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=25) as resp, open(out_path, "wb") as out:
            shutil.copyfileobj(resp, out)
        return True
    except (OSError, ValueError, http.client.HTTPException):
        return False


def convert_to_jpeg(src_path, conv_path):
    magick = shutil.which("magick")
    if magick:
        proc = subprocess.run([magick, src_path, "-quality", "95", conv_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if proc.returncode == 0 and sniff_image_type(conv_path) == "jpg":
            return True
    convert = shutil.which("convert")
    if convert:
        proc = subprocess.run([convert, src_path, "-quality", "95", conv_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if proc.returncode == 0 and sniff_image_type(conv_path) == "jpg":
            return True
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg:
        proc = subprocess.run([ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", src_path, "-q:v", "2", conv_path], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if proc.returncode == 0 and sniff_image_type(conv_path) == "jpg":
            return True
    return False


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--url", default="")
    parser.add_argument("--referer", default="")
    parser.add_argument("--cache-dir", default="")
    parser.add_argument("--filename", default="")
    parser.add_argument("--dest", required=True)
    args = parser.parse_args()

    url = args.url.strip()
    referer = args.referer.strip()
    if not url:
        cached_url, cached_ref = resolve_from_cache(args.cache_dir, args.filename)
        url = cached_url
        if not referer:
            referer = cached_ref

    if not url:
        sys.exit(1)

    dest_dir = os.path.dirname(os.path.realpath(args.dest))
    os.makedirs(dest_dir, exist_ok=True)

    pid = os.getpid()
    part_path = f"{args.dest}.part.{pid}"
    conv_path = f"{args.dest}.conv.{pid}.jpg"

    parsed = urllib.parse.urlsplit(url)
    origin_ref = f"{parsed.scheme}://{parsed.netloc}/" if parsed.scheme and parsed.netloc else ""
    referers = []
    for r in (referer, origin_ref, ""):
        if r not in referers:
            referers.append(r)

    detected = None
    try:
        for ref in referers:
            try:
                os.unlink(part_path)
            except OSError:
                pass
            if not download_attempt(url, part_path, ref):
                continue
            detected = sniff_image_type(part_path)
            if detected:
                break

        if not detected:
            sys.exit(1)

        if detected in ("webp", "avif"):
            if convert_to_jpeg(part_path, conv_path):
                os.replace(conv_path, args.dest)
            else:
                os.replace(part_path, args.dest)
        else:
            os.replace(part_path, args.dest)

        sys.exit(0)
    finally:
        for p in (part_path, conv_path):
            try:
                os.unlink(p)
            except OSError:
                pass


if __name__ == "__main__":
    main()
