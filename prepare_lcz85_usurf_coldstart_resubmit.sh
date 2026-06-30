#!/bin/bash --login
# Prepare and submit a cold-start 2015-2054 CLMU-LCZ rerun with LCZ85+U-Surf 1km surface data.
#
# Usage:
#   GRIDNAME=London bash prepare_lcz85_usurf_coldstart_resubmit.sh
#   GRIDNAME=London SUBMIT=1 bash prepare_lcz85_usurf_coldstart_resubmit.sh
#   GRIDNAME=all SUBMIT=1 bash prepare_lcz85_usurf_coldstart_resubmit.sh
#
# Requires existing CSF3 cases under yuzhang/cesm_cases/*_lcz with submit_csf3.sh.

set -euo pipefail

PROJECT_ROOT=/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang
CODE_ROOT="${PROJECT_ROOT}/code/clmu_lcz"
SURF_DIR="${CODE_ROOT}/1_input/surface_input/case_cesm_lcz"
VALIDATOR="${CODE_ROOT}/1_input/surface_input/validate_lcz10_surface.py"
SUBMIT="${SUBMIT:-0}"
GRIDNAME="${GRIDNAME:-all}"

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
  echo "Could not find Python < 3.13 for CIME xmlchange." >&2
  exit 1
}

run_case_pytool() {
  "${COMPAT_PYTHON}" "$@"
}

set_env_run_entry() {
  local file="$1"
  local key="$2"
  local value="$3"
  [[ -f "${file}" ]] || return 0
  if grep -q "<entry id=\"${key}\"" "${file}"; then
    sed -i -E "s|(<entry id=\"${key}\" value=\")[^\"]*(\")|\1${value}\2|" "${file}"
  fi
}

patch_lnd_hist_settings() {
  local lnd_in="$1"
  [[ -f "${lnd_in}" ]] || return 0
  "${COMPAT_PYTHON}" - "${lnd_in}" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text()

hist_fincl1 = (
    " hist_fincl1 = 'TSA', 'TBOT', 'TSKIN', 'EFLX_LH_TOT', 'FSH', 'FIRA', 'FSA', 'FSDS', 'FLDS', 'FGR', "
    "'URBAN_AC', 'URBAN_HEAT', 'TG', 'TV', 'RAIN', 'SNOW', 'WIND', 'QBOT', 'PBOT', 'TREFMXAV', 'TREFMNAV', "
    "'RH2M', 'FSNO', 'ELAI'"
)
replacements = [
    (r"(?m)^ hist_mfilt = .*", " hist_mfilt = 240"),
    (r"(?m)^ hist_nhtfrq = .*", " hist_nhtfrq = 1"),
    (r"(?m)^ hist_dov2xy = .*", " hist_dov2xy = .false."),
    (r"(?m)^ hist_empty_htapes = .*", " hist_empty_htapes = .true."),
    (r"(?m)^ hist_type1d_pertape = .*", " hist_type1d_pertape = 'LAND'"),
    (r"(?m)^ hist_avgflag_pertape = .*", " hist_avgflag_pertape = 'A'"),
    (r"(?m)^ hist_fincl1 = .*(\n[ \t]+'[^']*'.*)*", hist_fincl1),
]
for pattern, repl in replacements:
    if re.search(pattern, text):
        text = re.sub(pattern, repl, text, count=1)
    elif repl.startswith(" hist_dov2xy"):
        text = re.sub(r"(?m)^ hist_fields_list_file = .*", lambda m: m.group(0) + "\n hist_dov2xy = .false.\n hist_empty_htapes = .true.\n hist_type1d_pertape = 'LAND'", text, count=1)
    elif repl.startswith(" hist_avgflag_pertape"):
        text = re.sub(r"(?m)^ hist_nhtfrq = .*", lambda m: m.group(0) + "\n hist_avgflag_pertape = 'A'", text, count=1)

if "hist_dov2xy" not in text:
    text = re.sub(
        r"(?m)^ hist_fields_list_file = .*",
        lambda m: m.group(0) + "\n hist_dov2xy = .false.\n hist_empty_htapes = .true.\n hist_type1d_pertape = 'LAND'",
        text,
        count=1,
    )
if "hist_avgflag_pertape" not in text:
    text = re.sub(r"(?m)^ hist_nhtfrq = .*", lambda m: m.group(0) + "\n hist_avgflag_pertape = 'A'", text, count=1)
if not re.search(r"(?m)^ hist_fincl1 = ", text):
    text = re.sub(r"(?m)^ hist_mfilt = .*", hist_fincl1 + "\n hist_mfilt = 240", text, count=1)

path.write_text(text)
PY
  echo "  patched hist settings in ${lnd_in}"
}

