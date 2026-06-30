#!/bin/bash --login
set -euo pipefail

export FORCING_HOURS=1
export HIST_NHTFRQ=-1
export HIST_MFILT=744

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec "${SCRIPT_DIR}/run_lcz_2055to2074_hybrid.sh"