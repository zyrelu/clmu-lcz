#!/bin/bash --login
#$ -cwd
#$ -pe smp.pe 16
#$ -N sh_uc_lcz

set -euo pipefail

PROJECT_ROOT=/mnt/eps01-rds/Zhonghua_Group/MMT
YUZHANG_ROOT=${PROJECT_ROOT}/yuzhang
IMAGE=/mnt/eps01-rds/Zhonghua_Group/MMT/clmu-app_1.2.sif
JOBSCRIPT=${YUZHANG_ROOT}/code/2_jobscript/case_cesm_lcz/Shanghai_ucformer_cesmlcz.sh
PYC_WORKSPACE=${YUZHANG_ROOT}/pyclmuapp_shanghai/workdir
ARCHIVE_HOST=${PYC_WORKSPACE}/outputfolder
CASEOUTPUTS_HOST=${PYC_WORKSPACE}/logfolder
SCRIPTS_HOST=${PYC_WORKSPACE}/scriptsfolder
SURF_VALIDATOR=${YUZHANG_ROOT}/code/1_input/surface_input/validate_lcz10_surface.py
SURF_FILE=${YUZHANG_ROOT}/code/1_input/surface_input/case_cesm_lcz/surfdata_1x1_Shanghai_detailed_simyr2000_c240702cesm.nc

if [[ ! -f "${IMAGE}" ]]; then
  echo "Missing Singularity image: ${IMAGE}" >&2
  exit 1
fi

if [[ ! -f "${JOBSCRIPT}" ]]; then
  echo "Missing Shanghai jobscript: ${JOBSCRIPT}" >&2
  exit 1
fi

if [[ ! -f "${SURF_VALIDATOR}" ]]; then
  echo "Missing surface validator: ${SURF_VALIDATOR}" >&2
  exit 1
fi

if [[ ! -d "${PYC_WORKSPACE}" ]]; then
  echo "Missing pyclmuapp workspace: ${PYC_WORKSPACE}" >&2
  echo "Run init_shanghai_pyclmuapp_singularity.py first." >&2
  exit 1
fi

python "${SURF_VALIDATOR}" "${SURF_FILE}"

if command -v singularity >/dev/null 2>&1; then
  SINGULARITY_BIN=$(command -v singularity)
elif [[ -x /usr/bin/singularity ]]; then
  SINGULARITY_BIN=/usr/bin/singularity
else
  module load use.own || true
  module load singularity
  SINGULARITY_BIN=$(command -v singularity)
fi

export NSLOTS=${NSLOTS:-16}
export CESMDATAROOT=/p/scratch/CESMDATAROOT
export CSMDATA=/p/scratch/CESMDATAROOT/inputdata
export CASESCRIPT=/p/project/clm5.0/cime/scripts

mkdir -p "${ARCHIVE_HOST}"
mkdir -p "${CASEOUTPUTS_HOST}"
mkdir -p "${SCRIPTS_HOST}"

"${SINGULARITY_BIN}" run \
  --hostname clmu-app \
  -B "${PROJECT_ROOT}:${PROJECT_ROOT}" \
  -B "/mnt/eps01-rds:/mnt/eps01-rds" \
  -B "${ARCHIVE_HOST}:/p/scratch/CESMDATAROOT/Archive" \
  -B "${CASEOUTPUTS_HOST}:/p/scratch/CESMDATAROOT/CaseOutputs" \
  -B "${SCRIPTS_HOST}:/p/scripts" \
  "${IMAGE}" \
  bash "${JOBSCRIPT}"