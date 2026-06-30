"""Sun et al. (2025) CESM_LCZ Table A3 urban parameters (BASE.ipynb / c240929cesm)."""

from __future__ import annotations

import numpy as np

# LCZ1-10 lookup vectors (Sun et al. JAMES 2025, Table A3 / BASE.ipynb)
ALB_IMPROAD = [0.14] * 10
ALB_PERROAD = [0.08] * 10
ALB_ROOF = [0.23, 0.28, 0.25, 0.23, 0.23, 0.23, 0.25, 0.28, 0.23, 0.20]
ALB_WALL = [0.30, 0.25, 0.25, 0.30, 0.30, 0.30, 0.35, 0.30, 0.30, 0.25]

CANYON_HWR = [2.50, 1.25, 1.25, 0.75, 0.50, 0.50, 0.90, 0.20, 0.15, 0.35]
HT_ROOF = [37.50, 17.50, 6.50, 37.50, 17.50, 6.50, 3.00, 6.50, 6.50, 10.00]
WIND_HGT_CANYON = [x / 2.0 for x in HT_ROOF]
WTLUNIT_ROOF = [0.53, 0.61, 0.65, 0.46, 0.43, 0.50, 0.88, 0.47, 0.50, 0.45]
WTROAD_PERV = [0.10, 0.20, 0.33, 0.50, 0.43, 0.43, 0.60, 0.25, 0.82, 0.60]

TK_IMPROAD = [0.8] * 10
TK_ROOF = [1.70, 1.70, 1.09, 1.25, 1.70, 1.09, 1.09, 1.07, 1.09, 2.00]
TK_WALL = [1.27, 2.60, 1.66, 1.45, 1.88, 1.66, 1.00, 1.07, 1.66, 1.42]

CV_ROOF_M = [1.32, 1.32, 1.32, 1.80, 1.32, 1.32, 2.00, 2.11, 1.32, 2.00]
CV_WALL_M = [1.54, 1.54, 1.54, 2.00, 1.54, 1.54, 2.00, 2.11, 1.54, 1.59]
CV_IMPROAD_M = [1.80] * 10
CV_ROOF = [x * 1_000_000 for x in CV_ROOF_M]
CV_WALL = [x * 1_000_000 for x in CV_WALL_M]
CV_IMPROAD = [x * 1_000_000 for x in CV_IMPROAD_M]

NLEV_IMPROAD = [3, 2, 2, 2, 3, 2, 2, 2, 2, 2]
THICK_ROOF = [0.30, 0.30, 0.20, 0.30, 0.25, 0.15, 0.10, 0.12, 0.15, 0.10]
THICK_WALL = [0.30, 0.25, 0.25, 0.20, 0.20, 0.20, 0.10, 0.20, 0.20, 0.10]

EM_IMPROAD = [0.91, 0.91, 0.91, 0.91, 0.91, 0.91, 0.88, 0.91, 0.91, 0.91]
EM_PERROAD = [0.95] * 10
EM_ROOF = EM_IMPROAD
EM_WALL = [0.90] * 10
T_BUILDING_MIN = [291, 287, 287, 291, 287, 287, 287, 287, 287, 287]

SURFACE_SUFFIX = "c240929cesm"

ALBEDO_VARS = [
    ("ALB_IMPROAD_DIF", ALB_IMPROAD),
    ("ALB_IMPROAD_DIR", ALB_IMPROAD),
    ("ALB_PERROAD_DIF", ALB_PERROAD),
    ("ALB_PERROAD_DIR", ALB_PERROAD),
    ("ALB_ROOF_DIF", ALB_ROOF),
    ("ALB_ROOF_DIR", ALB_ROOF),
    ("ALB_WALL_DIF", ALB_WALL),
    ("ALB_WALL_DIR", ALB_WALL),
]

MORPH_VARS = [
    ("CANYON_HWR", CANYON_HWR),
    ("HT_ROOF", HT_ROOF),
    ("WIND_HGT_CANYON", WIND_HGT_CANYON),
    ("WTLUNIT_ROOF", WTLUNIT_ROOF),
    ("WTROAD_PERV", WTROAD_PERV),
]

NLEV_VARS = [
    ("TK_IMPROAD", TK_IMPROAD),
    ("TK_ROOF", TK_ROOF),
    ("TK_WALL", TK_WALL),
    ("CV_ROOF", CV_ROOF),
    ("CV_WALL", CV_WALL),
    ("CV_IMPROAD", CV_IMPROAD),
]

