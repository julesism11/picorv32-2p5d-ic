# Educational PG bump access. The input must be the RDL version of 2_6.
set exit_on_error 1
foreach key {DIE INPUT_ODB OUTPUT_ODB} {
    if {![info exists ::env($key)] || $::env($key) eq ""} {
        error "Missing environment variable $key"
    }
}
set die $::env(DIE)
if {$die ni {compute_die memory_die}} {error "Unknown die: $die"}
set input [file normalize $::env(INPUT_ODB)]
set output [file normalize $::env(OUTPUT_ODB)]
if {$input eq $output} {error "Refusing to overwrite the input ODB"}

proc pg_null {obj} {expr {$obj eq "" || $obj eq "NULL"}}
proc rect_of {box} {
    return [list [$box xMin] [$box yMin] [$box xMax] [$box yMax]]
}
proc overlaps {a b gap} {
    lassign $a ax1 ay1 ax2 ay2
    lassign $b bx1 by1 bx2 by2
    # Positive-area overlap after growing the first rectangle by gap.
    # Exact equality at the requested gap is accepted.
    return [expr {$ax1-$gap < $bx2 && $ax2+$gap > $bx1 &&
                  $ay1-$gap < $by2 && $ay2+$gap > $by1}]
}
proc inside {a b} {
    lassign $a x1 y1 x2 y2
    lassign $b bx1 by1 bx2 by2
    return [expr {$x1 >= $bx1 && $y1 >= $by1 && $x2 <= $bx2 && $y2 <= $by2}]
}

read_db $input
set block [ord::get_db_block]
set tech [ord::get_db_tech]
set rdl [$tech findLayer RDL1]
set via [$tech findVia VIA_RDL]
if {[pg_null $rdl] || [pg_null $via]} {
    error "RDL technology missing. Use the rdl flow variant."
}
set dbu [$block getDbUnitsPerMicron]
set half [expr {round(1.0*$dbu)}]
set gap [expr {round(2.0*$dbu)}]
set inset [expr {round(2.5*$dbu)}]
set size [expr {round(15.0*$dbu)}]
set padsize [expr {round(10.0*$dbu)}]
set maxrun [expr {round(20.0*$dbu)}]
set diebox [rect_of [$block getDieArea]]
if {[$rdl getWidth] != 2*$half} {
    error "Expected RDL1 minimum width 2 um"
}
set viashapes {}
foreach b [$via getBoxes] {
    dict lappend viashapes [[$b getTechLayer] getName] [rect_of $b]
}
set expectedmetal [list [expr {-$half}] [expr {-$half}] $half $half]
foreach layer {met5 RDL1} {
    if {![dict exists $viashapes $layer] ||
        [dict get $viashapes $layer] ne [list $expectedmetal]} {
        error "Unexpected $layer via enclosure. Verify VIA_RDL dimensions."
    }
}
set cut_half [expr {round(0.5*$dbu)}]
set expectedcut [list [expr {-$cut_half}] [expr {-$cut_half}] $cut_half $cut_half]
if {![dict exists $viashapes RDL_CUT] ||
    [dict get $viashapes RDL_CUT] ne [list $expectedcut]} {
    error "Unexpected VIA_RDL cut dimensions"
}

# Capture all original bump pad rectangles, including signal and spare pads.
# Our LEF is a centered 10x10 terminal inside a 15x15 R0 bump master.
set pads {}
set pgbumps {}
set counts [dict create POWER 0 GROUND 0]
foreach inst [$block getInsts] {
    if {[[$inst getMaster] getName] ne "MICRO_BUMP"} {continue}
    set name [$inst getName]
    if {[$inst getOrient] ne "R0"} {error "Unexpected orientation: $name"}
    lassign [rect_of [$inst getBBox]] x1 y1 x2 y2
    if {$x2-$x1 != $size || $y2-$y1 != $size} {error "Wrong bump size: $name"}
    set iterm [$inst findITerm PAD]
    if {[pg_null $iterm]} {error "Missing PAD: $name"}
    set geometries {}
    foreach mpin [[$iterm getMTerm] getMPins] {
        foreach shape [$mpin getGeometry] {
            if {[[$shape getTechLayer] getName] ne "RDL1"} {
                error "Bump pad not on RDL1: $name"
            }
            lappend geometries [rect_of $shape]
        }
    }
    set expected [list $inset $inset [expr {$inset+$padsize}] [expr {$inset+$padsize}]]
    if {$geometries ne [list $expected]} {error "Unexpected PAD geometry: $name"}
    set pad [list [expr {$x1+$inset}] [expr {$y1+$inset}] \
                  [expr {$x2-$inset}] [expr {$y2-$inset}]]
    lappend pads [list $name $pad]
    set net [$iterm getNet]
    if {[pg_null $net]} {continue}
    set type [$net getSigType]
    if {$type ni {POWER GROUND}} {continue}
    dict incr counts $type
    set cx [expr {($x1+$x2)/2}]
    set cy [expr {($y1+$y2)/2}]
    lappend pgbumps [list $name $net $cx $cy]
}
if {[llength $pads] != 144 || [dict get $counts POWER] != 16 ||
    [dict get $counts GROUND] != 16} {error "Unexpected bump counts: $counts"}

