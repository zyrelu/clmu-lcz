#!/usr/bin/env python3
"""
Clip the global WUDAPT LCZ raster to each UCformer city and compute
LCZ1-10 urban fractions for CLMU surface file generation.

Usage:
    python clip_lcz_for_cities.py                           # all 6 cities
    python clip_lcz_for_cities.py --cities London Shanghai  # specific cities
    python clip_lcz_for_cities.py --buffer-km 30            # custom buffer

Output per city:
    <output_dir>/lcz_<City>.tif          — clipped LCZ raster
    <output_dir>/lcz_<City>_summary.json — LCZ fraction summary
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import numpy as np
import rasterio
from rasterio.windows import from_bounds

GLOBAL_LCZ_TIF = Path(
    "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/datasets/lcz/lcz_filter_v3.tif"
)

OUTPUT_DIR = Path(
    "/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/"
    "1_input/surface_input/case_cesm_lcz"
)

URBAN_LCZ_CLASSES = np.arange(1, 11, dtype=np.int32)

LCZ_CLASS_NAMES = {
    1: "Compact high-rise",
    2: "Compact midrise",
    3: "Compact low-rise",
    4: "Open high-rise",
    5: "Open midrise",
    6: "Open low-rise",
    7: "Lightweight low-rise",
    8: "Large low-rise",
    9: "Sparsely built",
    10: "Heavy industry",
    11: "Dense trees",
    12: "Scattered trees",
    13: "Bush/scrub",
    14: "Low plants",
    15: "Bare rock/paved",
    16: "Bare soil/sand",
    17: "Water",
}

# UCformer 6 cities: center coordinates
CITY_COORDS: dict[str, tuple[float, float]] = {
    "LA":        (34.05, -118.24),
    "London":    (51.51, -0.13),
    "Newyork":   (40.71, -74.01),
    "Shanghai":  (31.13, 121.28),
    "Singapore": (1.35,  103.82),
    "SaoP":      (-23.55, -46.63),
    "Rome":      (41.90, 12.50),
    "Zurich":    (47.38, 8.54),
}


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Clip global LCZ raster for UCformer cities.")
    parser.add_argument(
        "--global-lcz", type=Path, default=GLOBAL_LCZ_TIF,
        help="Path to global LCZ raster TIF.",
    )
    parser.add_argument(
        "--output-dir", type=Path, default=OUTPUT_DIR,
        help="Directory for clipped TIFs and summaries.",
    )
    parser.add_argument(
        "--cities", nargs="*", default=None,
        help=f"Cities to process. Default: all ({', '.join(CITY_COORDS)})",
    )
    parser.add_argument(
        "--buffer-km", type=float, default=25.0,
        help="Buffer around city center in km (default: 25 km). "
             "Larger buffer captures more of the metropolitan area.",
    )
    return parser.parse_args()


def km_to_deg(km: float, lat: float) -> tuple[float, float]:
    """Convert km buffer to approximate degrees (lat, lon)."""
    dlat = km / 111.32
    dlon = km / (111.32 * np.cos(np.deg2rad(lat)))
    return dlat, dlon


def clip_and_analyze(
    global_tif: Path,
    city: str,
    lat: float,
    lon: float,
    buffer_km: float,
    output_dir: Path,
) -> dict:
    """Clip global LCZ to city bbox, save TIF, compute fractions."""

    dlat, dlon = km_to_deg(buffer_km, lat)
    bbox = {
        "west": lon - dlon,
        "east": lon + dlon,
        "south": lat - dlat,
        "north": lat + dlat,
    }

    with rasterio.open(global_tif) as src:
        window = from_bounds(bbox["west"], bbox["south"], bbox["east"], bbox["north"], src.transform)

        window_int = window.round_offsets().round_lengths()
        data = src.read(1, window=window_int)
        win_transform = src.window_transform(window_int)

        # Save clipped TIF
        output_dir.mkdir(parents=True, exist_ok=True)
        tif_path = output_dir / f"lcz_{city}.tif"

        profile = src.profile.copy()
        profile.update({
            "width": data.shape[1],
            "height": data.shape[0],
            "transform": win_transform,
        })
        with rasterio.open(tif_path, "w", **profile) as dst:
            dst.write(data, 1)

    # Analyze LCZ distribution
    valid = data[data > 0].astype(np.int32)
    all_classes, all_counts = np.unique(valid, return_counts=True)

    urban_mask = np.isin(valid, URBAN_LCZ_CLASSES)
    urban_pixels = valid[urban_mask]

    if urban_pixels.size == 0:
        print(f"  WARNING: No urban LCZ pixels found for {city}!")
        lcz_fractions = np.zeros(10, dtype=np.float64)
    else:
        urban_classes, urban_counts = np.unique(urban_pixels, return_counts=True)
        class_to_frac = {int(c): 0.0 for c in URBAN_LCZ_CLASSES}
        for cls, cnt in zip(urban_classes.tolist(), urban_counts.tolist()):
            class_to_frac[int(cls)] = float(cnt) / float(urban_pixels.size) * 100.0
        lcz_fractions = np.array([class_to_frac[int(c)] for c in URBAN_LCZ_CLASSES], dtype=np.float64)

    summary = {
        "city": city,
        "center_lat": lat,
        "center_lon": lon,
        "buffer_km": buffer_km,
        "bbox": bbox,
        "source_tif": str(global_tif),
        "clipped_tif": str(tif_path),
        "total_pixels": int(valid.size),
        "urban_pixel_count": int(urban_pixels.size),
        "non_urban_pixel_count": int(valid.size - urban_pixels.size),
        "urban_fraction_of_total": float(urban_pixels.size / valid.size * 100) if valid.size > 0 else 0.0,
        "all_class_counts": {
            f"{int(c)} ({LCZ_CLASS_NAMES.get(int(c), '?')})": int(n)
            for c, n in zip(all_classes, all_counts)
        },
        "urban_lcz10_fractions_percent": {
            f"LCZ{i+1} ({LCZ_CLASS_NAMES[i+1]})": float(lcz_fractions[i])
            for i in range(10)
        },
        "lcz_pct_array": lcz_fractions.tolist(),
        "active_lcz_classes": (np.where(lcz_fractions > 0)[0] + 1).astype(int).tolist(),
    }

    json_path = output_dir / f"lcz_{city}_summary.json"
    json_path.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")

    return summary


def main() -> None:
    args = parse_args()
    cities = args.cities if args.cities else list(CITY_COORDS.keys())

    print(f"Global LCZ raster: {args.global_lcz}")
    print(f"Buffer: {args.buffer_km} km around city center")
    print(f"Output: {args.output_dir}")
    print(f"Cities: {cities}")
    print()

    all_fractions = {}

    for city in cities:
        if city not in CITY_COORDS:
            print(f"Skipping unknown city: {city}")
            continue

        lat, lon = CITY_COORDS[city]
        print(f"Processing {city} (lat={lat}, lon={lon}) ...")

        summary = clip_and_analyze(
            args.global_lcz, city, lat, lon, args.buffer_km, args.output_dir
        )

        fracs = summary["lcz_pct_array"]
        active = summary["active_lcz_classes"]
        urban_pct = summary["urban_fraction_of_total"]

        print(f"  Clipped TIF: {summary['clipped_tif']}")
        print(f"  Total pixels: {summary['total_pixels']}, Urban: {summary['urban_pixel_count']} ({urban_pct:.1f}%)")
        print(f"  Active LCZ classes: {active}")
        print(f"  LCZ fractions (%): {[round(f, 2) for f in fracs]}")
        print()

        all_fractions[city] = fracs

    # Print summary table for easy copy-paste into build_city_lcz_surface.py
    print("=" * 70)
    print("CITY_LCZ_TABLE for build_city_lcz_surface.py:")
    print("=" * 70)
    for city, fracs in all_fractions.items():
        rounded = [round(f, 2) for f in fracs]
        print(f'    "{city}": {rounded},')


if __name__ == "__main__":
    main()
