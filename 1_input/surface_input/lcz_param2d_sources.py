"""1 km LCZ + U-Surf overlay for CLMU surfdata (LCZ-PARAM2D)."""

from __future__ import annotations

import zipfile
from pathlib import Path

import numpy as np

URBAN_LCZ_CLASSES = np.arange(1, 11, dtype=np.int32)

PROCESSED_DIR = Path("/mnt/eps01-rds/Zhonghua_Group/UCSD/LCZ-PARAM2D/processed_data")
DEFAULT_LCZ_1KM_85PCT = PROCESSED_DIR / "built_lcz-hybrid_85pct_1km_reprojected.tif"
DEFAULT_USURF_ZIP = Path(
    "/mnt/eps01-rds/Zhonghua_Group/UCSD/LCZ-PARAM2D/raw_data/U-Surf/USurf_1km_geotiff_v1.1.zip"
)
DEFAULT_GURS_TIF = Path(
    "/mnt/eps01-rds/Zhonghua_Group/UCSD/LCZ-PARAM2D/raw_data/GURS/GURS_2020.tif"
)

GURS_URBAN_VALUE = 1
GURS_NODATA = 127

LCZ85_USURF_SURFACE_SUFFIX = "c250623lcz85usurf"

USURF_LAYER_MAP: dict[str, list[str]] = {
    "HT_ROOF": ["HT_ROOF"],
    "CANYON_HWR": ["CANYON_HWR"],
    "WIND_HGT_CANYON": ["WIND_HGT_CANYON"],
    "WTLUNIT_ROOF": ["WTLUNIT_ROOF"],
    "WTROAD_PERV": ["WTROAD_PERV"],
    "ALB_ROOF": ["ALB_ROOF_DIF", "ALB_ROOF_DIR"],
    "ALB_WALL": ["ALB_WALL_DIF", "ALB_WALL_DIR"],
    "ALB_IMPROAD": ["ALB_IMPROAD_DIF", "ALB_IMPROAD_DIR"],
    "ALB_PERROAD": ["ALB_PERROAD_DIF", "ALB_PERROAD_DIR"],
    "EM_ROOF": ["EM_ROOF"],
    "EM_WALL": ["EM_WALL"],
    "EM_IMPROAD": ["EM_IMPROAD"],
    "EM_PERROAD": ["EM_PERROAD"],
}


def decode_lcz_array(arr: np.ndarray) -> np.ndarray:
    """Decode 1 km hybrid LCZ values (1-10, 51-60, or 0=non-built)."""
    raw = np.asarray(arr, dtype=np.float64)
    out = np.zeros(raw.shape, dtype=np.int32)
    finite = np.isfinite(raw)
    v = raw[finite]
    dec = np.zeros(v.shape, dtype=np.int32)
    m1 = (v >= 1) & (v <= 10)
    m2 = (v >= 51) & (v <= 60)
    dec[m1] = v[m1].astype(np.int32)
    dec[m2] = (v[m2] - 50).astype(np.int32)
    out[finite] = dec
    return out


def km_to_half_px_1km(window_km: float, res_deg: float = 0.008983152841195215) -> int:
    """Half-window in pixels for ~1 km grids."""
    return max(1, int(round(window_km / (abs(res_deg) * 111.0))))


def _usurf_member_names(zip_path: Path) -> dict[str, str]:
    with zipfile.ZipFile(zip_path) as zf:
        out: dict[str, str] = {}
        for name in zf.namelist():
            stem = Path(name).name
            if not stem.endswith(".tif") or stem.startswith("._") or not stem.startswith("global_"):
                continue
            for key in USURF_LAYER_MAP:
                if f"global_{key}_1km" in stem:
                    out[key] = name
                    break
        return out


def _gurs_urban_mask_on_grid(
    gurs_tif: Path,
    dst_transform,
    dst_shape: tuple[int, int],
    dst_crs,
) -> np.ndarray:
    """Warp GURS to the 1 km LCZ window grid; True where GURS==1 (urban)."""
    import rasterio
    from rasterio.warp import Resampling, reproject

    aligned = np.zeros(dst_shape, dtype=np.int16)
    with rasterio.open(gurs_tif) as gsrc:
        reproject(
            source=rasterio.band(gsrc, 1),
            destination=aligned,
            src_transform=gsrc.transform,
            src_crs=gsrc.crs,
            dst_transform=dst_transform,
            dst_crs=dst_crs,
            resampling=Resampling.nearest,
            src_nodata=GURS_NODATA,
            dst_nodata=0,
        )
    return aligned == GURS_URBAN_VALUE


