#!/usr/bin/env python3
"""
Build a single-point CLMU LCZ1-10 surface file for any UCformer city.

Parameter modes:
  --param-source table-a3 (default): Sun et al. (2025) Table A3 + city fractions
  --param-source lcz85-usurf1km: 1 km LCZ-hybrid 85pct + U-Surf per-LCZ overlay
  --pct-only: only replace coordinates and PCT_URBAN (legacy)
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
import xarray as xr

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cesm_lcz_table_a3 import SURFACE_SUFFIX, apply_table_a3, apply_usurf_per_lcz
from lcz_param2d_sources import (
    DEFAULT_LCZ_1KM_85PCT,
    DEFAULT_USURF_ZIP,
    LCZ85_USURF_SURFACE_SUFFIX,
    USURF_LAYER_MAP,
    aggregate_1km_lcz_usurf,
)

URBAN_LCZ_CLASSES = np.arange(1, 11, dtype=np.int32)

CITY_LCZ_TABLE: dict[str, list[float]] = {
    "LA":        [0.05, 0.32, 13.64, 0.01, 0.06, 56.21, 0.0, 25.81, 3.67, 0.22],
    "London":    [0.72, 2.45, 0.26, 3.55, 14.39, 63.34, 0.0, 6.7, 8.03, 0.56],
    "Newyork":   [1.0, 13.14, 5.05, 2.34, 21.67, 37.24, 0.0, 17.57, 0.27, 1.72],
    "Rome":      [0.0, 5.99, 2.4, 0.16, 11.45, 41.91, 0.0, 18.19, 19.9, 0.0],
    "SaoP":      [0.15, 3.45, 45.11, 0.29, 5.33, 27.16, 0.0, 11.0, 7.51, 0.0],
    "Shanghai":  [1.22, 2.12, 1.31, 20.83, 9.82, 29.05, 0.0, 27.29, 6.65, 1.71],
    "Singapore": [0.98, 0.72, 4.13, 14.93, 1.32, 32.14, 0.0, 35.97, 5.75, 4.06],
    "Zurich":    [0.2, 2.45, 0.02, 0.12, 10.66, 56.27, 0.0, 7.35, 22.94, 0.0],
}

CITY_COORDS: dict[str, tuple[float, float]] = {
    "London": (51.51, -0.13),
    "Newyork": (40.71, -74.01),
    "Shanghai": (31.13, 121.28),
    "Singapore": (1.35, 103.82),
    "SaoP": (-23.55, -46.63),
    "Rome": (41.9, 12.5),
    "LA": (34.05, -118.24),
    "Zurich": (47.37, 8.54),
}

DEFAULT_TEMPLATE = Path(
    "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/"
    "1_input/surface_input/case_cesm_lcz/"
    "surfdata_1x1_SG-Tel_detailed_simyr2000_c240702cesm.nc"
)

SURFACE_DIR = DEFAULT_TEMPLATE.parent


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Build LCZ1-10 single-point CLMU surface file for a UCformer city."
    )
    parser.add_argument("--city", type=str, required=True)
    parser.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE)
    parser.add_argument("--lcz-pct", type=str, default=None)
    parser.add_argument("--lcz-1km-tif", type=Path, default=DEFAULT_LCZ_1KM_85PCT)
    parser.add_argument("--usurf-zip", type=Path, default=DEFAULT_USURF_ZIP)
    parser.add_argument("--window-km", type=float, default=25.0,
                        help="Half-width of 1 km aggregation window around city center.")
    parser.add_argument("--lon", type=float, default=None)
    parser.add_argument("--lat", type=float, default=None)
    parser.add_argument("--output", type=Path, default=None)
    parser.add_argument("--summary-json", type=Path, default=None)
    parser.add_argument(
        "--param-source",
        choices=("table-a3", "lcz85-usurf1km"),
        default="table-a3",
    )
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--table-a3", dest="legacy_table_a3", action="store_true")
    mode.add_argument("--pct-only", dest="pct_only", action="store_true")
    return parser.parse_args()


def fractions_from_table(city: str) -> np.ndarray:
    if city not in CITY_LCZ_TABLE:
        raise ValueError(f"No LCZ fractions for '{city}'")
    return np.array(CITY_LCZ_TABLE[city], dtype=np.float64)


def resolve_fractions_and_params(
    args: argparse.Namespace, lat: float, lon: float
) -> tuple[np.ndarray, dict | None, dict]:
    meta: dict = {}
    per_lcz = None
    if args.lcz_pct is not None:
        vals = [float(x.strip()) for x in args.lcz_pct.split(",")]
        if len(vals) != 10:
            raise ValueError("--lcz-pct must have 10 values")
        return np.array(vals, dtype=np.float64), None, meta

    if args.param_source == "lcz85-usurf1km":
        fracs, per_lcz, overlay_meta = aggregate_1km_lcz_usurf(
            args.lcz_1km_tif,
            args.usurf_zip,
            lat,
            lon,
            window_km=args.window_km,
        )
        meta["overlay"] = overlay_meta
        return fracs, per_lcz, meta

    return fractions_from_table(args.city), None, meta


def surface_suffix(param_source: str, pct_only: bool) -> str:
    if pct_only:
        return "c240702cesm"
    if param_source == "lcz85-usurf1km":
        return LCZ85_USURF_SURFACE_SUFFIX
    return SURFACE_SUFFIX


def default_output_path(city: str, param_source: str, pct_only: bool) -> Path:
    return SURFACE_DIR / f"surfdata_1x1_{city}_detailed_simyr2000_{surface_suffix(param_source, pct_only)}.nc"


def resolve_template(city: str, template_arg: Path) -> Path:
    city_tpl = SURFACE_DIR / f"surfdata_1x1_{city}_detailed_simyr2000_c240702cesm.nc"
    return city_tpl if city_tpl.exists() else template_arg


def ensure_pct_ocean(ds: xr.Dataset, ref: xr.Dataset | None) -> None:
    if "PCT_OCEAN" in ds:
        return
    if ref is not None and "PCT_OCEAN" in ref:
        ds["PCT_OCEAN"] = ref["PCT_OCEAN"].copy(deep=True)
        return
    ds["PCT_OCEAN"] = xr.DataArray(
        np.zeros((ds.sizes["lsmlat"], ds.sizes["lsmlon"]), dtype=np.float64),
        dims=("lsmlat", "lsmlon"),
        attrs={"long_name": "percent ocean", "units": "unitless"},
    )


def update_surface(
    template: Path,
    output: Path,
    lon: float,
    lat: float,
    lcz10_fractions: np.ndarray,
    param_source: str,
    pct_only: bool,
    per_lcz_params: dict | None = None,
) -> tuple[xr.Dataset, dict]:
    extra: dict = {}
    with xr.open_dataset(template) as template_ds:
        ds = template_ds.load()

    ensure_pct_ocean(ds, template_ds)
    ds["LONGXY"][:] = np.array([[lon]], dtype=ds["LONGXY"].dtype)
    ds["LATIXY"][:] = np.array([[lat]], dtype=ds["LATIXY"].dtype)

    pct = ds["PCT_URBAN"].values.copy()
    pct[:, :, :] = 0.0
    pct[:, 0, 0] = lcz10_fractions.astype(pct.dtype)
    ds["PCT_URBAN"][:] = pct

    if pct_only:
        note = "Coordinates and LCZ1-10 fractions only (template params retained)."
        param_label = "template_c240702"
    elif param_source == "lcz85-usurf1km":
        with xr.open_dataset(template) as tpl:
            apply_table_a3(ds, tpl)
        assert per_lcz_params is not None
        fallbacks = apply_usurf_per_lcz(ds, per_lcz_params, USURF_LAYER_MAP)
        note = (
            "LCZ-PARAM2D: 1 km LCZ-hybrid 85pct + U-Surf overlay on GURS urban mask; "
            "PCT_URBAN from city cells (LCZ1-10 ∩ GURS=1); morph/albedo/em per LCZ from "
            "U-Surf means; thermal/conductivity from Table A3."
        )
        param_label = "LCZ85_USURF_1KM_OVERLAY"
        extra["usurf_per_lcz"] = {
            str(k): {kk: float(vv) for kk, vv in v.items()} for k, v in per_lcz_params.items()
        }
        extra["table_a3_fallbacks"] = fallbacks
    else:
        with xr.open_dataset(template) as tpl:
            apply_table_a3(ds, tpl)
        note = "Sun et al. (2025) Table A3 per-LCZ parameters."
        param_label = "Table_A3"

    ds.attrs["lcz_surface_note"] = note
    ds.attrs["cesm_lcz_param_source"] = param_label
    output.parent.mkdir(parents=True, exist_ok=True)
    ds.to_netcdf(output)
    return ds, extra


def main() -> None:
    args = parse_args()
    if args.legacy_table_a3:
        args.param_source = "table-a3"
    pct_only = bool(args.pct_only)

    if args.city in CITY_COORDS:
        default_lat, default_lon = CITY_COORDS[args.city]
    else:
        default_lat, default_lon = float(args.lat or 0.0), float(args.lon or 0.0)
    lat = args.lat if args.lat is not None else default_lat
    lon = args.lon if args.lon is not None else default_lon

    fractions, per_lcz, frac_meta = resolve_fractions_and_params(args, lat, lon)
    if abs(fractions.sum() - 100.0) > 0.1 and fractions.sum() > 0:
        print(f"Warning: LCZ fractions sum to {fractions.sum():.2f}%, renormalizing.")
        fractions = fractions / fractions.sum() * 100.0

    output = args.output or default_output_path(args.city, args.param_source, pct_only)
    template = resolve_template(args.city, args.template)
    ds, extra = update_surface(
        template, output, lon, lat, fractions, args.param_source, pct_only, per_lcz
    )

    mode_label = "pct-only" if pct_only else args.param_source
    print(f"City: {args.city}")
    print(f"Template: {template}")
    print(f"Mode: {mode_label}")
    print(f"Wrote: {output}")
    print(f"LCZ1-10 (%): {np.round(fractions, 2).tolist()}")
    if not pct_only and "HT_ROOF" in ds:
        print(f"HT_ROOF by LCZ (m): {np.round(ds['HT_ROOF'].values.squeeze(), 2).tolist()}")
    print(f"Active LCZ: {(np.where(fractions > 0)[0] + 1).tolist()}")

    if args.summary_json:
        summary = {
            "city": args.city,
            "lon": lon,
            "lat": lat,
            "param_mode": mode_label,
            "lcz_fractions_percent": {str(i + 1): float(fractions[i]) for i in range(10)},
            "active_lcz_classes": (np.where(fractions > 0)[0] + 1).astype(int).tolist(),
            "output_surface": str(output),
            "template_surface": str(template),
            "pct_urban_sum": float(ds["PCT_URBAN"].sum().item()),
            **frac_meta,
            **extra,
        }
        if not pct_only and "HT_ROOF" in ds:
            summary["ht_roof_by_lcz"] = {
                str(i + 1): float(ds["HT_ROOF"].values.squeeze()[i]) for i in range(10)
            }
        args.summary_json.parent.mkdir(parents=True, exist_ok=True)
        args.summary_json.write_text(json.dumps(summary, indent=2), encoding="utf-8")
        print(f"Summary: {args.summary_json}")


if __name__ == "__main__":
    main()
