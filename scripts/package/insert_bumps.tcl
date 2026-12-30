# Geometry-only checkpoint. Do not use for electrical routing or signoff.
set exit_on_error 1
foreach key {DIE INPUT_ODB OUTPUT_ODB} {
    if {![info exists ::env($key)] || $::env($key) eq ""} {
        error "Missing environment variable $key"
    }
}
set die $::env(DIE)
if {$die ni {compute_die memory_die}} { error "Unknown die: $die" }

set root [file normalize [file join [file dirname [info script]] ../..]]
set csv [file join $root package bump_maps ${die}.csv]
set lef [file join $root package lef micro_bump.lef]
set input [file normalize $::env(INPUT_ODB)]
set output [file normalize $::env(OUTPUT_ODB)]
if {$input eq $output} { error "Refusing to overwrite the input ODB" }

read_db $input
read_lef -library $lef
set db [ord::get_db]
set block [ord::get_db_block]
set master [$db findMaster MICRO_BUMP]
if {$master eq "NULL" || $master eq ""} { error "Missing bump master" }

set dbu [$block getDbUnitsPerMicron]
set area [$block getDieArea]
set xmin [$area xMin]
set ymin [$area yMin]
set xmax [$area xMax]
set ymax [$area yMax]
set w [$master getWidth]
set h [$master getHeight]
set target [expr {$die eq "compute_die" ? 419.30 : 812.04}]
foreach dim [list [expr {double($xmax-$xmin)/$dbu}] [expr {double($ymax-$ymin)/$dbu}]] {
    if {abs($dim-$target)>0.03} {
        error "ODB dimensions don't match the bump map for $die (got $dim um)"
    }
}
if {$w != round(15.0*$dbu) || $h != round(15.0*$dbu)} {
    error "Bump master must be 15 x 15 um"
}

set f [open $csv r]
set header [gets $f]
if {$header ne "die,bump_id,row,column_from_facing_edge,x_um,y_um,nominal_diameter_um,net,type,direction"} {
    close $f
    error "Unexpected CSV header: $header"
}

# CSV center coordinates are relative to the die's lower-left corner.
# Convert to absolute DBU coordinates for the instance lower-left corner.
set sites [dict create]
set coords [dict create]
while {[gets $f line] >= 0} {
    if {[string trim $line] eq ""} { continue }
    set fields [split $line ,]
    if {[llength $fields] != 10} { error "Invalid CSV row: $line" }
    lassign $fields csvdie name row column cx cy diameter net kind direction

    if {$csvdie ne $die || ![regexp {^BUMP_R[0-9]{2}_C[0-9]{2}$} $name]} {
        error "Unexpected site $name for $csvdie"
    }
    if {$diameter != 15.0 || [dict exists $sites $name]} {
        error "Invalid or duplicate bump: $name"
    }
    set existing [$block findInst $name]
    if {$existing ne "NULL" && $existing ne ""} {
        error "Instance already exists: $name"
    }

    set x [expr {$xmin + round($cx*$dbu-$w/2.0)}]
    set y [expr {$ymin + round($cy*$dbu-$h/2.0)}]
    if {$x < $xmin || $y < $ymin || $x+$w > $xmax || $y+$h > $ymax} {
        error "Bump outside die boundary: $name"
    }
    if {[dict exists $coords [list $x $y]]} { error "Duplicate coordinate: $name" }
    dict set coords [list $x $y] 1
    dict set sites $name [list $x $y]
}
close $f
if {[dict size $sites] != 144} { error "Expected 144 bump sites" }

set count 0
dict for {name xy} $sites {
    lassign $xy x y
    set inst [odb::dbInst_create $block $master $name]
    if {$inst eq "NULL" || $inst eq ""} { error "Failed to create $name" }
    $inst setOrient R0
    $inst setLocation $x $y
    $inst setPlacementStatus FIRM
    if {[$inst getLocation] ne [list $x $y]} { error "Location mismatch: $name" }
    incr count
}
puts "BUMP_COUNT: $count"
puts "DIE: $die"
puts "Bump net assignment: deferred"
file mkdir [file dirname $output]
write_db $output
puts "Wrote $output"
