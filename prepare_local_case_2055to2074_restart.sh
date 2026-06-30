#!/bin/bash --login

# Prepare an in-place 2055-2074 restart continuation using the historically
# successful local CSF3 case workflow.
#
# Usage:
#   GRIDNAME=London bash prepare_local_case_2055to2074_restart.sh
#   GRIDNAME=London ANALYSIS_DISCARD_YEARS=5 bash prepare_local_case_2055to2074_restart.sh
#   GRIDNAME=London SUBMIT=1 bash prepare_local_case_2055to2074_restart.sh
#   GRIDNAME=London SUBMIT=1 SUBMIT_MODE=case bash prepare_local_case_2055to2074_restart.sh
#
# Notes on spin-up / warm-up:
# - This workflow continues from the existing 2055-01-01 restart written by the
#   successful 2015-2054 local case, so no additional model warm-up is inserted
#   before the continuation itself.
# - If you want a conservative post-restart discard window for analysis only,
#   set ANALYSIS_DISCARD_YEARS (for example 5). The run still starts at 2055.

set -euo pipefail

PROJECT_ROOT=/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang

find_compatible_python() {
  local candidate
  for candidate in \
    "${PROJECT_ROOT}/miniconda3/bin/python3" \
    /usr/bin/python3 \
    /usr/bin/python3.9
  do
    if [[ -x "${candidate}" ]] && "${candidate}" - <<'PY' >/dev/null 2>&1
import sys
raise SystemExit(0 if sys.version_info < (3, 13) else 1)
PY
    then
      printf '%s\n' "${candidate}"
      return 0
    fi
  done
  return 1
}

COMPAT_PYTHON="$(find_compatible_python)" || {
  echo "Could not find a Python interpreter compatible with CIME xml tools (< 3.13)." >&2
  exit 1
}
export PATH="$(dirname "${COMPAT_PYTHON}"):${PATH}"

run_case_pytool() {
  "${COMPAT_PYTHON}" "$@"
}

export GRIDNAME="${GRIDNAME:?Set GRIDNAME to one of: London, Newyork, Shanghai, Singapore, SaoP, Rome}"
export START="${START:-2055}"
export END="${END:-2074}"
export STOP_N="${STOP_N:-20}"
export REST_N="${REST_N:-5}"
export RESTART_DATE="${RESTART_DATE:-2055-01-01}"
export ANALYSIS_DISCARD_YEARS="${ANALYSIS_DISCARD_YEARS:-0}"
export PREVIEW="${PREVIEW:-0}"
export SUBMIT="${SUBMIT:-0}"
export SUBMIT_MODE="${SUBMIT_MODE:-legacy}"

declare -A CITY_CASE CITY_DATM_DIR
CITY_CASE=(
    [London]=London_lcz
    [Newyork]=Newyork_lcz
    [Shanghai]=shanghai_lcz
    [Singapore]=Singapore_lcz
    [SaoP]=SaoP_lcz
    [Rome]=Rome_lcz
)
CITY_DATM_DIR=(
    [London]=London
    [Newyork]=Newyork
    [Shanghai]=Shanghai
    [Singapore]=Singapore
    [SaoP]=SaoP
    [Rome]=Rome
)

if [[ -z "${CITY_CASE[$GRIDNAME]+x}" ]]; then
    echo "Unknown GRIDNAME=${GRIDNAME}" >&2
    exit 1
fi

CASE_NAME="${CITY_CASE[$GRIDNAME]}"
DATM_CITY_DIR="${CITY_DATM_DIR[$GRIDNAME]}"
CASE_DIR="${PROJECT_ROOT}/cesm_cases/${CASE_NAME}"
RUN_DIR="${PROJECT_ROOT}/cesm_scratch/${CASE_NAME}/run"
EXE_ROOT="${PROJECT_ROOT}/cesm_scratch/${CASE_NAME}/bld"
STREAM_FILE="${CASE_DIR}/user_datm.streams.txt.CLM1PT.CLM_USRDAT"
BACKUP_DIR="${CASE_DIR}/pre_local_restart_2055to2074_$(date +%Y%m%d_%H%M%S)"
NOTE_FILE="${CASE_DIR}/POST_RESTART_SPINUP_NOTE_2055to2074.txt"
FORCING_DIR="${PROJECT_ROOT}/code/clmu_lcz/1_input/datm_files/${DATM_CITY_DIR}/CLM1PT_data"
FORCING_FILE="CTSM_DATM_${DATM_CITY_DIR}_${START}-${END}.nc"

CLM_RESTART="${RUN_DIR}/${CASE_NAME}.clm2.r.${RESTART_DATE}-00000.nc"
CPL_RESTART="${RUN_DIR}/${CASE_NAME}.cpl.r.${RESTART_DATE}-00000.nc"
DATM_RS1="${RUN_DIR}/${CASE_NAME}.datm.rs1.${RESTART_DATE}-00000.bin"

