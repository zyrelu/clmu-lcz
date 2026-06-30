#!/usr/bin/env python3
from __future__ import annotations

import argparse
import glob
import os
import re
from datetime import datetime, timedelta, timezone

import numpy as np
import xarray as xr


DEFAULT_DROP_VARS = {
    "mcdate",
    "mcsec",
    "mdcur",
    "mscur",
    "nstep",
    "date_written",
    "time_written",
    "time_bounds",
}

RAW_H0_NAME_RE = re.compile(r".*\.clm2\.h0\.\d{4}-\d{2}-\d{2}-\d{5}\.nc$")


def find_h0_files(rundir: str, pattern: str) -> list[str]:
    paths = [
        path
        for path in glob.glob(os.path.join(rundir, pattern))
        if RAW_H0_NAME_RE.match(os.path.basename(path))
    ]
    if not paths:
        return []

    def sort_key(path: str) -> tuple[int, int, int, str]:
        base = os.path.basename(path)
        match = re.search(r"(\d{4})-(\d{2})-(\d{2})", base)
        if match:
            return (
                int(match.group(1)),
                int(match.group(2)),
                int(match.group(3)),
                base,
            )
        return (9999, 12, 31, base)

    return sorted(paths, key=sort_key)


def open_and_concat(paths: list[str]) -> tuple[xr.Dataset, list[xr.Dataset]]:
    opened: list[xr.Dataset] = []
    try:
        for path in paths:
            opened.append(xr.open_dataset(path, decode_times=True))
        merged = xr.concat(
            opened,
            dim="time",
            data_vars="minimal",
            coords="minimal",
            compat="override",
            combine_attrs="override",
        )
        return merged, opened
    except Exception:
        for dataset in opened:
            dataset.close()
        raise


def build_hourly_dataset(ds: xr.Dataset, expected_samples_per_hour: int) -> xr.Dataset:
    if "time_bounds" not in ds:
        raise ValueError("Input dataset does not contain time_bounds; cannot aggregate safely.")

    right_edge = ds["time_bounds"].isel(hist_interval=1).rename("time")
    drop_vars = DEFAULT_DROP_VARS.intersection(ds.data_vars)

    time_vars = [
        name
        for name, data in ds.data_vars.items()
        if name not in drop_vars and "time" in data.dims
    ]
    static_vars = [
        name
        for name, data in ds.data_vars.items()
        if name not in drop_vars and "time" not in data.dims
    ]

    timed = ds[time_vars].assign_coords(time=right_edge)
    sample_count = xr.DataArray(
        np.ones(ds.sizes["time"], dtype=np.int16),
        coords={"time": right_edge},
        dims=("time",),
        name="sample_count",
    )

    hourly = timed.resample(time="1h", closed="right", label="right").mean(keep_attrs=True)
    counts = sample_count.resample(time="1h", closed="right", label="right").sum()
    full_bins = counts == expected_samples_per_hour
    hourly = hourly.where(full_bins, drop=True)
    counts = counts.where(full_bins, drop=True).astype(np.int16)

    left_edge = np.array([timestamp - timedelta(hours=1) for timestamp in hourly.time.values], dtype=object)
    right_edge = np.array(list(hourly.time.values), dtype=object)
    hist_interval_coord = ds.coords.get("hist_interval")
    if hist_interval_coord is None:
        hist_interval_coord = xr.DataArray([0, 1], dims=("hist_interval",))

    hourly_bounds = xr.DataArray(
        np.column_stack([left_edge, right_edge]),
        coords={"time": hourly.time, "hist_interval": hist_interval_coord},
        dims=("time", "hist_interval"),
        name="time_bounds",
        attrs=ds["time_bounds"].attrs,
    )

    result = xr.merge([hourly, ds[static_vars], counts.to_dataset(name="sample_count"), hourly_bounds.to_dataset()])
    result.attrs = dict(ds.attrs)
    result.attrs["aggregation"] = "Hourly means from CLM h0 half-hourly means using time_bounds right edge and closed='right' resampling"
    result.attrs["expected_samples_per_hour"] = expected_samples_per_hour
    result.attrs["created"] = datetime.now(timezone.utc).isoformat()
    result.attrs["note"] = "Partial edge bins were dropped. Hour labels mark the right edge of each 1-hour interval."
    result["time"].attrs = dict(ds["time"].attrs)
    result["time"].attrs["bounds"] = "time_bounds"
    calendar = ds["time"].encoding.get("calendar", ds["time"].attrs.get("calendar", "standard"))
    units = f"hours since {left_edge[0].strftime('%Y-%m-%d %H:%M:%S')}"
    result["time"].encoding = {"units": units, "calendar": calendar}
    result["time_bounds"].encoding = {"units": units, "calendar": calendar}
    return result


def build_encoding(ds: xr.Dataset) -> dict[str, dict[str, int]]:
    encoding: dict[str, dict[str, int]] = {}
    for name, data in ds.data_vars.items():
        if data.dtype.kind != "O":
            encoding[name] = {"zlib": True, "complevel": 4}
    return encoding


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Aggregate CLM h0 history files to hourly NetCDF")
    parser.add_argument("--rundir", required=True, help="CESM run directory containing clm2.h0 files")
    parser.add_argument("--pattern", required=True, help="Glob pattern under rundir, e.g. 'London_lcz.clm2.h0.2074-*.nc'")
    parser.add_argument("--out", required=True, help="Output NetCDF path")
    parser.add_argument(
        "--expected-samples-per-hour",
        type=int,
        default=2,
        help="Expected source samples per hour; 30 min history output should use 2",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    files = find_h0_files(args.rundir, args.pattern)
    if not files:
        raise SystemExit(f"No files matched pattern {args.pattern!r} in {args.rundir!r}")

    ds, opened = open_and_concat(files)
    try:
        hourly = build_hourly_dataset(ds, expected_samples_per_hour=args.expected_samples_per_hour)
        out_dir = os.path.dirname(os.path.abspath(args.out))
        if out_dir:
            os.makedirs(out_dir, exist_ok=True)
        hourly.to_netcdf(args.out, encoding=build_encoding(hourly))
    finally:
        ds.close()
        for dataset in opened:
            dataset.close()

    print(f"Wrote {args.out} from {len(files)} source files")


if __name__ == "__main__":
    main()