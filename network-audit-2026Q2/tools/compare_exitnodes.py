#!/usr/bin/env python3
from __future__ import annotations

import csv
import json
import statistics
import sys
from pathlib import Path


def mean(values: list[float]) -> float:
    return statistics.mean(values) if values else 0.0


def load_speed_rows(csv_path: Path) -> list[dict[str, str]]:
    with csv_path.open(newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def parse_float(value: str) -> float | None:
    try:
        return float(value)
    except (TypeError, ValueError):
        return None


def summarize(rows: list[dict[str, str]], scenario: str) -> dict[str, float]:
    filtered = [r for r in rows if r.get("scenario") == scenario]
    downloads = [v for v in (parse_float(r.get("download_mbps", "")) for r in filtered) if v is not None]
    uploads = [v for v in (parse_float(r.get("upload_mbps", "")) for r in filtered) if v is not None]
    pings = [v for v in (parse_float(r.get("ping_ms", "")) for r in filtered) if v is not None]
    jitters = [v for v in (parse_float(r.get("jitter_ms", "")) for r in filtered) if v is not None]
    return {
        "count": float(len(filtered)),
        "valid_download_count": float(len(downloads)),
        "valid_upload_count": float(len(uploads)),
        "valid_ping_count": float(len(pings)),
        "valid_jitter_count": float(len(jitters)),
        "download_mean_mbps": mean(downloads),
        "upload_mean_mbps": mean(uploads),
        "ping_mean_ms": mean(pings),
        "jitter_mean_ms": mean(jitters),
    }


def bottleneck_hint(data: dict[str, dict[str, float]]) -> str:
    direct = data.get("5g_direct", {})
    rpi = data.get("5g_exit_rpi", {})
    mini = data.get("5g_exit_minipc", {})

    if not direct or not rpi or not mini:
        return "insufficient_data"

    direct_n = int(direct.get("valid_download_count", 0))
    rpi_n = int(rpi.get("valid_download_count", 0))
    mini_n = int(mini.get("valid_download_count", 0))
    if min(direct_n, rpi_n, mini_n) < 2:
        return "insufficient_data"

    direct_dl = direct.get("download_mean_mbps", 0.0)
    rpi_dl = rpi.get("download_mean_mbps", 0.0)
    mini_dl = mini.get("download_mean_mbps", 0.0)

    if direct_dl <= 0:
        return "insufficient_data"

    rpi_ratio = rpi_dl / direct_dl
    mini_ratio = mini_dl / direct_dl

    if rpi_ratio < 0.35 and mini_ratio < 0.35:
        return "likely_access_or_overlay_limit"
    if rpi_ratio < mini_ratio * 0.7:
        return "rpi_node_processing_or_path_weaker"
    if mini_ratio < rpi_ratio * 0.7:
        return "mini_node_processing_or_path_weaker"
    return "close_performance_check_segment_c_details"


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: compare_exitnodes.py <iphone_speedtest_csv>")
        return 1

    csv_path = Path(sys.argv[1])
    if not csv_path.exists():
        print(f"File not found: {csv_path}")
        return 1

    rows = load_speed_rows(csv_path)
    scenarios = [
        "5g_direct",
        "5g_tailscale_no_exit",
        "5g_exit_rpi",
        "5g_exit_minipc",
    ]

    result = {scenario: summarize(rows, scenario) for scenario in scenarios}
    result["bottleneck_hint"] = {"value": bottleneck_hint(result)}

    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