sync_run_namelists() {
  local case_dir="$1"
  local run_dir="$2"
  local surf="$3"

  mkdir -p "${run_dir}"

  pushd "${case_dir}" >/dev/null
  if [[ -x "./preview_namelists" ]]; then
    if ./preview_namelists; then
      echo "  regenerated namelists via preview_namelists"
    else
      echo "  preview_namelists failed; applying direct lnd_in hist patch" >&2
    fi
  fi
  popd >/dev/null

  copy_case_namelist() {
    local nf="$1"
    for src in \
      "${case_dir}/CaseDocs/${nf}" \
      "${case_dir}/Buildconf/clmconf/${nf}" \
      "${case_dir}/Buildconf/datmconf/${nf}"; do
      if [[ -f "${src}" ]]; then
        cp "${src}" "${run_dir}/${nf}"
        echo "  synced ${nf} from ${src}"
        return 0
      fi
    done
    for bk in "${run_dir}"/pre_* "${run_dir}"/../run_backup_*; do
      if [[ -f "${bk}/${nf}" ]]; then
        cp "${bk}/${nf}" "${run_dir}/${nf}"
        echo "  restored ${nf} from ${bk}"
        return 0
      fi
    done
    return 1
  }

  for nf in lnd_in drv_in drv_flds_in datm_in; do
    copy_case_namelist "${nf}" || true
  done

  for lnd_in in \
    "${run_dir}/lnd_in" \
    "${case_dir}/CaseDocs/lnd_in" \
    "${case_dir}/Buildconf/clmconf/lnd_in"; do
    patch_lnd_hist_settings "${lnd_in}"
  done

  [[ -f "${case_dir}/Buildconf/clmconf/namelist" ]] && {
    sed -i "s|^fsurdat = .*|fsurdat = '${surf}'|" "${case_dir}/Buildconf/clmconf/namelist"
    sed -i "s|^hist_mfilt = .*|hist_mfilt = 240|" "${case_dir}/Buildconf/clmconf/namelist"
    grep -q "^hist_type1d_pertape" "${case_dir}/Buildconf/clmconf/namelist" || \
      sed -i "/^hist_mfilt = /i hist_type1d_pertape = 'LAND'" "${case_dir}/Buildconf/clmconf/namelist"
    grep -q "^hist_dov2xy" "${case_dir}/Buildconf/clmconf/namelist" || \
      sed -i "/^hist_type1d_pertape = /i hist_dov2xy = .false.\nhist_empty_htapes = .true." "${case_dir}/Buildconf/clmconf/namelist"
  }

  [[ -f "${run_dir}/lnd_in" ]] && \
    sed -i "s|^ fsurdat = .*| fsurdat = '${surf}'|" "${run_dir}/lnd_in"

  if [[ -f "${run_dir}/drv_in" ]]; then
    sed -i -E 's/^[[:space:]]*start_ymd = .*/  start_ymd = 20150101/' "${run_dir}/drv_in"
    sed -i -E 's/^[[:space:]]*stop_n = .*/  stop_n = 40/' "${run_dir}/drv_in"
    sed -i -E 's/^[[:space:]]*stop_option = .*/  stop_option = "nyears"/' "${run_dir}/drv_in"
    sed -i -E 's/^[[:space:]]*restart_ymd = .*/  restart_ymd = -999/' "${run_dir}/drv_in"
    sed -i -E 's/^[[:space:]]*start_type = .*/  start_type = "startup"/' "${run_dir}/drv_in"
  fi

  rm -f "${run_dir}"/rpointer.lnd "${run_dir}"/rpointer.drv "${run_dir}"/rpointer.atm
}

