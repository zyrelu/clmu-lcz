#!/bin/bash  --login
#$ -cwd
#$ -pe smp.pe 2
#!/bin/bash  --login
# Yuan Sun, 2024-5-10, Manchester, UK
# testing run for single point urban plumber with lcz code, one core is enough
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_spin
export GRIDNAME=US-Bal
# qsub qsub_US-Bal_cesm.sh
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

export HOME=/mnt/iusers01/fatpou01/sees01/a16404ys
export CESM_ROOT=$HOME/CESM
export CASE_SCRIPT=$CESM_ROOT/my_cesm_sandbox_ctsm5.1.dev166lcz/cime/scripts
export CASE_NAME=$HOME/scratch/Projects/scratch/0project2/0sp/${GRIDNAME}_sen_spin
export MACH=csf3
export CASE_DOCS="CaseDocs"
export COMPSET=2000_DATM%1PT_CLM50%SP_SICE_SOCN_SROF_SGLC_SWAV
export RES=CLM_USRDAT
export INPUTDATA=$HOME/scratch/Projects/inputdata
export PLUMBER=$HOME/CESM/bakeup/UrbanPlumber
export START=1992
export TIMESPACE=60
export END=2007
export SPINUP=87677
export EXTEND=43233
export ANALYSIS=43824
export LAT=39.4128
export LON=283.4785
export STARTMONTH=01
export STARTDAY=01
export SECOND=60
export STARTTIME=0
export START_TOD=$(printf "%.0f" "$(echo "$STARTTIME * 3600" | bc)")
export OFFSET=$(( -1 * TIMESPACE * SECOND ))
export ATM_NCPL=$((24 * (SECOND / TIMESPACE)))
#export TIMESTEP=$((SPINUP + ANALYSIS -3))
export TIMESTEP=$((SPINUP + EXTEND))
export TOTALTIME=$(($TIMESTEP * $TIMESPACE))
export FORCING_DATE=${START}-${END}
export ATMDOM_PATH=${PLUMBER}/input_files/${GRIDNAME}
export ATMDOM_FILE=domain.lnd.domain.lnd.1x1_${GRIDNAME}_noocean.nc_domain.ocn_noocean.nc.210525.nc
export SURF=${PLUMBER}/input_files/${GRIDNAME}/surfdata_1x1_${GRIDNAME}_detailed_simyr2000_c240929cesm.nc
export FORCING_PATH=${PLUMBER}/datm_files/${GRIDNAME}/CLM1PT_data
export FORCING=${PLUMBER}/datm_files
export FORCING_FILE=CTSM_DATM_${GRIDNAME}_${FORCING_DATE}.nc
export CC=mpicc
export FC=mpifort
export CFLAGS='-g -Wall'
CPPFLAGS="-I$MPI_DIR/include -I$ZLIBDIR/include -I$HDF5DIR/include  -I$PNETCDFDIR/include -I$NETCDFCDIR/include -I$NETCDFFDIR/include"
LDFLAGS="-L$MPI_DIR/lib -L$ZLIBDIR/lib -L$HDF5DIR/lib -L$PNETCDFDIR/lib -L$NETCDFCDIR/lib -L$NETCDFFDIR/lib"


if [ -d "${CASE_NAME}" ]; then
   rm -rf "${CASE_NAME}"
   echo "'${CASE_NAME}' exits but is deleted"
   echo "create a new case in '${CASE_NAME}'"
   cd ${CASE_SCRIPT}
   ./create_newcase --case ${CASE_NAME} --compset ${COMPSET} --res ${RES} --machine ${MACH} --run-unsupported
else
   echo "create a new case in '${CASE_NAME}'"
   cd ${CASE_SCRIPT}
   ./create_newcase --case ${CASE_NAME} --compset ${COMPSET} --res ${RES} --machine ${MACH} --run-unsupported
fi

cd ${CASE_NAME}
./case.submit