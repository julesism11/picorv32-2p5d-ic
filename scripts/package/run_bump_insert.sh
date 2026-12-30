#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "Usage: bash $0 {compute_die|memory_die} path/to/2_4_floorplan_pdn.odb" >&2
    exit 2
fi
export DIE="$1"
export INPUT_ODB="$2"
export OUTPUT_ODB="$(dirname "$INPUT_ODB")/2_5_floorplan_bumps.odb"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

test -f "$INPUT_ODB"
test -f "$root/package/bump_maps/${DIE}.csv"
openroad -exit "$root/scripts/package/insert_bumps.tcl"
test -s "$OUTPUT_ODB"