require_file() {
    local path="$1"
    [[ -f "${path}" ]] || {
        echo "Missing required file: ${path}" >&2
        exit 1
    }
}

set_namelist_value() {
  local file="$1"
  local key="$2"
  local value="$3"

  require_file "${file}"
  grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}" || {
    echo "Missing namelist entry ${key} in ${file}" >&2
    exit 1
  }
  sed -i -E "s|^([[:space:]]*${key}[[:space:]]*=[[:space:]]*).*$|\\1${value}|" "${file}"
}

sync_legacy_run_inputs() {
  local restart_ymd datm_restart run_stream_file

  restart_ymd="${RESTART_DATE//-/}"
  datm_restart="${RUN_DIR}/${CASE_NAME}.datm.r.${RESTART_DATE}-00000.nc"
  run_stream_file="${RUN_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT"

  require_file "${RUN_DIR}/drv_in"
  cp "${STREAM_FILE}" "${run_stream_file}"

  set_namelist_value "${RUN_DIR}/drv_in" restart_n "${REST_N}"
  set_namelist_value "${RUN_DIR}/drv_in" restart_option '"nyears"'
  set_namelist_value "${RUN_DIR}/drv_in" restart_ymd "-999"
  set_namelist_value "${RUN_DIR}/drv_in" start_ymd "${restart_ymd}"
  set_namelist_value "${RUN_DIR}/drv_in" stop_n "${STOP_N}"
  set_namelist_value "${RUN_DIR}/drv_in" stop_option '"nyears"'

  printf './%s\n' "$(basename "${CLM_RESTART}")" > "${RUN_DIR}/rpointer.lnd"
  printf '%s\n' "$(basename "${CPL_RESTART}")" > "${RUN_DIR}/rpointer.drv"

  if [[ -f "${datm_restart}" ]]; then
    printf '%s\n%s\n' \
      "$(basename "${datm_restart}")" \
      "$(basename "${DATM_RS1}")" \
      > "${RUN_DIR}/rpointer.atm"
  fi
}

require_file "${CASE_DIR}/xmlchange"
require_file "${CASE_DIR}/env_run.xml"
require_file "${CASE_DIR}/submit_csf3.sh"
require_file "${STREAM_FILE}"
require_file "${FORCING_DIR}/${FORCING_FILE}"
require_file "${CLM_RESTART}"
require_file "${CPL_RESTART}"
require_file "${DATM_RS1}"

mkdir -p "${BACKUP_DIR}"
cp "${CASE_DIR}/env_run.xml" "${BACKUP_DIR}/"
cp "${STREAM_FILE}" "${BACKUP_DIR}/"
[[ -f "${CASE_DIR}/env_mach_specific.xml" ]] && cp "${CASE_DIR}/env_mach_specific.xml" "${BACKUP_DIR}/"
[[ -f "${CASE_DIR}/submit_csf3.sh" ]] && cp "${CASE_DIR}/submit_csf3.sh" "${BACKUP_DIR}/"
[[ -f "${CASE_DIR}/user_nl_datm" ]] && cp "${CASE_DIR}/user_nl_datm" "${BACKUP_DIR}/"
[[ -f "${RUN_DIR}/drv_in" ]] && cp "${RUN_DIR}/drv_in" "${BACKUP_DIR}/drv_in"
[[ -f "${RUN_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT" ]] && cp "${RUN_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT" "${BACKUP_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT"
[[ -f "${RUN_DIR}/rpointer.lnd" ]] && cp "${RUN_DIR}/rpointer.lnd" "${BACKUP_DIR}/rpointer.lnd"
[[ -f "${RUN_DIR}/rpointer.drv" ]] && cp "${RUN_DIR}/rpointer.drv" "${BACKUP_DIR}/rpointer.drv"
[[ -f "${RUN_DIR}/rpointer.atm" ]] && cp "${RUN_DIR}/rpointer.atm" "${BACKUP_DIR}/rpointer.atm"

pushd "${CASE_DIR}" >/dev/null
run_case_pytool ./xmlchange RUN_TYPE=hybrid
run_case_pytool ./xmlchange RUN_REFCASE="${CASE_NAME}"
run_case_pytool ./xmlchange RUN_REFDATE="${RESTART_DATE}"
run_case_pytool ./xmlchange GET_REFCASE=FALSE
run_case_pytool ./xmlchange RUN_STARTDATE="${RESTART_DATE}"
run_case_pytool ./xmlchange STOP_OPTION=nyears
run_case_pytool ./xmlchange STOP_N="${STOP_N}"
run_case_pytool ./xmlchange REST_OPTION=nyears
run_case_pytool ./xmlchange REST_N="${REST_N}"
run_case_pytool ./xmlchange CONTINUE_RUN=FALSE
run_case_pytool ./xmlchange RESUBMIT=0
run_case_pytool ./xmlchange CLM_FORCE_COLDSTART=off
run_case_pytool ./xmlchange DATM_MODE=CLM1PT
run_case_pytool ./xmlchange DATM_CLMNCEP_YR_START="${START}"
run_case_pytool ./xmlchange DATM_CLMNCEP_YR_END="${END}"
run_case_pytool ./xmlchange DATM_CLMNCEP_YR_ALIGN="${START}"
run_case_pytool ./xmlchange DOUT_S=FALSE
run_case_pytool ./xmlchange JOB_QUEUE=serial --subgroup case.run --force
run_case_pytool ./xmlchange JOB_WALLCLOCK_TIME=2-00:00:00 --subgroup case.run --force
run_case_pytool ./xmlchange EXEROOT="${EXE_ROOT}" --force
run_case_pytool ./xmlchange BUILD_COMPLETE=TRUE --force
run_case_pytool ./xmlchange BUILD_STATUS=0 --force
popd >/dev/null

