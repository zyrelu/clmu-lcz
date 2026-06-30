#!/bin/bash  --login
#$ -cwd
#$ -pe smp.pe 2
#!/bin/bash  --login
# Yuan Sun, 2024-5-10, Manchester, UK
# testing run for single point urban plumber with lcz code, one core is enough
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_radi
export GRIDNAME=US-Mi1
# qsub AU-Pre_radi.sh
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
export TYPE=radi
export HOME=/mnt/iusers01/fatpou01/sees01/a16404ys
export CESM_ROOT=$HOME/CESM
export CASE_SCRIPT=$CESM_ROOT/my_cesm_sandbox_ctsm5.1.dev166lcz/cime/scripts
export CASE_NAME=$HOME/scratch/Projects/scratch/0project2/0sp/${GRIDNAME}_sen_${TYPE}
export REFCASENAME=${GRIDNAME}_sen_spin
export RESTARTYEAR=2006
export RESTARTMON=10
export RESTARTDAY=14
export RESTRATSEC=00000
export REFDIR=$HOME/scratch/Projects/archive/0project2/0sp/${REFCASENAME}/rest/${RESTARTYEAR}-${RESTARTMON}-${RESTARTDAY}-${RESTRATSEC}
export MACH=csf3
export CASE_DOCS="CaseDocs"
export COMPSET=2000_DATM%1PT_CLM50%SP_SICE_SOCN_SROF_SGLC_SWAV
export RES=CLM_USRDAT
export INPUTDATA=$HOME/scratch/Projects/inputdata
export PLUMBER=$HOME/scratch/UrbanPlumber
export START=1996
export TIMESPACE=30
export END=2009
export SPINUP=182628
export ANALYSIS=336
export LAT=44.9984
export LON=266.81164
export STARTMONTH=01
export STARTDAY=01
export SECOND=60
export STARTTIME=0
export START_TOD=$(printf "%.0f" "$(echo "$STARTTIME * 3600" | bc)")
export OFFSET=$(( -1 * TIMESPACE * SECOND ))
export ATM_NCPL=$((24 * (SECOND / TIMESPACE)))
#export TIMESTEP=$((SPINUP + ANALYSIS -3))
#export TIMESTEP=$SPINUP
export TIMESTEP=$ANALYSIS
export TOTALTIME=$(($TIMESTEP * $TIMESPACE))
export FORCING_DATE=${START}-${END}
export ATMDOM_PATH=${PLUMBER}/input_files/${GRIDNAME}
export ATMDOM_FILE=domain.lnd.domain.lnd.1x1_${GRIDNAME}_noocean.nc_domain.ocn_noocean.nc.210525.nc
# the SURF is dumy, coming from sensitivity_input
export SURF=${PLUMBER}/sensitivity_dumy_${TYPE}/surfdata_1x1_${GRIDNAME}_detailed_simyr2000_c240510_${TYPE}.nc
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
./xmlchange GET_REFCASE=TRUE
./xmlchange RUN_REFCASE=${REFCASENAME}
./xmlchange RUN_TYPE=branch
./xmlchange RUN_REFDIR=${REFDIR}
./xmlchange RUN_REFDATE=${RESTARTYEAR}-${RESTARTMON}-${RESTARTDAY}
./xmlchange RUN_REFTOD=${RESTRATSEC}
./xmlchange NTASKS=1
./xmlchange DATM_MODE=1PT
./xmlchange RUN_STARTDATE=${RESTARTYEAR}-${RESTARTMON}-${RESTARTDAY}
./xmlchange START_TOD=${RESTRATSEC}
./xmlchange STOP_OPTION='nminutes'
./xmlchange STOP_N=${TOTALTIME}
./xmlchange ATM_NCPL=${ATM_NCPL}
#./xmlchange CLM_FORCE_COLDSTART=on
./xmlchange CALENDAR=GREGORIAN
./xmlchange CLM_USRDAT_NAME=${GRIDNAME}
./xmlchange PTS_LON=${LON}
./xmlchange PTS_LAT=${LAT}
./xmlchange DATM_YR_START=${RESTARTYEAR}
./xmlchange DATM_YR_END=${END}
./xmlchange DATM_YR_ALIGN=${RESTARTYEAR}
./xmlchange DIN_LOC_ROOT_CLMFORC=${FORCING}
./xmlchange CLM_BLDNML_OPTS='-mask USGS'
./xmlchange SAVE_TIMING=TRUE
./xmlchange DATM_SKIP_RESTART_READ=TRUE

cp ${PLUMBER}/SourceMods_lcz/src.clm/* ${CASE_NAME}/SourceMods/src.clm/
echo "fsurdat='${SURF}'" >> user_nl_clm
echo "use_lcz = .true.">> user_nl_clm
echo "stream_fldfilename_urbantv = '${INPUTDATA}/project2/CTSM52_tbuildmax_OlesonFeddema_2020_0.9x1.25_simyr1849-2106_c240509.nc'" >> user_nl_clm
echo "hist_empty_htapes = .true." >> user_nl_clm
echo "hist_dov2xy = .true." >> user_nl_clm
echo "hist_type1d_pertape = ' '" >> user_nl_clm
echo "hist_nhtfrq= 1" >> user_nl_clm
echo "hist_mfilt= $TIMESTEP" >> user_nl_clm
echo "hist_avgflag_pertape = 'A'" >> user_nl_clm
echo "hist_fincl1 = 'FSR', 'TAUX' ,'FIRE_U', 'FSH_U', 'EFLX_LH_TOT_U', 'URBAN_AC', 'URBAN_HEAT', 'WASTEHEAT', 'VENTILATION', 'FGR_U', 'TBUILD'" >> user_nl_clm
echo "rtmhist_nhtfrq = -876000" >> user_nl_mosart
echo "CLM_USRDAT.${GRIDNAME}:datafiles = $FORCING_PATH/$FORCING_FILE" >> user_nl_datm_streams
echo "CLM_USRDAT.${GRIDNAME}:datavars= Zbot Sa_z , Prectmms Faxa_precn , Wind Sa_wind , LWdown Faxa_lwdn , PSurf Sa_pbot , Qair Sa_shum, Tair Sa_tbot, SWdown Faxa_swdn">> user_nl_datm_streams
echo "CLM_USRDAT.${GRIDNAME}:offset =$OFFSET">> user_nl_datm_streams
./case.setup
./preview_namelists
./case.build
#./case.submit