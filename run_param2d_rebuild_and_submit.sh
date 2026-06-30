#!/bin/bash --login
# End-to-end: rebuild LCZ-PARAM2D surfaces + prepare + submit 2015-2054 cold-start reruns.
#
# Usage:
#   bash run_param2d_rebuild_and_submit.sh
#   SUBMIT=0 bash run_param2d_rebuild_and_submit.sh   # surfaces + prepare only

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SUBMIT="${SUBMIT:-1}"

echo "=== Step 1: Build LCZ-PARAM2D surface files (6 cities) ==="
python3 "${SCRIPT_DIR}/1_input/surface_input/batch_build_surfaces_param2d.py"

echo ""
echo "=== Step 2: Prepare cases and submit cold-start reruns ==="
SUBMIT="${SUBMIT}" GRIDNAME=all bash "${SCRIPT_DIR}/prepare_param2d_coldstart_resubmit.sh"

echo ""
echo "Pipeline complete."
