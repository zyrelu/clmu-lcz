#!/bin/bash
# ============================================================================
# Batch submit CLMU-LCZ simulations for all 6 UCformer cities.
#
# Usage:
#   bash batch_all_cities.sh              # submit all cities, 2015-2054
#   PERIOD=2070to2074 bash batch_all_cities.sh   # submit all, 2070-2074
#   DRY_RUN=1 bash batch_all_cities.sh    # dry-run check only
# ============================================================================

set -euo pipefail

PERIOD="${PERIOD:-2015to2054}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

CITIES=(LA London Newyork Shanghai Singapore SaoP Rome Zurich)

for city in "${CITIES[@]}"; do
    echo "=============================="
    echo "Submitting: ${city} (${PERIOD})"
    echo "=============================="
    GRIDNAME="${city}" PERIOD="${PERIOD}" qsub "${SCRIPT_DIR}/submit_ucformer_city_singularity.sh"
done

echo ""
echo "All ${#CITIES[@]} cities submitted. Use 'qstat' to monitor."
