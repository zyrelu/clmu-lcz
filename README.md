# CLMU-LCZ Simulation Pipeline

CESM/CLM5 single-point urban simulations with **10-class LCZ** landunits for UCFormer cities.

## Layout

| Directory | Contents |
|-----------|----------|
| `0_SourceMods/` | CLM Fortran patches (`use_lcz`, `numurbl=10`) |
| `1_input/` | Domain, surface, DATM forcing prep scripts |
| `2_jobscript/` | CESM case and submission scripts |
| `3_output/` | Local run logs (not tracked) |

## Quick start

```bash
# Table A3 surfaces + cold-start cases + submit (6 cities)
bash run_table_a3_rebuild_and_submit.sh

# LCZ85 + USURF 1 km surfaces
bash run_lcz85_usurf_rebuild_and_submit.sh

# Continue 2055–2074 from restart
bash submit_lcz85_2055to2074_all_cities.sh
```

## Key scripts

- `1_input/surface_input/build_city_lcz_surface.py` — build LCZ1–10 surface files
- `1_input/surface_input/lcz_param2d_sources.py` — LCZ85 / USURF aggregation
- `1_input/surface_input/cesm_lcz_table_a3.py` — Table A3 urban parameters
- `1_input/datm_files/convert_ucformer_forcing_to_ctsm.py` — UCFormer → DATM forcing

See [SUN_YUAN_CESM_LCZ_REPRODUCTION.md](SUN_YUAN_CESM_LCZ_REPRODUCTION.md) for comparison with Sun et al. (2025).

## Data paths (CSF3)

- UCFormer forcing: `/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/datasets/ucformer/nc/DATM/`
- LCZ85 h0 outputs: `/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/datasets/ucformer/nc/simulations_outcome_lcz_ctsm_1h_lcz85/`
- USURF raw: `/mnt/eps01-rds/Zhonghua_Group/UCSD/LCZ-PARAM2D/`

Large NetCDF/TIF inputs are excluded from git; regenerate with the scripts above.
