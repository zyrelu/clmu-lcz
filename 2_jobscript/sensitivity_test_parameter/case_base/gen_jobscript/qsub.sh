#!/bin/bash
# submit all scripts
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_base/
# to delet historical output logs: find . -type f -name '*sh.*' -delete
qsub AU-Pre_cesm.sh
qsub US-Mi1_cesm.sh
qsub US-Wes_cesm.sh 
