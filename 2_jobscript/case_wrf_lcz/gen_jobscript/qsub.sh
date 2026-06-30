#!/bin/bash
# submit all scripts
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_wrflcz_all_lcz_new/
# to delet historical output logs: find . -type f -name '*sh.*' -delete
qsub AU-Pre_wrf.sh
qsub AU-Sur_wrf.sh
qsub CA-Sun_wrf.sh
qsub FI-Kum_wrf.sh
qsub FI-Tor_wrf.sh
qsub FR-Cap_wrf.sh
qsub GR-HEC_wrf.sh
qsub JP-Yoy_wrf.sh
qsub KR-Jun_wrf.sh
qsub KR-Och_wrf.sh
qsub MX-Esc_wrf.sh
qsub NL-Ams_wrf.sh
qsub PL-Lip_wrf.sh
qsub PL-Nar_wrf.sh
qsub SG-Tel_wrf.sh
qsub UK-Kin_wrf.sh
qsub UK-Swi_wrf.sh
qsub US-Bal_wrf.sh
qsub US-Mi1_wrf.sh
qsub US-Mi2_wrf.sh
qsub US-Wes_wrf.sh 
