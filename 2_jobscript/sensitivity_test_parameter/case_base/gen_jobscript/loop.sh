#!/bin/bash
# Define the number of scripts you want to generate
# bash /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_base/gen_jobscript/loop.sh
num_scripts=4
GRIDNAME=(AU-Pre  US-Mi1  US-Wes US-Bal)
START=(   1993   1996   2001 1992)
END=(     2004   2009   2013 2007)
TIMESPACE=(30    30     30 60)
SPINUP=(  186007 182628 192085 87677)
LAT=(-37.73 44.9984 33.4839 39.4128)
LON=(145.01 266.81164 247.8574 283.4785)
#ANALYSIS=( 22772 43824 18313)
ANALYSIS=( 336 336 336 168)
RESTARTYEAR=(2004 2006 2012 2006)
RESTARTMON=(05 10 12 12)
RESTARTDAY=(18 14 24 05)
RESTRATSEC=(00000 00000 00000 03600)
cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_sensitivity_base/gen_jobscript/
# UK site in Keith Datm is 1h interval, in urban-plumber metforcing is 30min interval
for ((i=0; i<num_scripts; i++)); do
    # Create the script file with the appropriate name
    script="../${GRIDNAME[i]}_cesm.sh"
    cp sample.sh "$script"
    # Replace placeholders in the script with specific values
    sed -i "s/GRIDNAME=AU-Pre/GRIDNAME=${GRIDNAME[i]}/g" "$script"
    sed -i "s/START=1993/START=${START[i]}/g" "$script"
    sed -i "s/END=2004/END=${END[i]}/g" "$script"
    sed -i "s/LAT=-37.73/LAT=${LAT[i]}/g" "$script"
    sed -i "s/LON=145.01/LON=${LON[i]}/g" "$script"
    sed -i "s/TIMESPACE=30/TIMESPACE=${TIMESPACE[i]}/g" "$script"
    sed -i "s/AU-Pre_cesm.sh/${GRIDNAME[i]}_cesm.sh/g" "$script"
    sed -i "s/SPINUP=186007/SPINUP=${SPINUP[i]}/g" "$script"
    sed -i "s/ANALYSIS=336/ANALYSIS=${ANALYSIS[i]}/g" "$script"
    sed -i "s/RESTARTYEAR=2003/RESTARTYEAR=${RESTARTYEAR[i]}/g" "$script"
    sed -i "s/RESTARTMON=12/RESTARTMON=${RESTARTMON[i]}/g" "$script"
    sed -i "s/RESTARTDAY=10/RESTARTDAY=${RESTARTDAY[i]}/g" "$script"
    sed -i "s/RESTRATSEC=12600/RESTRATSEC=${RESTRATSEC[i]}/g" "$script"
    chmod +x "$script" # Make the script executable
done