def aggregate_1km_lcz_usurf(
    lcz_tif: Path,
    usurf_zip: Path,
    lat: float,
    lon: float,
    *,
    gurs_tif: Path = DEFAULT_GURS_TIF,
    window_km: float = 25.0,
    min_cells_per_lcz: int = 1,
    use_gurs_mask: bool = True,
) -> tuple[np.ndarray, dict[int, dict[str, float]], dict]:
    """
    Overlay 1 km LCZ with U-Surf on urban cells only.

    Urban mask: LCZ1-10 AND GURS urban (value=1). Fractions and U-Surf means
    are computed only over masked city cells in the same 1 km window.
    """
    import rasterio
    from rasterio.windows import Window
    from rasterio.windows import transform as window_transform

    with rasterio.open(lcz_tif) as lcz_ds:
        half_px = km_to_half_px_1km(window_km, abs(lcz_ds.res[0]))
        row, col = lcz_ds.index(lon, lat)
        win = Window(col - half_px, row - half_px, 2 * half_px + 1, 2 * half_px + 1)
        win_h = int(win.height)
        win_w = int(win.width)
        dst_transform = window_transform(win, lcz_ds.transform)
        dst_crs = lcz_ds.crs
        lcz_raw = lcz_ds.read(1, window=win, boundless=True, fill_value=0.0)

    lcz = decode_lcz_array(lcz_raw)
    lcz_urban = (lcz >= 1) & (lcz <= 10)

    if use_gurs_mask:
        gurs_urban = _gurs_urban_mask_on_grid(gurs_tif, dst_transform, (win_h, win_w), dst_crs)
        urban_mask = lcz_urban & gurs_urban
    else:
        gurs_urban = np.ones(lcz.shape, dtype=bool)
        urban_mask = lcz_urban

    n_lcz_urban = int(lcz_urban.sum())
    n_gurs_urban = int(gurs_urban.sum())
    n_city = int(urban_mask.sum())

    if n_city == 0:
        raise ValueError(
            f"No city cells (LCZ1-10 ∩ GURS urban) around ({lat}, {lon}). "
            f"lcz_urban={n_lcz_urban}, gurs_urban={n_gurs_urban} in window."
        )

    urban_lcz = lcz[urban_mask]
    classes, counts = np.unique(urban_lcz, return_counts=True)
    class_to_frac = {int(c): 0.0 for c in URBAN_LCZ_CLASSES}
    for cls, cnt in zip(classes.tolist(), counts.tolist()):
        class_to_frac[int(cls)] = float(cnt) / float(urban_lcz.size) * 100.0
    fractions = np.array([class_to_frac[int(c)] for c in URBAN_LCZ_CLASSES], dtype=np.float64)

    members = _usurf_member_names(usurf_zip)
    missing = sorted(set(USURF_LAYER_MAP) - set(members))
    if missing:
        raise FileNotFoundError(f"U-Surf zip missing layers: {missing}")

    per_lcz: dict[int, dict[str, float]] = {int(c): {} for c in classes}
    layer_stats: dict[str, dict] = {}

    with zipfile.ZipFile(usurf_zip) as zf:
        for key in USURF_LAYER_MAP:
            member = members[key]
            from rasterio.io import MemoryFile

            with MemoryFile(zf.read(member)) as mem, mem.open() as uds:
                nodata = float(uds.nodata) if uds.nodata is not None else None
                uarr = uds.read(
                    1, window=win, boundless=True, fill_value=np.nan
                ).astype(np.float64)
                if nodata is not None:
                    uarr[uarr == nodata] = np.nan

            valid = urban_mask & np.isfinite(uarr)
            layer_stats[key] = {"n_valid": int(valid.sum())}
            for lcz_id in classes:
                lcz_id = int(lcz_id)
                m = valid & (lcz == lcz_id)
                if int(m.sum()) >= min_cells_per_lcz:
                    per_lcz[lcz_id][key] = float(np.nanmean(uarr[m]))

    meta = {
        "lcz_1km_tif": str(lcz_tif),
        "usurf_zip": str(usurf_zip),
        "gurs_tif": str(gurs_tif),
        "use_gurs_mask": use_gurs_mask,
        "window_km": window_km,
        "half_px": half_px,
        "window_pixels": int(2 * half_px + 1),
        "cells_lcz_urban": n_lcz_urban,
        "cells_gurs_urban": n_gurs_urban,
        "cells_city_mask": n_city,
        "total_cells": int(lcz.size),
        "center_rowcol": [int(row), int(col)],
        "lcz_histogram_percent": {str(k): round(v, 4) for k, v in class_to_frac.items() if v > 0},
        "usurf_layer_stats": layer_stats,
        "per_lcz_param_keys": {str(k): sorted(v.keys()) for k, v in per_lcz.items()},
    }
    return fractions, per_lcz, meta
