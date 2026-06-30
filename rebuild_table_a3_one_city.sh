#!/bin/bash --login
# Rebuild Table A3 1h NC + parquet for one city (used by SLURM array).
#
# Usage:
#   CITY=London bash rebuild_table_a3_one_city.sh
#   sbatch --export=CITY=London jobs_1h/rebuild_table_a3_one_city.sbatch

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_UC="${PROJECT_ROOT}/code/code_UCformer"
PYTHON_BIN="${PROJECT_ROOT}/miniconda3/bin/python"
DATASET_ROOT="${PROJECT_ROOT}/datasets/lcz_transformer_paper_1h"
SRC_DATASET_ROOT="${PROJECT_ROOT}/datasets/lcz_transformer_paper"
NC_ROOT="${PROJECT_ROOT}/datasets/ucformer/nc/simulations_outcome_lcz_ctsm_1h_table_a3"
START_YEAR="${START_YEAR:-2015}"
END_YEAR="${END_YEAR:-2054}"
LOG_DIR="${CODE_UC}/checkpoints/rebuild_table_a3_parallel"

CITY="${CITY:-}"
if [[ -z "${CITY}" ]]; then
  echo "CITY must be set (London|Newyork|Shanghai|Singapore|SaoP|Rome)" >&2
  exit 1
fi

mkdir -p "${LOG_DIR}" "${NC_ROOT}"
export PYTHONUNBUFFERED=1

echo "=== ${CITY}: rebuild 1h NC (Table A3 h0) ==="
"${PYTHON_BIN}" "${CODE_UC}/main/rebuild_lczformer_1h_dataset.py" \
  --src-dataset-root "${SRC_DATASET_ROOT}" \
  --dst-dataset-root "${DATASET_ROOT}" \
  --dst-nc-root "${NC_ROOT}" \
  --start-year "${START_YEAR}" \
  --end-year "${END_YEAR}" \
  --skip-parquet \
  --city "${CITY}"

meta_json="${DATASET_ROOT}/${CITY}/metadata.json"
hourly_h0="$("${PYTHON_BIN}" - <<PY
import json
from pathlib import Path
print(json.loads(Path("${meta_json}").read_text()).get("merged_path", ""))
PY
)"
if [[ -z "${hourly_h0}" || ! -f "${hourly_h0}" ]]; then
  echo "Missing hourly h0 for ${CITY}: ${hourly_h0}" >&2
  exit 1
fi

echo "=== ${CITY}: rebuild parquet from ${hourly_h0} ==="
"${PYTHON_BIN}" "${CODE_UC}/main/build_lczformer_1h_parquet_from_h0.py" \
  --dataset-root "${DATASET_ROOT}" \
  --city "${CITY}" \
  --hourly-h0 "${hourly_h0}" \
  --start-year "${START_YEAR}" \
  --end-year "${END_YEAR}"

echo "=== ${CITY}: done at $(date) ==="
