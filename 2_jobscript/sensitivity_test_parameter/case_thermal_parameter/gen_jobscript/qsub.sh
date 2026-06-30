# submit all scripts
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_ther/
# to delet historical output logs: find . -type f -name '*sh.*' -delete
bash AU-Pre_ther.sh
bash US-Mi1_ther.sh
bash US-Wes_ther.sh 
bash US-Bal_ther.sh