sync_datm_forcing() {
  local case_dir="$1"
  local run_dir="$2"
  local grid="$3"
  local stream_name="datm.streams.txt.CLM1PT.CLM_USRDAT"
  local stream_src=""
  local datm_nc="${CODE_ROOT}/1_input/datm_files/${grid}/CLM1PT_data/CTSM_DATM_${grid}_2015-2054.nc"

  for cand in \
    "${case_dir}/CaseDocs/pre_2055_2074_switch_20260413/${stream_name}" \
    "${run_dir}/pre_2055_2074_switch_20260413/${stream_name}"; do
    if [[ -f "${cand}" ]]; then
      stream_src="${cand}"
      break
    fi
  done

  [[ -f "${datm_nc}" ]] || {
    echo "Missing DATM forcing file: ${datm_nc}" >&2
    exit 1
  }

  if [[ -n "${stream_src}" ]]; then
    cp "${stream_src}" "${run_dir}/${stream_name}"
    [[ -d "${case_dir}/Buildconf/datmconf" ]] && \
      cp "${stream_src}" "${case_dir}/Buildconf/datmconf/${stream_name}"
  elif [[ -f "${run_dir}/${stream_name}" ]]; then
    sed -i "s|CTSM_DATM_${grid}_2055-2074.nc|CTSM_DATM_${grid}_2015-2054.nc|g" \
      "${run_dir}/${stream_name}"
  else
    cat > "${run_dir}/${stream_name}" <<EOF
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
     ${CODE_ROOT}/1_input/datm_files/${grid}/CLM1PT_data
  </filePath>
  <fileNames>
     CTSM_DATM_${grid}_2015-2054.nc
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
     ${CODE_ROOT}/1_input/datm_files/${grid}/CLM1PT_data
  </filePath>
  <fileNames>
     CTSM_DATM_${grid}_2015-2054.nc
  </fileNames>
  <offset>
      0
  </offset>
</fieldInfo>
</file>
EOF
  fi

  for aux in datm.streams.txt.presaero.clim_2000 datm.streams.txt.topo.observed; do
    if [[ ! -f "${run_dir}/${aux}" ]]; then
      for src in \
        "${case_dir}/Buildconf/datmconf/${aux}" \
        "${case_dir}/CaseDocs/${aux}" \
        "${PROJECT_ROOT}/cesm_scratch/London_lcz/run/${aux}"; do
        if [[ -f "${src}" ]]; then
          cp "${src}" "${run_dir}/${aux}"
          echo "  restored ${aux} from ${src}"
          break
        fi
      done
    fi
  done

  if [[ -f "${run_dir}/datm_in" ]]; then
    sed -i -E 's|streams = "datm\.streams\.txt\.CLM1PT\.CLM_USRDAT [0-9]+ [0-9]+ [0-9]+"|streams = "datm.streams.txt.CLM1PT.CLM_USRDAT 2015 2015 2054"|' \
      "${run_dir}/datm_in"
  fi
}

declare -A CITY_CASE CITY_GRID
CITY_CASE=(
  [London]=London_lcz
  [Newyork]=Newyork_lcz
  [Shanghai]=shanghai_lcz
  [Singapore]=Singapore_lcz
  [SaoP]=SaoP_lcz
  [Rome]=Rome_lcz
)
CITY_GRID=(
  [London]=London
  [Newyork]=Newyork
  [Shanghai]=Shanghai
  [Singapore]=Singapore
  [SaoP]=SaoP
  [Rome]=Rome
)

