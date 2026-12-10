#!/usr/bin/env bash
# Replaces the personal home-directory prefixes in the raw diagnostic outputs with fixed
# placeholders. Nothing else is changed: values, order of lines, names, sizes and addresses
# stay as printed. Usage:  anonymise.sh <directory of raw files> <home directory to replace>
#   <home>/Workspace/datafusion-56.0.0-diag  ->  /build/datafusion-56.0.0-diag
#   <home>/.cargo/registry                   ->  /cargo/registry
#   any other <home>                         ->  /home/user
set -eu
dir=$1; home=${2%/}
esc=$(printf '%s' "$home" | sed 's/[.[\*^$/]/\\&/g')
for f in "$dir"/*; do
  [ -f "$f" ] || continue
  sed -i -e "s/${esc}\/Workspace\/datafusion-56\.0\.0-diag/\/build\/datafusion-56.0.0-diag/g" \
         -e "s/${esc}\/\.cargo\/registry/\/cargo\/registry/g" \
         -e "s/${esc}/\/home\/user/g" "$f"
done
