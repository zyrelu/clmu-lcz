#!/bin/bash --login
#$ -cwd
#$ -pe smp.pe 2

# Shanghai CESM_LCZ case following the official single-point CESM_LCZ scripts,
# with only the Shanghai-specific forcing, domain, surface, and timing changed.

set -euo pipefail

export GRIDNAME=Shanghai

# qsub Shanghai_ucformer_cesmlcz.sh

export CASE_SCRIPT=/p/project/clm5.0/cime/scripts
export CASE_ROOT=/p/scratch/CESMDATAROOT/CaseOutputs/ucformer_lcz
export ARCHIVE_ROOT=/p/scratch/CESMDATAROOT/Archive
export CASE_NAME=${CASE_ROOT}/${GRIDNAME}_cesmlcz_2015to2054
export CASE_BASENAME=${GRIDNAME}_cesmlcz_2015to2054
export MACH=ubuntu-latest
export COMPSET=2000_DATM%1PT_CLM50%SP_SICE_SOCN_SROF_SGLC_SWAV
export RES=CLM_USRDAT

# Base directories. Update these if you stage inputs elsewhere or run via a container bind mount.
export PROJECT_ROOT=/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang
export CODE_ROOT=${PROJECT_ROOT}/code
export UC_DATA_ROOT=${PROJECT_ROOT}/datasets/ucformer
export INPUTDATA=/p/scratch/CESMDATAROOT/inputdata

# Simulation period inferred from the Shanghai DATM forcing file.
export START=2015
export END=2054
export FORCING_DATE=${START}-${END}

# Shanghai representative point from UCformer processed/generalization data.
export LAT=31.13
export LON=121.28

# The converted Shanghai DATM file is on a 3-hour cadence.
export TIMESPACE=180
export SECOND=60
export STARTMONTH=01
export STARTDAY=01
export STARTTIME=0
export START_TOD=$((STARTTIME * 3600))
export OFFSET=$(( -1 * TIMESPACE * SECOND ))
export ATM_NCPL=$(((24 * 60) / TIMESPACE))

# No spinup here; run exactly over the available Shanghai forcing records.
export SPINUP=0
export ANALYSIS=116800
export TIMESTEP=$((SPINUP + ANALYSIS))
export TOTALTIME=$((TIMESTEP * TIMESPACE))

# REQUIRED INPUTS
# 1) Shanghai domain file (not present in the repo yet)
export ATMDOM_PATH=${CODE_ROOT}/1_input/domain_files
export ATMDOM_FILE=domain.lnd.domain.lnd.1x1_${GRIDNAME}_noocean.nc_domain.ocn_noocean.nc.210525.nc

# 2) Shanghai LCZ-enabled surface file (not present in the repo yet)
export SURF=${CODE_ROOT}/1_input/surface_input/case_cesm_lcz/surfdata_1x1_${GRIDNAME}_detailed_simyr2000_c240702cesm.nc

# 3) Shanghai forcing file converted to a CTSM DATM 1PT stream layout
#    The raw UCformer forcing file exists, but it must be reformatted before use.
export RAW_UCFORMER_FORCING=${UC_DATA_ROOT}/nc/DATM/${GRIDNAME}_forcing_from${START}to${END}.nc
export FORCING_PATH=${CODE_ROOT}/1_input/datm_files/${GRIDNAME}/CLM1PT_data
export FORCING=${CODE_ROOT}/1_input/datm_files
export FORCING_FILE=CTSM_DATM_${GRIDNAME}_${FORCING_DATE}.nc

