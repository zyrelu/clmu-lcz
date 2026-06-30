#!/usr/bin/env python3
"""Build LCZ85 + U-Surf 1 km overlay surfdata for six UCformer cities."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "build_city_lcz_surface.py"
OUT_DIR = SCRIPT.parent / "case_cesm_lcz"
CITIES = ["London", "Newyork", "Shanghai", "Singapore", "SaoP", "Rome"]


def main() -> int:
    for city in CITIES:
        summary = OUT_DIR / f"{city}_lcz85_usurf_surface_summary.json"
        cmd = [
            sys.executable,
            str(SCRIPT),
            "--city", city,
            "--param-source", "lcz85-usurf1km",
            "--summary-json", str(summary),
        ]
        print("Running:", " ".join(cmd))
        subprocess.run(cmd, check=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
