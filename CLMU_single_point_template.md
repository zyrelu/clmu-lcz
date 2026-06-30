# CLMU Single-Point Practical Template

This template is for the current repository workflow centered on [run_lcz_2055to2074_hybrid.sh](/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/run_lcz_2055to2074_hybrid.sh) and [run_lcz_future2070.sh](/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/run_lcz_future2070.sh).

Use it when you want to set up one city, one forcing period, and one restart date without re-reading the full script each time.

## Minimal workflow

Single-point CLMU in this repository means:

1. Pick one city point.
2. Provide one single-point domain file.
3. Provide one LCZ surface file.
4. Provide one DATM forcing file.
5. If this is a continuation run, provide one restart state.
6. Let CTSM create the case, build, and submit.

The active workflow is hybrid restart driven by DATM 1PT forcing, not a fully coupled atmosphere run.

## The only 10 parameters you usually need to touch

Copy this block first, then map each item into your run script.

```bash
# 1) Which city
export GRIDNAME=London

# 2) City coordinate
export LAT=51.51

# 3) City coordinate
export LON=-0.13

# 4) Simulation start year
export START=2055

# 5) Simulation end year
export END=2074

# 6) Single-point domain file
export ATMDOM_FILE=domain.lnd.domain.lnd.1x1_London_noocean.nc_domain.ocn_noocean.nc.210525.nc

# 7) LCZ surface file
export SURF=/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/1_input/surface_input/case_cesm_lcz/surfdata_1x1_London_detailed_simyr2000_c240702cesm.nc

# 8) DATM forcing file
export FORCING_FILE=CTSM_DATM_London_2055-2074.nc

# 9) Reference restart case name
export RUN_REFCASE=London_lcz

# 10) Reference restart date
export RUN_REFDATE=2055-01-01
```

## Where those 10 parameters are used

Use the current script as the base and only update the matching places.

| Parameter | Where it is used | What it controls |
| --- | --- | --- |
| `GRIDNAME` | `CLM_USRDAT_NAME`, city lookup tables, file naming | Which city this run belongs to |
| `LAT` | `PTS_LAT` | The actual single-point latitude |
| `LON` | `PTS_LON` | The actual single-point longitude |
| `START` | `RUN_STARTDATE`, DATM year start, runtime length | Simulation starting year |
| `END` | DATM year end, runtime length | Simulation ending year |
| `ATMDOM_FILE` | `ATMDOM_PATH/ATMDOM_FILE` | Single-point domain description |
| `SURF` | `fsurdat` | LCZ landunit and land surface properties |
| `FORCING_FILE` | `user_nl_datm_streams` | DATM atmospheric forcing input |
| `RUN_REFCASE` | `RUN_REFCASE`, restart copy, `rpointer.lnd` | Which old case provides restart state |
| `RUN_REFDATE` | `RUN_REFDATE`, restart filename | Which old model date you continue from |

## The shortest safe editing pattern

If you are adapting [run_lcz_2055to2074_hybrid.sh](/mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/run_lcz_2055to2074_hybrid.sh), change these sections in order:

1. City block at the top: `GRIDNAME`, city lat, lon, and reference case mapping.
2. Time block: `START`, `END`, `FORCING_DATE`.
3. Input block: `ATMDOM_FILE`, `SURF`, `FORCING_FILE`.
4. Restart block: `REF_RUNDIR`, `RUN_REFCASE`, `RUN_REFDATE`.
5. Output block only if needed: `hist_nhtfrq`, `hist_mfilt`, `hist_fincl1`.

If the city is still one of the existing six cities, you often only need to change:

```bash
export GRIDNAME=London
export START=2055
export END=2074
export FORCING_DATE=${START}-${END}
export FORCING_FILE=CTSM_DATM_${GRIDNAME}_${FORCING_DATE}.nc
./xmlchange RUN_REFCASE=London_lcz
./xmlchange RUN_REFDATE=2055-01-01
```

## What each parameter breaks if it is wrong

This is the part worth keeping open while editing.

| Parameter | Typical symptom if wrong | Typical error or failure mode |
| --- | --- | --- |
| `GRIDNAME` | Script exits before create_newcase or DATM stream names do not match | `Unknown city: ...` or later missing city-specific files |
| `LAT` | Model runs at the wrong point or point metadata becomes inconsistent | Usually no immediate crash, but results are for the wrong location |
| `LON` | Same as latitude problem | Usually no immediate crash, but results are spatially wrong |
| `START` | Run length and forcing alignment become inconsistent | DATM time mismatch, wrong `RUN_STARTDATE`, or forcing period not covering run |
| `END` | Run stops earlier or later than forcing availability | DATM reaches end of file or runtime length does not match expectation |
| `ATMDOM_FILE` | Case setup or runtime cannot find the domain | `Missing: ...domain...nc` or namelist/domain read failure |
| `SURF` | Surface validation fails or CLM cannot read land properties | `Missing: ...surfdata...nc`, validation script failure, or CLM surface input error |
| `FORCING_FILE` | DATM cannot open forcing or forcing period is wrong | `Missing: ...CTSM_DATM...nc`, DATM stream open failure, or time coverage mismatch |
| `RUN_REFCASE` | Restart copy or hybrid metadata points to a non-existent case | `Missing restart: ...clm2.r...nc` or hybrid startup failure |
| `RUN_REFDATE` | Restart file name and namelist date do not match | Missing restart file or model restart date inconsistency |

## The 4 checks to run before submit

Before you submit, verify these four items only.

1. Domain exists.
2. Surface exists and passes validation.
3. Forcing exists and covers the requested years.
4. Restart file exists and matches `RUN_REFDATE`.

For this repository, those are effectively the only checks that prevent most wasted jobs.

## Minimal command pattern

For an existing city using the hybrid workflow:

```bash
export GRIDNAME=London
export CESM_CASE_SCRIPT=/p/project/clm5.0/cime/scripts
bash /mnt/eps01-rds/Zhonghua_Group/MMT/yuzhang/code/clmu_lcz/run_lcz_2055to2074_hybrid.sh
```

If you run through Slurm, use the matching submit wrapper in the same folder.

## Output settings in the current repository

The current scripts write landunit output through:

```bash
hist_type1d_pertape = 'LAND'
hist_nhtfrq = 1
hist_mfilt = 240
```

In the existing six-city runs, this produced half-hourly output records packed into 5-day `h0` files.

## Practical rule of thumb

When a run fails, debug in this order:

1. Missing file path.
2. Restart date mismatch.
3. Forcing period mismatch.
4. Case script or build environment issue.

If those four are correct, the rest of the script is usually stable in this repository.