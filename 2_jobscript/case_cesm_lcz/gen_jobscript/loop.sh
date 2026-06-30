#!/bin/bash
# Define the number of scripts you want to generate
# cd /mnt/iusers01/fatpou01/sees01/a16404ys/CESM/jobscript/project2/lcz_sp_cesmlcz/gen_jobscript
# bash loop.sh
num_scripts=21
GRIDNAME=(AU-Pre AU-Sur CA-Sun FI-Kum FI-Tor FR-Cap GR-HEC JP-Yoy KR-Jun KR-Och MX-Esc NL-Ams PL-Lip PL-Nar SG-Tel UK-Kin UK-Swi US-Bal US-Mi1 US-Mi2 US-Wes)
START=(   1993   1994   2002   2000   2000   1994   2009   2006   2007   2005   2001   2009   1998   1998   1996   2002   2001   1992   1996   1996   2001)
END=(     2004   2004   2016   2013   2013   2005   2020   2020   2019   2017   2012   2020   2012   2012   2007   2014   2013   2007   2009   2009   2013)
TIMESPACE=(30    30     30     30     30     30     30     60     30     30     30     30     60     60     30     30     30     60     30     30     30)
SPINUP=(  186007 177850 175296 192861 192861 177697 183980 89823  176480 182862 182578 175296 87648  87648  181089 179808 181574  87677 182628 182628 192085)
ANALYSIS=( 22772 7094   87696  52608  52608  18000  17569  35064  39582  37411  22555  31269  43848  43848  16080  30577  34305  43824 52455  52455  18313)
LAT=(-37.73 -37.8265 49.2261 60.2028 60.1678 43.6035 35.3361 35.6645 37.5907 36.7197 19.4042 52.3665 51.7625 51.7733 1.3143 51.5118 51.5846 39.4128 44.9984 44.9984 33.4839)
LON=(145.01 145.099 236.9216 24.9611 24.9387 1.4454 25.1328 139.6845 127.0794 127.4344 260.8239 4.8929 19.4453 19.4811 103.9112 359.8833 358.2019 283.4785 266.81164 266.81164 247.8574)
# UK site in Keith Datm is 1h interval, in urban-plumber metforcing is 30min interval
for ((i=0; i<num_scripts; i++)); do
    # Create the script file with the appropriate name
    script="../${GRIDNAME[i]}_cesmlcz.sh"
    cp sample.sh "$script"
    # Replace placeholders in the script with specific values
    sed -i "s/GRIDNAME=AU-Pre/GRIDNAME=${GRIDNAME[i]}/g" "$script"
    sed -i "s/START=1993/START=${START[i]}/g" "$script"
    sed -i "s/END=2004/END=${END[i]}/g" "$script"
    sed -i "s/LAT=-37.73/LAT=${LAT[i]}/g" "$script"
    sed -i "s/LON=145.01/LON=${LON[i]}/g" "$script"
    sed -i "s/TIMESPACE=30/TIMESPACE=${TIMESPACE[i]}/g" "$script"
    sed -i "s/AU-Pre_cesmlcz.sh/${GRIDNAME[i]}_cesmlcz.sh/g" "$script"
    sed -i "s/SPINUP=186007/SPINUP=${SPINUP[i]}/g" "$script"
    sed -i "s/ANALYSIS=22772/ANALYSIS=${ANALYSIS[i]}/g" "$script"
    chmod +x "$script" # Make the script executable
done