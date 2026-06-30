# submit all scripts
# to delet historical output logs: find . -type f -name '*sh.*' -delete
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_spin
# # check that the surface should be 'c240929cesm' rather than 'c240702cesm' 
# the baseline use all urban parameters from newly-developed table rather than hybrid with URBAN-Plumber parameters
qsub AU-Pre_cesm.sh
qsub US-Mi1_cesm.sh
qsub US-Wes_cesm.sh  # (modify LCZ6 to 100%)
