#!/usr/bin/env bash

set -euo pipefail

args=()
have_netcdf_mod_include=0
for arg in "$@"; do
  if [[ "$arg" == "-I/usr/lib64/gfortran/modules" ]]; then
    have_netcdf_mod_include=1
  fi
  if [[ "$arg" == "-fallow-argument-mismatch" ]]; then
    args+=("-Wno-argument-mismatch")
  else
    args+=("$arg")
  fi
done

if [[ $have_netcdf_mod_include -eq 0 ]]; then
  args+=("-I/usr/lib64/gfortran/modules")
fi

exec /usr/bin/gfortran "${args[@]}"