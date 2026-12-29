set design $::env(CHIPLET)

set results_dir /output/results/sky130hd/$design/base
set reports_dir /output/reports/sky130hd/$design/base

file mkdir $reports_dir

# Read initial floorplan
#read_db $results_dir/2_1_floorplan.odb
read_db $results_dir/2_3_floorplan_tapcell.odb

set block [ord::get_db_block]

set die  [$block getDieArea]
set core [$block getCoreArea]

proc report_rect {fp name rect} {

    set width [ord::dbu_to_microns \
        [expr {[$rect xMax] - [$rect xMin]}]]

    set height [ord::dbu_to_microns \
        [expr {[$rect yMax] - [$rect yMin]}]]

    puts $fp "$name width  (um): $width"
    puts $fp "$name height (um): $height"
    puts $fp "$name area  (um2): [expr {$width * $height}]"
}

set fp [open $reports_dir/floorplan_summary.rpt w]

puts $fp "Design: $design"

report_rect $fp "Die" $die
report_rect $fp "Core" $core

puts $fp "Row count: [llength [$block getRows]]"
puts $fp "Instance count: [llength [$block getInsts]]"
puts $fp "Block terminals: [llength [$block getBTerms]]"

close $fp

# Export DEF for additional inspection
write_def $results_dir/initial_floorplan.def

exit
