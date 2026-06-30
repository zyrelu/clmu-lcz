#!/bin/bash --login
# Parallel Table A3 parquet rebuild: metadata once, then 6-city SLURM array.
#
# Usage:
#   bash submit_rebuild_table_a3_parallel.sh
#   KILL_OLD=1 bash submit_rebuild_table_a3_parallel.sh

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_UC="${PROJECT_ROOT}/code/code_UCformer"
PYTHON_BIN="${PROJECT_ROOT}/miniconda3/bin/python"
DATASET_ROOT="${PROJECT_ROOT}/datasets/lcz_transformer_paper_1h"
SBATCH="${CODE_UC}/jobs_1h/rebuild_table_a3_parquet_array.sbatch"

mkdir -p "${CODE_UC}/checkpoints/slurm"

if [[ "${KILL_OLD:-1}" == "1" ]]; then
  echo "Stopping prior sequential rebuild processes (if any)..."
  pkill -f 'rebuild_table_a3_lczformer_1h_chain.sh' 2>/dev/null || true
  pkill -f 'rebuild_lczformer_1h_dataset.py.*table_a3' 2>/dev/null || true
  sleep 2
fi

echo "=== Verify CLMU h0 ==="
"${PYTHON_BIN}" "${CODE_UC}/main/verify_clmu_h0_complete.py" \
  --project-root "${PROJECT_ROOT}" \
  --start-year 2015 \
  --end-year 2054 \
  --require-end-year-file

echo ""
echo "=== Update metadata surf_path (Table A3) ==="
"${PYTHON_BIN}" "${CODE_UC}/main/update_lczformer_metadata_table_a3.py" \
  --dataset-root "${DATASET_ROOT}"

echo ""
echo "=== Submit 6-city parallel SLURM array (NC merge + parquet) ==="
chmod +x "${PROJECT_ROOT}/code/clmu_lcz/rebuild_table_a3_one_city.sh"
job_id="$(sbatch "${SBATCH}" | awk '{print $NF}')"
echo "Submitted array job ${job_id}"
echo "Monitor: squeue -u \$USER -n a3-parq"
echo "Logs:    ${CODE_UC}/checkpoints/slurm/rebuild_a3_parquet_${job_id}_*.out"
echo "Cities:  London(0) Newyork(1) Shanghai(2) Singapore(3) SaoP(4) Rome(5)"