SCALAR_VARS = [
    ("NLEV_IMPROAD", NLEV_IMPROAD),
    ("THICK_ROOF", THICK_ROOF),
    ("THICK_WALL", THICK_WALL),
    ("EM_IMPROAD", EM_IMPROAD),
    ("EM_PERROAD", EM_PERROAD),
    ("EM_ROOF", EM_ROOF),
    ("EM_WALL", EM_WALL),
    ("T_BUILDING_MIN", T_BUILDING_MIN),
]


def _assign_numurbl(ds, var: str, values: list[float]) -> None:
    data = ds[var].values.copy()
    for m, val in enumerate(values):
        data[m, ...] = val
    ds[var][:] = data


def _assign_numurbl_nlev(ds, var: str, values: list[float]) -> None:
    data = ds[var].values.copy()
    for m, val in enumerate(values):
        data[:, m, ...] = val
    ds[var][:] = data


TABLE_A3_LOOKUP: dict[str, list[float]] = {
    "HT_ROOF": HT_ROOF,
    "CANYON_HWR": CANYON_HWR,
    "WIND_HGT_CANYON": WIND_HGT_CANYON,
    "WTLUNIT_ROOF": WTLUNIT_ROOF,
    "WTROAD_PERV": WTROAD_PERV,
    "ALB_ROOF": ALB_ROOF,
    "ALB_WALL": ALB_WALL,
    "ALB_IMPROAD": ALB_IMPROAD,
    "ALB_PERROAD": ALB_PERROAD,
    "EM_ROOF": EM_ROOF,
    "EM_WALL": EM_WALL,
    "EM_IMPROAD": EM_IMPROAD,
    "EM_PERROAD": EM_PERROAD,
}


def weighted_table_mean(fractions_percent: np.ndarray, values: list[float]) -> float:
    weights = np.asarray(fractions_percent, dtype=np.float64)
    if weights.sum() <= 0:
        return float(np.mean(values))
    return float(np.dot(weights / weights.sum(), np.asarray(values, dtype=np.float64)))


def apply_table_a3(ds, template) -> None:
    """Write per-LCZ Table A3 parameters into an LCZ surfdata dataset."""
    for var, values in ALBEDO_VARS:
        if var not in ds:
            continue
        data = ds[var].values.copy()
        for m, val in enumerate(values):
            data[:, m, ...] = val
        ds[var][:] = data

    for var, values in MORPH_VARS:
        if var in ds:
            _assign_numurbl(ds, var, values)

    for var, values in NLEV_VARS:
        if var in ds:
            _assign_numurbl_nlev(ds, var, values)

    for var, values in SCALAR_VARS:
        if var in ds:
            _assign_numurbl(ds, var, values)

    # Sun BASE.ipynb keeps wall-to-plan ratio from the site default template.
    if "WALL_TO_PLAN_AREA_RATIO" in ds and "WALL_TO_PLAN_AREA_RATIO" in template:
        md_idx = 2 if template["WALL_TO_PLAN_AREA_RATIO"].shape[0] > 2 else 0
        md_val = float(template["WALL_TO_PLAN_AREA_RATIO"].values[md_idx, 0, 0])
        wtp = ds["WALL_TO_PLAN_AREA_RATIO"].values.copy()
        wtp[:, 0, 0] = md_val
        ds["WALL_TO_PLAN_AREA_RATIO"][:] = wtp


def apply_usurf_per_lcz(
    ds,
    per_lcz_params: dict[int, dict[str, float]],
    usurf_to_surfdata: dict[str, list[str]],
) -> dict[str, list[str]]:
    """Apply U-Surf means per LCZ class; fall back to Table A3 for missing LCZ/layers."""
    fallbacks: dict[str, list[str]] = {}
    for usurf_key, surf_vars in usurf_to_surfdata.items():
        if usurf_key not in TABLE_A3_LOOKUP:
            continue
        table_vec = TABLE_A3_LOOKUP[usurf_key]
        values: list[float] = []
        fb: list[str] = []
        for i in range(10):
            lcz = i + 1
            if lcz in per_lcz_params and usurf_key in per_lcz_params[lcz]:
                values.append(float(per_lcz_params[lcz][usurf_key]))
            else:
                values.append(float(table_vec[i]))
                fb.append(str(lcz))
        if fb:
            fallbacks[usurf_key] = fb
        for var in surf_vars:
            if var not in ds:
                continue
            if var.startswith("ALB_"):
                data = ds[var].values.copy()
                for m, val in enumerate(values):
                    data[:, m, ...] = val
                ds[var][:] = data
            else:
                _assign_numurbl(ds, var, values)
    return fallbacks
