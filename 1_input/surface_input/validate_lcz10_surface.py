#!/usr/bin/env python3

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from netCDF4 import Dataset


REQUIRED_LCZ_VARS = [
    "PCT_URBAN",
    "CANYON_HWR",
    "WTLUNIT_ROOF",
    "WTROAD_PERV",
    "EM_IMPROAD",
    "EM_PERROAD",
    "EM_ROOF",
    "EM_WALL",
    "ALB_IMPROAD_DIR",
    "ALB_ROOF_DIR",
    "ALB_PERROAD_DIR",
    "ALB_WALL_DIR",
    "TK_ROOF",
    "TK_WALL",
    "TK_IMPROAD",
    "CV_ROOF",
    "CV_WALL",
    "CV_IMPROAD",
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Validate that a CLMU surface file uses only LCZ1-10 urban classes.")
    parser.add_argument("surface_file", type=Path)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if not args.surface_file.exists():
        raise FileNotFoundError(f"Surface file not found: {args.surface_file}")

    with Dataset(args.surface_file) as ds:
        dims = ds.dimensions
        if "numurbl" not in dims:
            raise ValueError("Surface file is missing numurbl; it is not an LCZ-enabled urban surface file.")

        numurbl = len(dims["numurbl"])
        if numurbl != 10:
            raise ValueError(f"Expected numurbl=10 for LCZ1-10, found numurbl={numurbl}.")

        missing = [name for name in REQUIRED_LCZ_VARS if name not in ds.variables]
        if missing:
            raise ValueError(f"Surface file is missing required LCZ variables: {missing}")

        if "PCT_OCEAN" not in ds.variables:
            raise ValueError("Surface file is missing PCT_OCEAN (required for CTSM5.2+).")

        pct_urban = np.asarray(ds.variables["PCT_URBAN"][:], dtype=np.float64)
        if pct_urban.shape[0] != 10:
            raise ValueError(f"PCT_URBAN first dimension must be 10, got shape {pct_urban.shape}")

        if not np.isfinite(pct_urban).all():
            raise ValueError("PCT_URBAN contains non-finite values.")

        total_pct = pct_urban.sum(axis=0)
        if np.any(total_pct < 0):
            raise ValueError("PCT_URBAN contains negative totals.")

        if np.any(total_pct > 100.0001):
            raise ValueError("PCT_URBAN total exceeds 100% for at least one point.")

        active_classes = np.where(np.nansum(pct_urban, axis=(1, 2)) > 0)[0] + 1
        if len(active_classes) == 0:
            raise ValueError("No active LCZ classes found in PCT_URBAN.")

        print(f"Validated LCZ surface file: {args.surface_file}")
        print(f"numurbl = {numurbl}")
        print(f"Active LCZ classes = {active_classes.tolist()}")
        print(f"Total urban fraction range = [{float(np.min(total_pct)):.4f}, {float(np.max(total_pct)):.4f}]")


if __name__ == "__main__":
    main()