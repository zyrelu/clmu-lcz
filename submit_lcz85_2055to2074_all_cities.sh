#!/bin/bash --login
# Prepare and submit LCZ85 2055-2074 hybrid continuation for all six UCformer cities.
#
# Uses prepare_local_case_2055to2074_restart.sh with SUBMIT=1 (legacy sbatch submit_csf3.sh).
# Each simulation continues from the LCZ85 2015-2054 restart at 2055-01-01.
#
# Usage:
#   bash submit_lcz85_2055to2074_all_cities.sh
#   DRY_RUN=1 bash submit_lcz85_2055to2074_all_cities.sh

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_ROOT="${PROJECT_ROOT}/code/clmu_lcz"
PREPARE="${CODE_ROOT}/prepare_local_case_2055to2074_manual.sh"
LOG_DIR="${CODE_ROOT}/3_output/lcz85_2055to2074_submit"
DRY_RUN="${DRY_RUN:-0}"

CITIES=(London Newyork Shanghai Singapore SaoP Rome)
declare -A CITY_CASE=(
  [London]=London_lcz
  [Newyork]=Newyork_lcz
  [Shanghai]=shanghai_lcz
  [Singapore]=Singapore_lcz
  [SaoP]=SaoP_lcz
  [Rome]=Rome_lcz
)

mkdir -p "${LOG_DIR}"
ts="$(date +%Y%m%d_%H%M%S)"
manifest="${LOG_DIR}/submit_manifest_${ts}.txt"
: > "${manifest}"

echo "LCZ85 2055-2074 continuation submit  DRY_RUN=${DRY_RUN}" | tee -a "${manifest}"
echo "Host: $(hostname)  Time: $(date)" | tee -a "${manifest}"

submitted=0
failed=0
for grid in "${CITIES[@]}"; do
  echo "" | tee -a "${manifest}"
  echo "========== ${grid} ==========" | tee -a "${manifest}"

  log_file="${LOG_DIR}/prepare_${grid}_${ts}.log"
  submit_flag=0
  [[ "${DRY_RUN}" == "1" ]] || submit_flag=1

  if ! GRIDNAME="${grid}" SUBMIT="${submit_flag}" bash "${PREPARE}" > "${log_file}" 2>&1; then
    echo "FAILED ${grid}: prepare error (see ${log_file})" | tee -a "${manifest}"
    tail -5 "${log_file}" | tee -a "${manifest}"
    failed=$((failed + 1))
    continue
  fi

  if [[ "${DRY_RUN}" == "1" ]]; then
    echo "DRY_RUN OK ${grid}" | tee -a "${manifest}"
    continue
  fi

  job_id="$(grep -Eo 'Submitted batch job [0-9]+' "${log_file}" | awk '{print $4}' | tail -1 || true)"
  if [[ -n "${job_id}" ]]; then
    echo "SUBMITTED ${grid} job_id=${job_id}" | tee -a "${manifest}"
    submitted=$((submitted + 1))
  else
    echo "FAILED ${grid}: no Slurm job id captured (see ${log_file})" | tee -a "${manifest}"
    failed=$((failed + 1))
  fi
done

echo "" | tee -a "${manifest}"
echo "Done: submitted=${submitted} failed=${failed} manifest=${manifest}" | tee -a "${manifest}"
