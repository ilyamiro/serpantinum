#!/usr/bin/env python3
import argparse
import glob
import json
import shutil
import subprocess
import sys
import time


def find_busy_percent_file():
    for pattern in (
        "/sys/class/drm/card*/device/gpu_busy_percent",
        "/sys/class/drm/card*/gt/gt*/gpu_busy_percent",
    ):
        for m in sorted(glob.glob(pattern)):
            try:
                with open(m, "r", encoding="utf-8") as fh:
                    int(fh.read().strip())
                return m
            except (OSError, ValueError):
                continue
    return None


def find_rc6_file():
    for pattern in (
        "/sys/class/drm/card*/gt/gt0/rc6_residency_ms",
        "/sys/class/drm/card*/device/drm/card*/gt/gt0/rc6_residency_ms",
        "/sys/class/drm/card*/power/rc6_residency_ms",
    ):
        for m in sorted(glob.glob(pattern)):
            try:
                with open(m, "r", encoding="utf-8") as fh:
                    int(fh.read().strip())
                return m
            except (OSError, ValueError):
                continue
    return None


def read_int(path):
    with open(path, "r", encoding="utf-8") as fh:
        return int(fh.read().strip())


def sample_nvidia():
    if not shutil.which("nvidia-smi"):
        return 0
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=utilization.gpu", "--format=csv,noheader,nounits"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
        ).strip()
        if out:
            return max(0, min(100, int(float(out.splitlines()[0].strip()))))
    except Exception:
        pass
    return 0


def emit(val):
    sys.stdout.write(json.dumps({"gpu": int(max(0, min(100, round(val))))}) + "\n")
    sys.stdout.flush()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--interval", type=float, default=2.0)
    parser.add_argument("--once", action="store_true")
    args = parser.parse_args()
    interval = max(0.25, args.interval)

    busy_file = find_busy_percent_file()
    rc6_file = None if busy_file else find_rc6_file()

    prev_t = None
    prev_rc6 = None
    if rc6_file:
        try:
            prev_rc6 = read_int(rc6_file)
            prev_t = time.monotonic() * 1000.0
            time.sleep(0.12)
        except OSError:
            rc6_file = None

    while True:
        gpu = 0
        if busy_file:
            try:
                gpu = read_int(busy_file)
            except OSError:
                busy_file = find_busy_percent_file()
        elif rc6_file:
            try:
                cur_rc6 = read_int(rc6_file)
                cur_t = time.monotonic() * 1000.0
                if prev_t is not None and prev_rc6 is not None:
                    dt = cur_t - prev_t
                    dr = cur_rc6 - prev_rc6
                    if dt > 0 and dr >= 0:
                        idle_pct = (100.0 * dr) / dt
                        gpu = 100.0 - max(0.0, min(100.0, idle_pct))
                prev_t = cur_t
                prev_rc6 = cur_rc6
            except OSError:
                rc6_file = find_rc6_file()
                prev_t = None
                prev_rc6 = None
        else:
            gpu = sample_nvidia()

        emit(gpu)
        if args.once:
            return
        time.sleep(interval)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
