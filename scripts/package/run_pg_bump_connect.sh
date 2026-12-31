#!/usr/bin/env bash
set -euo pipefail
if [[ $# -ne 2 ]]; then
    echo "Usage: bash $0 {compute_die|memory_die} path/to/2_6_floorplan_bump_nets.odb" >&2
    exit 2
fi
export DIE="$1"
export INPUT_ODB="$2"
export OUTPUT_ODB="$(dirname "$INPUT_ODB")/2_7_floorplan_pg_bumps.odb"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
test -f "$INPUT_ODB"
openroad -exit "$root/scripts/package/connect_pg_bumps.tcl"
test -s "$OUTPUT_ODB"
test -s "$(dirname "$INPUT_ODB")/2_7_pg_bump_access.csv"
