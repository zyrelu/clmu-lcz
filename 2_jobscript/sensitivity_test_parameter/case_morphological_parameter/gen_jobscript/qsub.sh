# submit all scripts
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_morp
# bash qsub.sh
# to delet historical output logs: find . -type f -name '*sh.*' -delete
bash AU-Pre_morp.sh
bash US-Mi1_morp.sh
bash US-Wes_morp.sh 
bash US-Bal_morp.sh
# 