#!/bin/bash --login
# Manual 2055-2074 LCZ85 hybrid continuation prep (no CIME xmlchange).
# Mirrors prepare_local_case_2055to2074_restart.sh sync_legacy_run_inputs + stream update.

set -euo pipefail

PROJECT_ROOT="/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang"
CODE_ROOT="${PROJECT_ROOT}/code/clmu_lcz"

export GRIDNAME="${GRIDNAME:?Set GRIDNAME}"
export START="${START:-2055}"
export END="${END:-2074}"
export STOP_N="${STOP_N:-20}"
export REST_N="${REST_N:-5}"
export RESTART_DATE="${RESTART_DATE:-2055-01-01}"
export SUBMIT="${SUBMIT:-0}"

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

CASE_NAME="${CITY_CASE[$GRIDNAME]}"
DATM_CITY_DIR="${CITY_DATM_DIR[$GRIDNAME]}"
CASE_DIR="${PROJECT_ROOT}/cesm_cases/${CASE_NAME}"
RUN_DIR="${PROJECT_ROOT}/cesm_scratch/${CASE_NAME}/run"
STREAM_FILE="${CASE_DIR}/user_datm.streams.txt.CLM1PT.CLM_USRDAT"
FORCING_DIR="${CODE_ROOT}/1_input/datm_files/${DATM_CITY_DIR}/CLM1PT_data"
FORCING_FILE="CTSM_DATM_${DATM_CITY_DIR}_${START}-${END}.nc"
RESTART_YMD="${RESTART_DATE//-/}"

CLM_RESTART="${RUN_DIR}/${CASE_NAME}.clm2.r.${RESTART_DATE}-00000.nc"
CPL_RESTART="${RUN_DIR}/${CASE_NAME}.cpl.r.${RESTART_DATE}-00000.nc"
DATM_RS1="${RUN_DIR}/${CASE_NAME}.datm.rs1.${RESTART_DATE}-00000.bin"

require_file() {
  [[ -f "$1" ]] || { echo "Missing required file: $1" >&2; exit 1; }
}

set_namelist_value() {
  local file="$1" key="$2" value="$3"
  require_file "${file}"
  grep -Eq "^[[:space:]]*${key}[[:space:]]*=" "${file}" || {
    echo "Missing namelist entry ${key} in ${file}" >&2
    exit 1
  }
  sed -i -E "s|^([[:space:]]*${key}[[:space:]]*=[[:space:]]*).*$|\\1${value}|" "${file}"
}

require_file "${CASE_DIR}/submit_csf3.sh"
require_file "${FORCING_DIR}/${FORCING_FILE}"
require_file "${CLM_RESTART}"
require_file "${CPL_RESTART}"
require_file "${DATM_RS1}"
require_file "${RUN_DIR}/drv_in"

if [[ ! -f "${STREAM_FILE}" ]]; then
  run_stream="${RUN_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT"
  require_file "${run_stream}"
  cp "${run_stream}" "${STREAM_FILE}"
fi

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

cp "${STREAM_FILE}" "${RUN_DIR}/datm.streams.txt.CLM1PT.CLM_USRDAT"

set_namelist_value "${RUN_DIR}/drv_in" restart_n "${REST_N}"
set_namelist_value "${RUN_DIR}/drv_in" restart_option '"nyears"'
set_namelist_value "${RUN_DIR}/drv_in" restart_ymd "-999"
set_namelist_value "${RUN_DIR}/drv_in" start_ymd "${RESTART_YMD}"
set_namelist_value "${RUN_DIR}/drv_in" stop_n "${STOP_N}"
set_namelist_value "${RUN_DIR}/drv_in" stop_option '"nyears"'
set_namelist_value "${RUN_DIR}/drv_in" start_type '"continue"'

printf './%s\n' "$(basename "${CLM_RESTART}")" > "${RUN_DIR}/rpointer.lnd"
printf '%s\n' "$(basename "${CPL_RESTART}")" > "${RUN_DIR}/rpointer.drv"
printf '%s\n' "$(basename "${DATM_RS1}")" > "${RUN_DIR}/rpointer.atm"

cat > "${CASE_DIR}/POST_RESTART_SPINUP_NOTE_2055to2074.txt" <<EOF
city=${GRIDNAME}
case_name=${CASE_NAME}
restart_date=${RESTART_DATE}
restart_source_path=${CLM_RESTART}
forcing_file=${FORCING_DIR}/${FORCING_FILE}
manual_prepare=prepare_local_case_2055to2074_manual.sh
lcz85_continuation=true
EOF

echo "Prepared manual 2055-2074 continuation for ${GRIDNAME}"
echo "  run_dir:  ${RUN_DIR}"
echo "  forcing:  ${FORCING_DIR}/${FORCING_FILE}"
echo "  restart:  ${CLM_RESTART}"
echo "  drv_in:   start_ymd=${RESTART_YMD} stop_n=${STOP_N} start_type=continue"

if [[ "${SUBMIT}" == "1" ]]; then
  pushd "${CASE_DIR}" >/dev/null
  sbatch ./submit_csf3.sh
  popd >/dev/null
fi
