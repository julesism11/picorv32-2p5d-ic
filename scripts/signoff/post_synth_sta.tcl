# Obtain chiplet name from environment
set design $::env(CHIPLET)

set results_dir /output/results/sky130hd/$design/base
set reports_dir /output/reports/sky130hd/$design/base

file mkdir $reports_dir

# Read technology library
read_liberty \
    platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# Read synthesized design
read_db $results_dir/1_synth.odb

# Read timing constraints
read_sdc /project/constraints/chiplet.sdc

puts "Post-synthesis analysis: $design"

# 1. Constraint checks
check_setup -verbose \
    > $reports_dir/post_synth_constraints.rpt

# 2. Timing summary
report_worst_slack -max \
    > $reports_dir/post_synth_summary.rpt

report_wns \
    >> $reports_dir/post_synth_summary.rpt

report_tns \
    >> $reports_dir/post_synth_summary.rpt

report_worst_slack -min \
    >> $reports_dir/post_synth_summary.rpt

# 3. Setup timing report
report_checks \
    -path_delay max \
    -group_path_count 50 \
    -fields {slew capacitance fanout net} \
    > $reports_dir/post_synth_setup.rpt

# 4. Hold timing report
report_checks \
    -path_delay min \
    -group_path_count 50 \
    -fields {slew capacitance fanout net} \
    > $reports_dir/post_synth_hold.rpt

# 5. Area report
report_design_area \
    > $reports_dir/post_synth_area.rpt

# 6. Power report
report_power \
    > $reports_dir/post_synth_power.rpt

# 7. Cell count
set block [ord::get_db_block]
set fp [open $reports_dir/post_synth_cell_count.rpt w]

puts $fp "Design: $design"
puts $fp "Instance count: [llength [$block getInsts]]"

close $fp

puts "Post-synthesis analysis completed."

exit
