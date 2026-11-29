#!/usr/bin/env python3
"""Bounded, content-free macOS client CPU/RSS sampling for developer baselines.

100% CPU means one fully occupied core. RSS samples cover only this process;
WebKit, VideoToolbox services and total GPU memory are outside this measurement.
"""

import argparse
from dataclasses import dataclass
from datetime import datetime
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import time


CLIENT_SUFFIX = "/MacOS Spice Client.app/Contents/MacOS/MacOS Spice Client"
TIME_PATTERN = re.compile(r"(?:(\d+)-)?(?:(\d+):)?(\d+):(\d+(?:\.\d+)?)\Z")
MAX_SAMPLES = 1502  # 300 seconds / 0.2 seconds, plus endpoints.


class SamplingError(Exception):
    """Fixed diagnostic text only; raw process fields must not escape."""


def parse_cpu_time(value):
    """Parse ps cumulative [days-][hours:]minutes:seconds[.fraction]."""
    if len(value) > 64:
        raise SamplingError("Invalid cumulative CPU time.")
    match = TIME_PATTERN.fullmatch(value)
    if not match:
        raise SamplingError("Invalid cumulative CPU time.")
    days, hours, minutes, seconds = match.groups()
    seconds = float(seconds)
    if seconds >= 60 or (hours is not None and int(minutes) >= 60):
        raise SamplingError("Invalid cumulative CPU time.")
    if days is not None and (hours is None or int(hours) >= 24):
        raise SamplingError("Invalid cumulative CPU time.")
    total = int(days or 0) * 86400 + int(hours or 0) * 3600 + int(minutes) * 60 + seconds
    if not math.isfinite(total):
        raise SamplingError("Invalid cumulative CPU time.")
    return total


@dataclass(frozen=True)
class Sample:
    pid: int
    birth: str
    executable: str
    cpu_seconds: float
    rss_kib: int

    @property
    def identity(self):
        return self.pid, self.birth, self.executable


def parse_sample(output):
    if len(output) > 16_384:
        raise SamplingError("Invalid process sample.")
    rows = output.strip().splitlines()
    if len(rows) != 1:
        raise SamplingError("Target process is unavailable.")
    parts = rows[0].split(None, 8)
    if len(parts) != 9:
        raise SamplingError("Invalid process sample.")
    try:
        pid = int(parts[0])
        birth = " ".join(parts[1:6])
        datetime.strptime(birth, "%a %b %d %H:%M:%S %Y")
        cpu = parse_cpu_time(parts[6])
        rss = int(parts[7])
    except (ValueError, OverflowError):
        raise SamplingError("Invalid process sample.") from None
    executable = parts[8]
    if pid <= 0 or rss < 0 or not executable.endswith(CLIENT_SUFFIX):
        raise SamplingError("Target is not the expected client executable.")
    return Sample(pid, birth, executable, cpu, rss)


def read_sample(pid):
    try:
        result = subprocess.run(
            ["/bin/ps", "-ww", "-p", str(pid), "-o", "pid=", "-o", "lstart=",
             "-o", "time=", "-o", "rss=", "-o", "comm="],
            text=True, capture_output=True, check=False, timeout=5,
            env={**os.environ, "LC_ALL": "C"},
        )
    except (OSError, subprocess.TimeoutExpired):
        raise SamplingError("Unable to query target process.") from None
    if result.returncode != 0:
        raise SamplingError("Target process is unavailable.")
    sample = parse_sample(result.stdout)
    if sample.pid != pid:
        raise SamplingError("Target process identity changed.")
    return sample


def collect(pid, seconds, interval, *, reader=read_sample, clock=time.monotonic, sleeper=time.sleep):
    if pid <= 0 or not math.isfinite(seconds) or not 0 < seconds <= 300:
        raise SamplingError("PID must be positive and duration must be within 0–300 seconds.")
    if not math.isfinite(interval) or not 0.2 <= interval <= 10:
        raise SamplingError("Sampling interval must be within 0.2–10 seconds.")
    first = reader(pid)
    if first.pid != pid or not first.executable.endswith(CLIENT_SUFFIX):
        raise SamplingError("Target is not the expected client executable.")
    started = clock()
    previous_cpu = first.cpu_seconds
    rss_sum = first.rss_kib
    rss_max = first.rss_kib
    count = 1
    elapsed = 0
    while elapsed < seconds:
        if count >= MAX_SAMPLES:
            raise SamplingError("Sampling limit reached.")
        sleeper(min(interval, seconds - elapsed))
        sample = reader(pid)
        sampled_at = clock()
        if sample.identity != first.identity:
            raise SamplingError("Target process identity changed.")
        if sample.cpu_seconds < previous_cpu:
            raise SamplingError("Cumulative CPU time moved backwards.")
        if sampled_at <= started + elapsed:
            raise SamplingError("Monotonic sample clock did not advance.")
        elapsed = sampled_at - started
        previous_cpu = sample.cpu_seconds
        rss_sum += sample.rss_kib
        rss_max = max(rss_max, sample.rss_kib)
        count += 1
    cpu_delta = previous_cpu - first.cpu_seconds
    return {
        "format": "client-process-measurements-v1",
        "scope": "client process only; excludes auxiliary services and total GPU memory",
        "elapsedSeconds": elapsed,
        "sampleCount": count,
        "cpuSeconds": cpu_delta,
        "cpuPercentOneCore": 100 * cpu_delta / elapsed,
        "rssMeanKiB": rss_sum / count,
        "rssSampledMaxKiB": rss_max,
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pid", type=int, required=True)
    parser.add_argument("--seconds", type=float, default=60)
    parser.add_argument("--interval", type=float, default=1)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    if sys.platform != "darwin":
        parser.error("This sampler requires macOS.")
    try:
        report = collect(args.pid, args.seconds, args.interval)
        # Never overwrite an earlier measurement, including through a symlink.
        with args.output.open("x", encoding="utf-8") as output:
            json.dump(report, output, indent=2, allow_nan=False)
            output.write("\n")
    except SamplingError as error:
        print(str(error), file=sys.stderr)
        return 1
    except OSError:
        print("Unable to create measurement report.", file=sys.stderr)
        return 1
    print("Process measurement complete.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