prepare_city() {
  local city="$1"
  local case_name="${CITY_CASE[$city]}"
  local grid="${CITY_GRID[$city]}"
  local case_dir="${PROJECT_ROOT}/cesm_cases/${case_name}"
  local run_dir="${PROJECT_ROOT}/cesm_scratch/${case_name}/run"
  local surf="${SURF_DIR}/surfdata_1x1_${grid}_detailed_simyr2000_c250623lcz85usurf.nc"
  local backup_tag
  backup_tag="$(date +%Y%m%d_%H%M%S)"

  [[ -f "${surf}" ]] || { echo "Missing LCZ85+U-Surf 1km surface: ${surf}" >&2; exit 1; }
  "${COMPAT_PYTHON}" "${VALIDATOR}" "${surf}"

  [[ -d "${case_dir}" ]] || { echo "Missing case dir: ${case_dir}" >&2; exit 1; }
  [[ -x "${case_dir}/xmlchange" ]] || { echo "Missing xmlchange in ${case_dir}" >&2; exit 1; }

  mkdir -p "${case_dir}/pre_lcz85_usurf_coldstart_${backup_tag}"
  [[ -f "${case_dir}/Buildconf/clmconf/namelist" ]] && \
    cp "${case_dir}/Buildconf/clmconf/namelist" "${case_dir}/pre_lcz85_usurf_coldstart_${backup_tag}/"

  if [[ -d "${run_dir}" ]]; then
    mkdir -p "${run_dir}/../run_backup_c240702_${backup_tag}"
    shopt -s nullglob
    for f in "${run_dir}"/*.nc "${run_dir}"/*.bin "${run_dir}"/rpointer.*; do
      [[ -e "${f}" ]] && mv "${f}" "${run_dir}/../run_backup_c240702_${backup_tag}/"
    done
    shopt -u nullglob
  fi

  cat > "${case_dir}/user_nl_clm" <<EOF
fsurdat = '${surf}'
use_lcz = .true.
urban_hac = 'ON_WASTEHEAT'
stream_fldfilename_urbantv = '${CODE_ROOT}/1_input/tbuildmax_input/CTSM52_tbuildmax_OlesonFeddema_2020_0.9x1.25_simyr1849-2106_c240509.nc'
stream_year_first_urbantv = 2015
stream_year_last_urbantv = 2054
model_year_align_urbantv = 2015
hist_empty_htapes = .true.
hist_dov2xy = .false.
hist_type1d_pertape = 'LAND'
hist_nhtfrq = 1
hist_mfilt = 240
hist_avgflag_pertape = 'A'
hist_fincl1 = 'TSA','TBOT','TSKIN','EFLX_LH_TOT','FSH','FIRA','FSA','FSDS','FLDS','FGR','URBAN_AC','URBAN_HEAT','TG','TV','RAIN','SNOW','WIND','QBOT','PBOT','TREFMXAV','TREFMNAV','RH2M','FSNO','ELAI'
EOF

  pushd "${case_dir}" >/dev/null
  set_env_run_entry "${case_dir}/env_run.xml" RUN_TYPE startup
  set_env_run_entry "${case_dir}/env_run.xml" RUN_STARTDATE 2015-01-01
  set_env_run_entry "${case_dir}/env_run.xml" STOP_OPTION nyears
  set_env_run_entry "${case_dir}/env_run.xml" STOP_N 40
  set_env_run_entry "${case_dir}/env_run.xml" REST_OPTION nyears
  set_env_run_entry "${case_dir}/env_run.xml" REST_N 5
  set_env_run_entry "${case_dir}/env_run.xml" RESUBMIT 0
  set_env_run_entry "${case_dir}/env_run.xml" CONTINUE_RUN FALSE
  set_env_run_entry "${case_dir}/env_run.xml" CLM_FORCE_COLDSTART on
  set_env_run_entry "${case_dir}/env_run.xml" DATM_CLMNCEP_YR_START 2015
  set_env_run_entry "${case_dir}/env_run.xml" DATM_CLMNCEP_YR_END 2054
  set_env_run_entry "${case_dir}/env_run.xml" DATM_CLMNCEP_YR_ALIGN 2015
  set_env_run_entry "${case_dir}/env_run.xml" DOUT_S FALSE
  popd >/dev/null

  sync_run_namelists "${case_dir}" "${run_dir}" "${surf}"
  sync_datm_forcing "${case_dir}" "${run_dir}" "${grid}"

  if [[ ! -f "${case_dir}/submit_csf3.sh" ]]; then
    cat > "${case_dir}/submit_csf3.sh" <<EOF
#!/bin/bash --login
#SBATCH -p serial
#SBATCH -t 2-0
#SBATCH --job-name=${case_name}_l85
#SBATCH --output=${case_name}_lcz85usurf.%j

CASEROOT="${case_dir}"
RUNDIR="${run_dir}"
EXEROOT="${PROJECT_ROOT}/cesm_scratch/${case_name}/bld"

module purge
module load compilers/intel/oneapi/2024.2.0
module load mpi/intel-oneapi-2024.2.0/openmpi/4.1.8
module load libs/intel-oneapi-2024.2.0/netcdfc/4.9.3
module load libs/intel-oneapi-2024.2.0/netcdff/4.6.1

export OMP_STACKSIZE=256M
export NETCDF_C_PATH=/opt/apps/libs/intel-oneapi-2024.2.0/netcdfc/4.9.3
export NETCDF_FORTRAN_PATH=/opt/apps/libs/intel-oneapi-2024.2.0/netcdff/4.6.1
export MKLROOT=/opt/apps/compilers/intel/oneapi/2024.2.0/mkl/2024.2
export LD_LIBRARY_PATH=\${MKLROOT}/lib/intel64:\${LD_LIBRARY_PATH}

cd "\${RUNDIR}"
"\${EXEROOT}/cesm.exe" 2>&1 | tee cesm.log.\$SLURM_JOB_ID
EOF
    chmod +x "${case_dir}/submit_csf3.sh"
  fi

  cat > "${case_dir}/LCZ85_USURF_RESUBMIT_NOTE.txt" <<EOF
LCZ85+U-Surf 1km cold-start rerun prepared ${backup_tag}
City: ${city}
Case: ${case_name}
Surface: ${surf}
Run: 2015-2054, STOP_N=40 cold start (single 40-year segment)
Old run artifacts moved to: cesm_scratch/${case_name}/run_backup_c240702_${backup_tag}
EOF

  echo "Prepared ${case_name} with ${surf}"

  if [[ "${SUBMIT}" == "1" ]]; then
    if command -v sbatch >/dev/null 2>&1; then
      job_id="$(sbatch "${case_dir}/submit_csf3.sh" | awk '{print $NF}')"
      echo "Submitted ${case_name}: job ${job_id}"
    elif command -v qsub >/dev/null 2>&1; then
      job_id="$(qsub "${case_dir}/submit_csf3.sh")"
      echo "Submitted ${case_name}: job ${job_id}"
    else
      echo "No sbatch/qsub found; case prepared but not submitted." >&2
      exit 1
    fi
  fi
}

if [[ "${GRIDNAME}" == "all" ]]; then
  for city in London Newyork Shanghai Singapore SaoP Rome; do
    prepare_city "${city}"
  done
else
  [[ -n "${CITY_CASE[$GRIDNAME]+x}" ]] || {
    echo "Unknown GRIDNAME=${GRIDNAME}" >&2
    exit 1
  }
  prepare_city "${GRIDNAME}"
fi

echo "Done. Set SUBMIT=1 to queue jobs after surfaces are built."
