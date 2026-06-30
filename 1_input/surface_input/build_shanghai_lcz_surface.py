#!/usr/bin/env python3

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import rasterio
import xarray as xr


URBAN_LCZ_CLASSES = np.arange(1, 11, dtype=np.int32)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Build a Shanghai LCZ1-10 single-point CLMU surface file by reusing an existing "
            "CESM_LCZ single-point surface template and replacing the point coordinates and LCZ fractions."
        )
    )
    parser.add_argument(
        "--template",
        type=Path,
        default=Path(
            "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/1_input/surface_input/"
            "case_cesm_lcz/surfdata_1x1_SG-Tel_detailed_simyr2000_c240702cesm.nc"
        ),
        help="Existing CESM_LCZ 1x1 surface file used as a structural template.",
    )
    parser.add_argument(
        "--lcz-tif",
        type=Path,
        default=Path(
            "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/visilization/lcz_Shanghai.tif"
        ),
        help="Shanghai LCZ raster.",
    )
    parser.add_argument("--lon", type=float, default=121.28)
    parser.add_argument("--lat", type=float, default=31.13)
    parser.add_argument(
        "--output",
        type=Path,
        default=Path(
            "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/1_input/surface_input/"
            "case_cesm_lcz/surfdata_1x1_Shanghai_detailed_simyr2000_c240702cesm.nc"
        ),
    )
    parser.add_argument(
        "--summary-json",
        type=Path,
        default=Path(
            "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/1_input/surface_input/"
            "case_cesm_lcz/Shanghai_lcz_fraction_summary.json"
        ),
    )
    return parser.parse_args()


def compute_lcz10_fractions(lcz_tif: Path) -> tuple[np.ndarray, dict[str, object]]:
    with rasterio.open(lcz_tif) as src:
        arr = src.read(1)

    valid = arr[np.isfinite(arr)]
    valid = valid[valid > 0].astype(np.int32)
    if valid.size == 0:
        raise ValueError(f"No valid LCZ pixels found in {lcz_tif}")

    all_classes, all_counts = np.unique(valid, return_counts=True)

    urban_mask = np.isin(valid, URBAN_LCZ_CLASSES)
    urban_pixels = valid[urban_mask]
    if urban_pixels.size == 0:
        raise ValueError(f"No LCZ 1-10 urban pixels found in {lcz_tif}")

    urban_classes, urban_counts = np.unique(urban_pixels, return_counts=True)
    class_to_fraction = {int(cls): 0.0 for cls in URBAN_LCZ_CLASSES.tolist()}
    for cls, count in zip(urban_classes.tolist(), urban_counts.tolist()):
        class_to_fraction[int(cls)] = float(count) / float(urban_pixels.size) * 100.0

    fractions = np.array([class_to_fraction[int(cls)] for cls in URBAN_LCZ_CLASSES], dtype=np.float64)
    summary = {
        "source_lcz_tif": str(lcz_tif),
        "all_class_counts": {str(int(cls)): int(count) for cls, count in zip(all_classes, all_counts)},
        "urban_lcz10_counts": {str(int(cls)): int(count) for cls, count in zip(urban_classes, urban_counts)},
        "urban_only_fraction_percent": {str(int(cls)): class_to_fraction[int(cls)] for cls in URBAN_LCZ_CLASSES},
        "urban_pixel_count": int(urban_pixels.size),
        "all_valid_pixel_count": int(valid.size),
        "non_urban_pixel_count": int(valid.size - urban_pixels.size),
    }
    return fractions, summary


def update_surface(template: Path, output: Path, lon: float, lat: float, lcz10_fractions: np.ndarray) -> xr.Dataset:
    ds = xr.open_dataset(template).load()
    ds["LONGXY"][:] = np.array([[lon]], dtype=ds["LONGXY"].dtype)
    ds["LATIXY"][:] = np.array([[lat]], dtype=ds["LATIXY"].dtype)

    pct = ds["PCT_URBAN"].values.copy()
    pct[:, :, :] = 0.0
    pct[:, 0, 0] = lcz10_fractions.astype(pct.dtype)
    ds["PCT_URBAN"][:] = pct

    ds.attrs["shanghai_lcz_surface_note"] = (
        "Generated from an existing CESM_LCZ single-point template. Coordinates and LCZ1-10 fractions "
        "were replaced using the Shanghai LCZ raster. Non-urban background fields and template-derived "
        "site constants were retained."
    )
    ds.attrs["shanghai_lcz_fraction_source"] = "LCZ classes 1-10 renormalized from lcz_Shanghai.tif"

    output.parent.mkdir(parents=True, exist_ok=True)
    ds.to_netcdf(output)
    return ds


def main() -> None:
    args = parse_args()
    fractions, summary = compute_lcz10_fractions(args.lcz_tif)
    ds = update_surface(args.template, args.output, args.lon, args.lat, fractions)

    summary.update(
        {
            "output_surface": str(args.output),
            "template_surface": str(args.template),
            "lon": args.lon,
            "lat": args.lat,
            "numurbl": int(ds.sizes.get("numurbl", -1)),
            "pct_urban_sum": float(ds["PCT_URBAN"].sum().item()),
            "active_lcz_classes": (np.where(fractions > 0)[0] + 1).astype(int).tolist(),
        }
    )

    args.summary_json.parent.mkdir(parents=True, exist_ok=True)
    args.summary_json.write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(f"Wrote surface file: {args.output}")
    print(f"LCZ1-10 fractions (%): {fractions.tolist()}")
    print(f"Wrote summary: {args.summary_json}")


if __name__ == "__main__":
    main()