cat > "${STREAM_FILE}" <<EOF
<?xml version="1.0"?>
<file id="stream" version="1.0">
<dataSource>
   GENERIC
</dataSource>
<domainInfo>
  <variableNames>
     time    time
     lon      lon
     lat      lat
     xc      longitude
     yc      latitude
     area    area
     mask    mask
  </variableNames>
  <filePath>
     ${FORCING_DIR}
  </filePath>
  <fileNames>
     ${FORCING_FILE}
  </fileNames>
</domainInfo>
<fieldInfo>
   <variableNames>
     Tair      tbot
     Wind      wind
     Qair      shum
     Prectmms  precn
     SWdown    swdn
     LWdown    lwdn
     PSurf     pbot
   </variableNames>
  <filePath>
     ${FORCING_DIR}
  </filePath>
  <fileNames>
     ${FORCING_FILE}
  </fileNames>
  <offset>
      0
  </offset>
</fieldInfo>
</file>
EOF

analysis_begin_year=$((START + ANALYSIS_DISCARD_YEARS))
cat > "${NOTE_FILE}" <<EOF
city=${GRIDNAME}
case_name=${CASE_NAME}
restart_date=${RESTART_DATE}
restart_source_case=${CASE_NAME}
restart_source_path=${CLM_RESTART}
forcing_file=${FORCING_DIR}/${FORCING_FILE}
additional_model_spinup_before_run=none
spinup_basis=restart inherits the full 2015-2054 warm-up from the successful local case
recommended_analysis_discard_years_after_restart=${ANALYSIS_DISCARD_YEARS}
recommended_analysis_begin_year=${analysis_begin_year}
note=Set ANALYSIS_DISCARD_YEARS=5 if you want a conservative post-restart adjustment window for analysis only.
EOF

sync_legacy_run_inputs

if [[ "${PREVIEW}" == "1" ]]; then
  if [[ "${SUBMIT_MODE}" != "case" ]]; then
    echo "PREVIEW=1 is only supported with SUBMIT_MODE=case. Use SUBMIT_MODE=legacy to follow the historical direct-submit path." >&2
    exit 1
  fi

    if ! command -v module >/dev/null 2>&1; then
        echo "module command not found. Run this script on a CSF3 login node or set PREVIEW=0 SUBMIT=0." >&2
        exit 1
    fi

    module purge
    module load compilers/intel/oneapi/2024.2.0
    module load mpi/intel-oneapi-2024.2.0/openmpi/4.1.8
    module load libs/intel-oneapi-2024.2.0/netcdfc/4.9.3
    module load libs/intel-oneapi-2024.2.0/netcdff/4.6.1
    module load apps/gcc/perl/5.34.0

    export CESM_SKIP_INPUTDATA_CHECK=1
    pushd "${CASE_DIR}" >/dev/null
    run_case_pytool ./preview_namelists
    popd >/dev/null
fi

if [[ "${SUBMIT}" == "1" ]]; then
    pushd "${CASE_DIR}" >/dev/null
  if [[ "${SUBMIT_MODE}" == "legacy" ]]; then
    sbatch ./submit_csf3.sh
  elif [[ "${SUBMIT_MODE}" == "case" ]]; then
    run_case_pytool ./case.submit --skip-preview-namelist
  else
    echo "Unknown SUBMIT_MODE=${SUBMIT_MODE}. Use legacy or case." >&2
    exit 1
  fi
    popd >/dev/null
fi

cat <<EOF
Prepared local 2055-2074 continuation for ${GRIDNAME}
  case_dir:   ${CASE_DIR}
  run_dir:    ${RUN_DIR}
  exe_root:   ${EXE_ROOT}
  forcing:    ${FORCING_DIR}/${FORCING_FILE}
  restart:    ${CLM_RESTART}
  backup_dir: ${BACKUP_DIR}
  spinup_note:${NOTE_FILE}

Run behavior:
  run_type=hybrid from ${RESTART_DATE}
  stop_n=${STOP_N} years
  rest_n=${REST_N} years
  analysis_discard_years=${ANALYSIS_DISCARD_YEARS}
  submit_mode=${SUBMIT_MODE}
EOF