# 4) LCZ-aware SourceMods and T_BUILDING_MAX stream
export SOURCE_MODS=${CODE_ROOT}/0_SourceMods/case_lcz/src.clm
export TBUILDMAX_STREAM=${CODE_ROOT}/1_input/tbuildmax_input/CTSM52_tbuildmax_OlesonFeddema_2020_0.9x1.25_simyr1849-2106_c240509.nc
SOURCE_MOD_FILES=(
  LandunitType.F90
  UrbanParamsType.F90
)
export GFORTRAN_COMPAT=${CODE_ROOT}/2_jobscript/case_cesm_lcz/gfortran_compat.sh
export CC=gcc
export CXX=g++
export FC=${GFORTRAN_COMPAT}
export F77=${GFORTRAN_COMPAT}
export MPIFC=${GFORTRAN_COMPAT}
export NETCDF_PATH=/usr
export NETCDF_C_PATH=/usr
export NETCDF_FORTRAN_PATH=/usr
export BLASLAPACK_PATH=/usr/lib64

for required_path in \
  "${ATMDOM_PATH}/${ATMDOM_FILE}" \
  "${SURF}" \
  "${FORCING_PATH}/${FORCING_FILE}" \
  "${TBUILDMAX_STREAM}"; do
  if [[ ! -f "${required_path}" ]]; then
    echo "Missing required input: ${required_path}" >&2
    exit 1
  fi
done

if [[ ! -f "${RAW_UCFORMER_FORCING}" ]]; then
  echo "Missing raw UCformer forcing: ${RAW_UCFORMER_FORCING}" >&2
  exit 1
fi

if [[ ! -d "${SOURCE_MODS}" ]]; then
  echo "Missing SourceMods directory: ${SOURCE_MODS}" >&2
  exit 1
fi

if [[ ! -f "${GFORTRAN_COMPAT}" ]]; then
  echo "Missing gfortran compatibility wrapper: ${GFORTRAN_COMPAT}" >&2
  exit 1
fi

mkdir -p "${CASE_ROOT}"
mkdir -p "${ARCHIVE_ROOT}"

if [[ "${DRY_RUN:-0}" == "1" ]]; then
  echo "DRY_RUN preflight passed"
  echo "CASE_SCRIPT=${CASE_SCRIPT}"
  echo "CASE_NAME=${CASE_NAME}"
  echo "ATMDOM=${ATMDOM_PATH}/${ATMDOM_FILE}"
  echo "SURF=${SURF}"
  echo "FORCING=${FORCING_PATH}/${FORCING_FILE}"
  echo "ARCHIVE_ROOT=${ARCHIVE_ROOT}"
  exit 0
fi

cd "${CASE_SCRIPT}"

# Force CIME to use the container's system Python rather than a bound host conda Python.
export PATH=/usr/bin:/bin:${PATH}
chmod +x "${GFORTRAN_COMPAT}"

if ! command -v hostname >/dev/null 2>&1; then
  HOSTNAME_SHIM_DIR="/tmp/copilot-bin-${USER:-clmuapp}"
  mkdir -p "${HOSTNAME_SHIM_DIR}"
  cat > "${HOSTNAME_SHIM_DIR}/hostname" <<'EOF'
#!/usr/bin/env sh
printf '%s\n' "${HOSTNAME:-clmu-app}"
EOF
  chmod +x "${HOSTNAME_SHIM_DIR}/hostname"
  export PATH="${HOSTNAME_SHIM_DIR}:${PATH}"
fi

if [[ -d "${CASE_NAME}" ]]; then
  rm -rf "${CASE_NAME}"
fi

if [[ -n "${HOME:-}" && -d "${HOME}/cesm/scratch/${CASE_BASENAME}" ]]; then
  rm -rf "${HOME}/cesm/scratch/${CASE_BASENAME}"
fi

./create_newcase --case "${CASE_NAME}" --compset "${COMPSET}" --res "${RES}" --machine "${MACH}" --compiler gnu --mpilib mpi-serial --run-unsupported

cd "${CASE_NAME}"

