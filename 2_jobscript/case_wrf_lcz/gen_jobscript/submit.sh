#!/bin/bash  --login
#$ -cwd
#$ -pe smp.pe 2
#!/bin/bash  --login
# Yuan Sun, 2024-5-17, Manchester, UK
# testing run for single point urban plumber
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_wrflcz_all_lcz_new/gen_jobscript
# qsub submit.sh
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

export GRIDNAME=UK-Kin
export CASE_NAME=$HOME/scratch/Projects/scratch/0project2/0sp/${GRIDNAME}_wrf_all_new
export CC=mpicc
export FC=mpifort
export CFLAGS='-g -Wall'
CPPFLAGS="-I$MPI_DIR/include -I$ZLIBDIR/include -I$HDF5DIR/include  -I$PNETCDFDIR/include -I$NETCDFCDIR/include -I$NETCDFFDIR/include"
LDFLAGS="-L$MPI_DIR/lib -L$ZLIBDIR/lib -L$HDF5DIR/lib -L$PNETCDFDIR/lib -L$NETCDFCDIR/lib -L$NETCDFFDIR/lib"

cd $CASE_NAME
./case.submit