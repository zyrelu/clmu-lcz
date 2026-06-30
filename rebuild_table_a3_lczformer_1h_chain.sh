#!/bin/bash --login
# Rebuild lcz_transformer_paper_1h after Table A3 CLMU reruns complete.
#
# Usage:
#   bash rebuild_table_a3_lczformer_1h_chain.sh
#   VERIFY_ONLY=1 bash rebuild_table_a3_lczformer_1h_chain.sh
#   SKIP_VERIFY=1 bash rebuild_table_a3_lczformer_1h_chain.sh
#
# Steps:
#   1) verify all six cities have 2015-2054 h0 in cesm_scratch
#   2) patch metadata surf_path -> c240929cesm
#   3) rebuild merged 1h h0 NetCDF per city
#   4) rebuild train/val/test parquet (targets + Table A3 surface + DATM forcing)

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_UC="${PROJECT_ROOT}/code/code_UCformer"
PYTHON_BIN="${PROJECT_ROOT}/miniconda3/bin/python"
DATASET_ROOT="${PROJECT_ROOT}/datasets/lcz_transformer_paper_1h"
SRC_DATASET_ROOT="${PROJECT_ROOT}/datasets/lcz_transformer_paper"
NC_ROOT="${PROJECT_ROOT}/datasets/ucformer/nc/simulations_outcome_lcz_ctsm_1h_table_a3"
START_YEAR="${START_YEAR:-2015}"
END_YEAR="${END_YEAR:-2054}"
CITIES=(London Newyork Shanghai Singapore SaoP Rome)

mkdir -p "${NC_ROOT}"

echo "=== Step 1: Verify CLMU h0 outputs ==="
if [[ "${SKIP_VERIFY:-0}" != "1" ]]; then
  "${PYTHON_BIN}" "${CODE_UC}/main/verify_clmu_h0_complete.py" \
    --project-root "${PROJECT_ROOT}" \
    --start-year "${START_YEAR}" \
    --end-year "${END_YEAR}" \
    --require-end-year-file
else
  echo "SKIP_VERIFY=1: skipping h0 verification"
fi

if [[ "${VERIFY_ONLY:-0}" == "1" ]]; then
  echo "VERIFY_ONLY=1: done."
  exit 0
fi

echo ""
echo "=== Step 2: Update metadata surf_path (Table A3) ==="
"${PYTHON_BIN}" "${CODE_UC}/main/update_lczformer_metadata_table_a3.py" \
  --dataset-root "${DATASET_ROOT}"

echo ""
echo "=== Step 3: Rebuild merged 1h h0 NetCDF ==="
"${PYTHON_BIN}" "${CODE_UC}/main/rebuild_lczformer_1h_dataset.py" \
  --src-dataset-root "${SRC_DATASET_ROOT}" \
  --dst-dataset-root "${DATASET_ROOT}" \
  --dst-nc-root "${NC_ROOT}" \
  --start-year "${START_YEAR}" \
  --end-year "${END_YEAR}" \
  --skip-parquet

echo ""
echo "=== Step 4: Rebuild 1h parquet from new h0 + surf + DATM ==="
for city in "${CITIES[@]}"; do
  meta_json="${DATASET_ROOT}/${city}/metadata.json"
  hourly_h0="$(
    "${PYTHON_BIN}" - <<PY
import json
from pathlib import Path
meta = json.loads(Path("${meta_json}").read_text())
print(meta.get("merged_path", ""))
PY
  )"
  if [[ -z "${hourly_h0}" || ! -f "${hourly_h0}" ]]; then
    echo "Missing hourly h0 for ${city}: ${hourly_h0}" >&2
    exit 1
  fi
  echo "--- ${city} ---"
  "${PYTHON_BIN}" "${CODE_UC}/main/build_lczformer_1h_parquet_from_h0.py" \
    --dataset-root "${DATASET_ROOT}" \
    --city "${city}" \
    --hourly-h0 "${hourly_h0}" \
    --start-year "${START_YEAR}" \
    --end-year "${END_YEAR}"
done

echo ""
echo "=== Step 5: Optional smoke train (GPU) ==="
if [[ "${RUN_SMOKE_TRAIN:-0}" == "1" ]]; then
  sbatch "${CODE_UC}/jobs_1h/smoke_ucformer_cross_attn_v3_pe_gpu.sbatch"
fi

echo ""
echo "Dataset rebuild complete: ${DATASET_ROOT}"
echo "Next: sbatch ${CODE_UC}/jobs_1h/train_test_ucformer_cross_attn_v3_pe_1h.sbatch"
echo "      sbatch ${CODE_UC}/jobs_1h/train_all_methods_table_a3_ready.sbatch"