./xmlchange NTASKS=1
./xmlchange MPILIB=mpi-serial
./xmlchange DATM_MODE=CLM1PT
./xmlchange RUN_STARTDATE=${START}-${STARTMONTH}-${STARTDAY}
./xmlchange START_TOD=${START_TOD}
./xmlchange STOP_OPTION='nminutes'
./xmlchange STOP_N=${TOTALTIME}
./xmlchange ATM_NCPL=${ATM_NCPL}
./xmlchange CLM_FORCE_COLDSTART=on
./xmlchange CALENDAR=NO_LEAP
./xmlchange CLM_USRDAT_NAME=${GRIDNAME}
./xmlchange PTS_LON=${LON}
./xmlchange PTS_LAT=${LAT}
./xmlchange DATM_CLMNCEP_YR_START=${START}
./xmlchange DATM_CLMNCEP_YR_END=${END}
./xmlchange DATM_CLMNCEP_YR_ALIGN=${START}
./xmlchange DIN_LOC_ROOT=${INPUTDATA}
./xmlchange DIN_LOC_ROOT_CLMFORC=${FORCING}
./xmlchange DOUT_S_ROOT=${ARCHIVE_ROOT}
./xmlchange CLM_BLDNML_OPTS='-mask USGS'
./xmlchange SAVE_TIMING=TRUE

for source_mod_file in "${SOURCE_MOD_FILES[@]}"; do
  if [[ ! -f "${SOURCE_MODS}/${source_mod_file}" ]]; then
    echo "Missing SourceMods file: ${SOURCE_MODS}/${source_mod_file}" >&2
    exit 1
  fi
  cp "${SOURCE_MODS}/${source_mod_file}" "${CASE_NAME}/SourceMods/src.clm/"
done

echo "domainfile='${ATMDOM_PATH}/${ATMDOM_FILE}'" >> user_nl_datm
echo "fsurdat='${SURF}'" >> user_nl_clm
echo "stream_fldfilename_urbantv = '${TBUILDMAX_STREAM}'" >> user_nl_clm
echo "hist_empty_htapes = .true." >> user_nl_clm
echo "hist_dov2xy = .true." >> user_nl_clm
echo "hist_type1d_pertape = ' '" >> user_nl_clm
echo "hist_nhtfrq = 1" >> user_nl_clm
echo "hist_mfilt = ${TIMESTEP}" >> user_nl_clm
echo "hist_avgflag_pertape = 'A'" >> user_nl_clm
echo "hist_fincl1 = 'FSR', 'TAUX', 'FIRE_U', 'FSH_U', 'EFLX_LH_TOT_U', 'URBAN_AC', 'URBAN_HEAT', 'WASTEHEAT', 'VENTILATION', 'FGR_U', 'TBUILD'" >> user_nl_clm

echo "rtmhist_nhtfrq = -876000" >> user_nl_mosart
echo "CLM_USRDAT.${GRIDNAME}:datafiles = ${FORCING_PATH}/${FORCING_FILE}" >> user_nl_datm_streams
echo "CLM_USRDAT.${GRIDNAME}:datavars = Zbot Sa_z , Prectmms Faxa_precn , Wind Sa_wind , LWdown Faxa_lwdn , PSurf Sa_pbot , Qair Sa_shum , Tair Sa_tbot , SWdown Faxa_swdn" >> user_nl_datm_streams
echo "CLM_USRDAT.${GRIDNAME}:offset = ${OFFSET}" >> user_nl_datm_streams

./case.setup
./preview_namelists

MACROS_FILE=${CASE_NAME}/Macros.make
if [[ -f "${MACROS_FILE}" ]]; then
  sed -i "s|MPIFC :=  mpif90|MPIFC :=  ${GFORTRAN_COMPAT}|g" "${MACROS_FILE}"
  sed -i "s|SFC :=  gfortran|SFC :=  ${GFORTRAN_COMPAT}|g" "${MACROS_FILE}"
  sed -i "s|-fallow-argument-mismatch|-Wno-argument-mismatch|g" "${MACROS_FILE}"
  if ! grep -q -- '-llapack -lblas' "${MACROS_FILE}"; then
    printf '%s\n' 'SLIBS := $(SLIBS) -L${BLASLAPACK_PATH} -llapack -lblas -Wl,-rpath -Wl,${BLASLAPACK_PATH}' >> "${MACROS_FILE}"
  fi
fi

./case.build
./case.submit