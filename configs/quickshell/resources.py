import json
import os
import sys
import time
from pathlib import Path

GIB = 1024 ** 3
PAGE = os.sysconf("SC_PAGE_SIZE")


def sample():
    with open("/proc/stat") as f:
        ticks = list(map(int, f.readline().split()[1:9]))

    processes = {}

    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue

        try:
            raw = (entry / "stat").read_text(errors="replace")
            end = raw.rfind(")")
            fields = raw[end + 2:].split()
            name = raw[raw.index("(") + 1:end]

            key = (int(entry.name), int(fields[19]))

            processes[key] = (
                name,
                int(fields[11]) + int(fields[12]),
                max(0, int(fields[21])) * PAGE,
            )

        except (OSError, ValueError, IndexError):
            continue

    return sum(ticks), ticks[3] + ticks[4], processes


def temperature():
    for label in Path("/sys/class/hwmon").glob("hwmon*/temp*_label"):
        try:
            if (
                label.read_text().strip().startswith("Package id")
                and (label.parent / "name").read_text().strip() == "coretemp"
            ):
                sensor = label.with_name(
                    label.name.replace("_label", "_input")
                )

                return round(int(sensor.read_text()) / 1000, 1)

        except (OSError, ValueError):
            pass

    return None


def memory():
    values = {}

    for line in Path("/proc/meminfo").read_text().splitlines():
        key, value = line.split(":", 1)
        values[key] = int(value.split()[0]) * 1024

    total = values["MemTotal"]
    available = values["MemAvailable"]
    swap = values["SwapTotal"]

    return (
        total / GIB,
        available / GIB,
        (swap - values["SwapFree"]) / GIB,
        swap / GIB,
    )


def storage(path):
    try:
        stat = os.statvfs(path)

        total = stat.f_blocks * stat.f_frsize
        used = (stat.f_blocks - stat.f_bfree) * stat.f_frsize
        available = stat.f_bavail * stat.f_frsize

        return {
            "used": used / GIB,
            "total": total / GIB,
            "percent": 100 * used / max(1, used + available),
        }

    except OSError:
        return None


def zram():
    total = 0
    found = False

    for path in Path("/sys/block").glob("zram*/mm_stat"):
        try:
            total += int(path.read_text().split()[2])
            found = True

        except (OSError, ValueError, IndexError):
            pass

    return total / GIB if found else None


def snapshot(previous, current):
    total, idle, processes = current

    delta = max(1, total - previous[0])

    cpu = max(
        0,
        min(100, 100 * (delta - (idle - previous[1])) / delta),
    )

    rows = []

    for key, (name, ticks, rss) in processes.items():
        if rss <= 0:
            continue

        old = previous[2].get(key)

        usage = (
            100 * max(0, ticks - old[1]) / delta
            if old else 0
        )

        rows.append({
            "name": name,
            "pid": key[0],
            "cpu": round(usage, 1),
            "ram": round(rss / 1024 ** 2),
        })

    total_ram, available, swap_used, swap_total = memory()

    return {
        "cpu": round(cpu, 1),
        "temperature": temperature(),

        "ramUsed": total_ram - available,
        "ramTotal": total_ram,
        "ramAvailable": available,

        "swapUsed": swap_used,
        "swapTotal": swap_total,
        "zramMemory": zram(),

        "rootDisk": storage("/"),

        "sharedDisk": (
            storage("/mnt/my-space")
            if os.path.ismount("/mnt/my-space")
            else None
        ),

        "topCpu": sorted(
            rows,
            key=lambda p: (p["cpu"], p["ram"]),
            reverse=True,
        )[:5],

        "topRam": sorted(
            rows,
            key=lambda p: p["ram"],
            reverse=True,
        )[:5],
    }


previous = sample()

while True:
    time.sleep(2)

    current = sample()

    print(
        json.dumps(snapshot(previous, current)),
        flush=True,
    )

    previous = current

    if "--once" in sys.argv:
        break
