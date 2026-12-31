set design $::env(CHIPLET)

#set variant base
set variant rdl

#if {[info exists ::env(FLOW_VARIANT)]} {
#    set variant $::env(FLOW_VARIANT)
#}

set results_dir /output/results/sky130hd/$design/$variant
set reports_dir /output/reports/sky130hd/$design/$variant

file mkdir $reports_dir

# Read initial floorplan
#read_db $results_dir/2_1_floorplan.odb
#read_db $results_dir/2_3_floorplan_tapcell.odb
read_db $results_dir/2_4_floorplan_pdn.odb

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

set tap_count 0
set endcap_count 0

foreach inst [$block getInsts] {

    set master [[$inst getMaster] getName]

    if {$master eq "sky130_fd_sc_hd__tapvpwrvgnd_1"} {
        incr tap_count
    }

    if {$master eq "sky130_fd_sc_hd__decap_3"} {
        incr endcap_count
    }
}

puts $fp "Tapcell count: $tap_count"
puts $fp "Boundary cell count: $endcap_count"

close $fp

# Export DEF for additional inspection
#write_def $results_dir/initial_floorplan.def
#write_def $results_dir/floorplan_with_physical_cells.def
write_def $results_dir/floorplan_with_pdn.def

exit
