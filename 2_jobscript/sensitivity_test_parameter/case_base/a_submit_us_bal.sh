#!/bin/bash  --login
#$ -cwd
#$ -pe smp.pe 2
#!/bin/bash  --login
# Yuan Sun, 2024-5-11, Manchester, UK
# testing run for single point urban plumber
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_base/
# if just change surface files, no need to re-build case. Just ./case.submit
###############check list###############
# need to re-copy restart files if spin-up changed
# case name
# input data
# baseline should use urban parameters all from the newly developed urban parameter table.
# qsub a_submit_us_bal.sh
# qstat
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
#GRIDNAMES=("AU-Pre" "US-Mi1" "US-Wes")
GRIDNAMES=("US-Bal")
for GRIDNAME in "${GRIDNAMES[@]}"
do
    export GRIDNAME=$GRIDNAME
    export CASE_NAME=$HOME/scratch/Projects/scratch/0project2/0sp/${GRIDNAME}_sen_base
    cd $CASE_NAME
    ./case.submit
done    