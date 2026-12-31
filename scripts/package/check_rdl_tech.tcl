# Run in a fresh OpenROAD process. Read either the generated tech LEF
# or a newly built ODB to confirm that the RDL technology is embedded.
set exit_on_error 1
if {[info exists ::env(RDL_CHECK_ODB)] && $::env(RDL_CHECK_ODB) ne ""} {
    read_db $::env(RDL_CHECK_ODB)
} elseif {[info exists ::env(RDL_TECH_LEF)] && $::env(RDL_TECH_LEF) ne ""} {
    read_lef -tech $::env(RDL_TECH_LEF)
} else {
    error "Set RDL_TECH_LEF or RDL_CHECK_ODB before invoking OpenROAD"
}

proc rdl_require {object name} {
    if {$object eq "" || $object eq "NULL"} { error "Missing $name" }
    return $object
}

set tech [ord::get_db_tech]
set met5 [rdl_require [$tech findLayer met5] met5]
set cut [rdl_require [$tech findLayer RDL_CUT] RDL_CUT]
set rdl [rdl_require [$tech findLayer RDL1] RDL1]
set via [rdl_require [$tech findVia VIA_RDL] VIA_RDL]

if {[$cut getType] ne "CUT" || [$rdl getType] ne "ROUTING"} {
    error "New layer types are incorrect"
}
set above_met5 [rdl_require [$met5 getUpperLayer] "layer above met5"]
set above_cut [rdl_require [$cut getUpperLayer] "layer above RDL_CUT"]
if {[$above_met5 getName] ne "RDL_CUT" || [$above_cut getName] ne "RDL1"} {
    error "Unexpected layer adjacency"
}
if {[$rdl getRoutingLevel] != [$met5 getRoutingLevel]+1} {
    error "RDL1 routing level is not immediately above met5"
}
set via_layers {}
foreach box [$via getBoxes] {
    lappend via_layers [[$box getTechLayer] getName]
}
if {[lsort -unique $via_layers] ne [lsort {met5 RDL_CUT RDL1}]} {
    error "Unexpected VIA_RDL layer geometry: $via_layers"
}
set bottom [rdl_require [$via getBottomLayer] "via bottom layer"]
set top [rdl_require [$via getTopLayer] "via top layer"]
if {[$bottom getName] ne "met5" || [$top getName] ne "RDL1"} {
    error "VIA_RDL does not connect met5 to RDL1"
}
set dbu [$tech getDbUnitsPerMicron]
puts "MET5_ROUTING_LEVEL: [$met5 getRoutingLevel]"
puts "RDL1_ROUTING_LEVEL: [$rdl getRoutingLevel]"
puts "RDL1_WIDTH_UM: [expr {double([$rdl getWidth])/$dbu}]"
puts "RDL1_DIRECTION: [$rdl getDirection]"
puts "RDL_VIA_STACK: met5 -> RDL_CUT -> RDL1"
puts "RDL_TECH_CHECK: PASS"
