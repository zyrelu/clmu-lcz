#!/bin/bash  --login
#$ -cwd
#$ -pe smp.pe 2
#!/bin/bash  --login
# Yuan Sun, 2024-5-11, Manchester, UK
# testing run for single point urban plumber
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_morp
# qsub a_submit_us_bal.sh
# if just change surface files, no need to re-build case. Just ./case.submit
###############check list###############
# need to re-copy restart files if spin-up changed
############### after one round finished, need to copy the output to another directory for storage #############
# case name
# input data
# step1: remove the existing file in the sensitivity_dumy directory
# step2: copy the target file from sensitivity_input directory to the sensitivity_dumy directory
# cd to the case directory
# run ./case.submit
# wait for simulation complete
# remove output file from archive directory to another directory
# rename output file with index (0-63)
# repeat above actions for 64 times
# qstat
export TYPE='morp'
module load compilers/gcc/8.2.0
module load mpi/gcc/openmpi/4.1.2-gcc-8.2.0
module load tools/gcc/cmake/3.16.4
module load libs/blas/3.6.0/gcc-4.8.5
module load libs/lapack/3.5.0/gcc-4.8.5
module load use.own
module load zlib/1.2.12
module load hdf5/1.12.3
module load pnetcdf/1.12.3
module load netcdf/4.9.2
module load netcdf-fortran/4.6.1
module load pio/2.6.2
module load esmf/8.6.0

export CC=mpicc
export FC=mpifort
export CFLAGS='-g -Wall'
CPPFLAGS="-I$MPI_DIR/include -I$ZLIBDIR/include -I$HDF5DIR/include  -I$PNETCDFDIR/include -I$NETCDFCDIR/include -I$NETCDFFDIR/include"
LDFLAGS="-L$MPI_DIR/lib -L$ZLIBDIR/lib -L$HDF5DIR/lib -L$PNETCDFDIR/lib -L$NETCDFCDIR/lib -L$NETCDFFDIR/lib"

# if using loop, three simulations would be run at a time?
#GRIDNAMES=("AU-Pre" "US-Mi1" "US-Wes" "US-Bal")
#OUTPUTTIMES=("2004-05-18" "2009-04-04" "2012-03-08" "")
#OUTPUTTIMES=("2004-05-18" "2006-10-14" "2012-12-24")


# the US-Wes simulation is run again (check surface)
GRIDNAMES=("US-Bal") 
OUTPUTTIMES=("2006-12-05")
OUTPUTHOURS=("07200")

for (( j=0; j<${#GRIDNAMES[@]}; j++ ))
do
    export GRIDNAME="${GRIDNAMES[$j]}"
    export OUTPUTTIME="${OUTPUTTIMES[$j]}"
    export CASE_NAME=$HOME/scratch/Projects/scratch/0project2/0sp/${GRIDNAME}_sen_${TYPE}
    export DUMY_DIR=$HOME/scratch/UrbanPlumber/sensitivity_dumy_${TYPE}
    export INPUT_DIR=$HOME/CESM/bakeup/UrbanPlumber/sensitivity_input/${GRIDNAME}
    export ARCHIVE_DIR=$HOME/scratch/Projects/archive/0project2/0sp/${GRIDNAME}_sen_${TYPE}/lnd/hist
    export STORE_DIR=$HOME/scratch/Projects/archive/0project2/0sensitivity/${GRIDNAME}_sen_${TYPE}
    export INPUT_FILE="surfdata_1x1_${GRIDNAME}_detailed_simyr2000_c240510_${TYPE}.nc"
    export OUTPUT_FILE="${GRIDNAME}_sen_${TYPE}.clm2.h0.${OUTPUTTIME}-${OUTPUTHOURS}.nc"
    echo "********************* Now it is time for ${GRIDNAME}. *********************"
    for ((i=0; i<64; i++)) # morphological test run 64 times
    do
        echo "********************* The ${i} run in ${GRIDNAME} starts. *********************"
        rm -rf "$DUMY_DIR/${INPUT_FILE}" # make sure no history files
        rm -rf "${STORE_DIR}/${GRIDNAME}_sen_${TYPE}.clm2.h0.${OUTPUTTIME}-${OUTPUTHOURS}_${i}.nc" # make sure no history files
        cp "${INPUT_DIR}/surfdata_1x1_${GRIDNAME}_detailed_simyr2000_c240510_${TYPE}_${i}.nc" "${DUMY_DIR}/${INPUT_FILE}"
        cd $CASE_NAME
        ./case.submit
        sleep 30s
        while [ ! -f "${ARCHIVE_DIR}/${OUTPUT_FILE}" ]
        do
            sleep 30s
            echo "The ${i} run does not finish yet."
        done     
        # use cp rather than mv to keep the original file 
        #mv "${ARCHIVE_DIR}/${OUTPUT_FILE}" "${STORE_DIR}/${GRIDNAME}_sen_${TYPE}.clm2.h0.${OUTPUTTIME}-01800_${i}.nc" 
        cp "${ARCHIVE_DIR}/${OUTPUT_FILE}" "${STORE_DIR}/${GRIDNAME}_sen_${TYPE}.clm2.h0.${OUTPUTTIME}-${OUTPUTHOURS}_${i}.nc"  
        echo "********************* The ${i} run in ${GRIDNAME} finished. *********************"
    done
    echo "********************* 64 simulations in ${GRIDNAME} finished. *********************"    
done    