# Build the candidate stripe list and a conservative obstacle list on met5.
# The baseline floorplan must have no existing RDL special wires.
set stripes {}
set met5shapes {}
foreach net [$block getNets] {
    set n [$net getName]
    foreach swire [$net getSWires] {
        foreach w [$swire getWires] {
            if {[$w isVia]} {
                set def [$w getTechVia]
                if {[pg_null $def]} {set def [$w getBlockVia]}
                if {[pg_null $def]} {error "Cannot inspect an existing PG via"}
                set lo [[$def getBottomLayer] getName]
                set hi [[$def getTopLayer] getName]
                if {$lo eq "RDL1" || $hi eq "RDL1"} {
                    error "Existing RDL via; use the clean 2_6 ODB"
                }
                if {$lo eq "met5" || $hi eq "met5"} {
                    # Entire placed via bbox is conservative for top-metal spacing.
                    lappend met5shapes [list $n [rect_of $w]]
                }
                continue
            }
            set layer [[$w getTechLayer] getName]
            if {$layer eq "RDL1"} {error "Existing RDL wire; use the clean 2_6 ODB"}
            if {$layer ne "met5"} {continue}
            set r [rect_of $w]
            lappend met5shapes [list $n $r]
            lassign $r x1 y1 x2 y2
            if {[$net getSigType] in {POWER GROUND} && $x2-$x1 > $y2-$y1} {
                lappend stripes [list $n $r]
            }
        }
    }
}
if {![llength $stripes]} {error "No horizontal PG stripes found on met5"}
puts "MET5_HORIZONTAL_PG_STRIPES: [llength $stripes]"

# Plan the shortest legal vertical route to a same-net stripe; validate every
# candidate before making any changes to the database.
set plan {}
set assigned_routes {}
foreach bump [lsort -index 0 $pgbumps] {
    lassign $bump id net cx cy
    set netname [$net getName]
    set candidates {}
    foreach stripe $stripes {
        lassign $stripe sn sr
        if {$sn ne $netname} {continue}
        lassign $sr sx1 sy1 sx2 sy2
        if {$cx-$half < $sx1 || $cx+$half > $sx2} {continue}
        set vy [expr {($sy1+$sy2)/2}]
        set dist [expr {abs($vy-$cy)}]
        if {$dist > $maxrun} {continue}
        lappend candidates [list $dist $vy $sr]
    }
    set best {}
    foreach candidate [lsort -integer -index 0 $candidates] {
        lassign $candidate dist vy sr
        set route [list [expr {$cx-$half}] [expr {min($cy,$vy)-$half}] \
                        [expr {$cx+$half}] [expr {max($cy,$vy)+$half}]]
        set bottom [list [expr {$cx-$half}] [expr {$vy-$half}] \
                         [expr {$cx+$half}] [expr {$vy+$half}]]
        if {![inside $route $diebox] || ![inside $bottom $diebox] ||
            ![overlaps $bottom $sr 0]} {continue}
        set blocked 0
        # The RDL segment includes the upper via metal. Avoid every other pad,
        # even on the same supply, to keep each access path separate.
        foreach other $pads {
            lassign $other oid rect
            if {$oid ne $id && [overlaps $route $rect $gap]} {
                set blocked 1
                break
            }
        }
        if {$blocked} {continue}
        foreach rect $assigned_routes {
            if {[overlaps $route $rect $gap]} {set blocked 1; break}
        }
        if {$blocked} {continue}
        foreach shape $met5shapes {
            lassign $shape sn rect
            if {$sn ne $netname && [overlaps $bottom $rect $gap]} {
                set blocked 1
                break
            }
        }
        if {$blocked} {continue}
        set best [list $id $net $netname $cx $cy $vy $dist $route]
        break
    }
    if {$best eq ""} {
        error "No clear <=20 um vertical RDL access for $id ($netname). Inspect met5 and RDL geometry."
    }
    lappend plan $best
    lappend assigned_routes [lindex $best 7]
}
if {[llength $plan] != 32} {error "Expected 32 planned supply connections"}

# Each access is an explicit special-wire rectangle and a technology via.
# The via's 2x2 bottom metal overlaps the narrower same-net met5 stripe.
if {![llength [info commands odb::dbSWire_create]] ||
    ![llength [info commands odb::dbSBox_create]]} {
    error "Required OpenDB special-wire creation API is unavailable"
}
set routes 0
set vias 0
set max_distance 0
set report_rows {}
foreach p $plan {
    lassign $p id net netname cx cy vy dist rect
    set sw [odb::dbSWire_create $net ROUTED]
    if {[pg_null $sw]} {error "Special wire creation failed for $id"}
    set r [odb::dbSBox_create $sw $rdl {*}$rect STRIPE]
    if {[pg_null $r]} {error "RDL segment creation failed for $id"}
    incr routes
    set v [odb::dbSBox_create $sw $via $cx $vy STRIPE]
    if {[pg_null $v]} {error "RDL via creation failed for $id"}
    incr vias
    if {![$v isVia]} {error "Expected a via at $id"}
    if {$dist > $max_distance} {set max_distance $dist}
    lappend report_rows [list $id $netname [expr {double($cx)/$dbu}] \
        [expr {double($cy)/$dbu}] [expr {double($cx)/$dbu}] \
        [expr {double($vy)/$dbu}] [expr {double($dist)/$dbu}]]
}
puts "DIE: $die"
puts "PG_POWER_BUMPS: [dict get $counts POWER]"
puts "PG_GROUND_BUMPS: [dict get $counts GROUND]"
puts "PG_RDL_SEGMENTS: $routes"
puts "PG_RDL_VIAS: $vias"
puts "PG_MAX_CENTER_TO_VIA_UM: [expr {double($max_distance)/$dbu}]"
puts "PG_ACCESS_GEOMETRY: PASS (limited rectangle checks only)"
file mkdir [file dirname $output]
write_db $output
set report [file join [file dirname $output] 2_7_pg_bump_access.csv]
set fp [open $report w]
puts $fp "bump_id,net,bump_x_um,bump_y_um,via_x_um,via_y_um,center_to_via_um"
foreach row $report_rows {puts $fp [join $row ,]}
close $fp
puts "Wrote $output"
puts "Wrote $report"
