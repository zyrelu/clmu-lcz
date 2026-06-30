#!/bin/bash --login
# Build LCZ85+U-Surf surfdata and submit CLMU cold-start reruns (2015-2054).
#
# Usage:
#   bash run_lcz85_usurf_rebuild_and_submit.sh
#   SUBMIT=0 bash run_lcz85_usurf_rebuild_and_submit.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SUBMIT="${SUBMIT:-1}"

echo "=== Step 1: Build LCZ85 + U-Surf surfdata (6 cities) ==="
python3 "${SCRIPT_DIR}/1_input/surface_input/batch_build_surfaces_lcz85_usurf.py"

echo ""
echo "=== Step 2: Prepare cases and submit ==="
SUBMIT="${SUBMIT}" GRIDNAME=all bash "${SCRIPT_DIR}/prepare_lcz85_usurf_coldstart_resubmit.sh"

echo "Done."
