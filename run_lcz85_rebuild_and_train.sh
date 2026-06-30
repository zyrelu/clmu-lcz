#!/usr/bin/env bash
# End-to-end: update metadata -> rebuild parquet (6 cities) -> train all models.
#
# Usage:
#   bash run_lcz85_rebuild_and_train.sh
#   SUBMIT_TRAIN=0 bash run_lcz85_rebuild_and_train.sh   # parquet only

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_UC="${PROJECT_ROOT}/code/code_UCformer"
PYTHON="${PROJECT_ROOT}/miniconda3/bin/python"
SUBMIT_TRAIN="${SUBMIT_TRAIN:-1}"

echo "=== Step 1: update LCZ85 metadata ==="
"${PYTHON}" "${CODE_UC}/main/update_lczformer_metadata_lcz85.py"

echo "=== Step 2: verify all cities h0 complete ==="
"${PYTHON}" "${CODE_UC}/main/verify_clmu_h0_complete.py"

echo "=== Step 3: submit parquet rebuild array ==="
REBUILD_JID=$(sbatch "${CODE_UC}/jobs_1h/rebuild_lcz85_parquet_array.sbatch" | awk '{print $4}')
echo "Parquet rebuild array job: ${REBUILD_JID}"

if [[ "${SUBMIT_TRAIN}" == "1" ]]; then
  echo "=== Step 4: submit training jobs (after parquet rebuild) ==="
  TRAIN_JID=$(sbatch --dependency=afterok:"${REBUILD_JID}" \
    "${CODE_UC}/jobs_1h/lcz85/submit_all_lcz85_1h_wrapper.sbatch" | awk '{print $4}')
  echo "Training wrapper job: ${TRAIN_JID}"
else
  echo "SUBMIT_TRAIN=0; skipping training submission"
fi

echo "Done. Monitor:"
echo "  sacct -j ${REBUILD_JID}"
if [[ "${SUBMIT_TRAIN}" == "1" ]]; then
  echo "  sacct -j ${TRAIN_JID}"
fi
