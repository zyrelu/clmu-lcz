#!/bin/bash --login
# End-to-end: rebuild Table A3 surfaces + prepare + submit 2015-2054 cold-start reruns.
#
# Usage:
#   bash run_table_a3_rebuild_and_submit.sh
#   SUBMIT=0 bash run_table_a3_rebuild_and_submit.sh   # surfaces + prepare only

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SUBMIT="${SUBMIT:-1}"

echo "=== Step 1: Build Table A3 surface files (6 cities) ==="
python3 "${SCRIPT_DIR}/1_input/surface_input/batch_build_surfaces_table_a3.py"

echo ""
echo "=== Step 2: Prepare cases and submit cold-start reruns ==="
SUBMIT="${SUBMIT}" GRIDNAME=all bash "${SCRIPT_DIR}/prepare_table_a3_coldstart_resubmit.sh"

echo ""
echo "Pipeline complete."
