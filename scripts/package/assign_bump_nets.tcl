# Logical-only bump assignment checkpoint. No routing or signoff.
set exit_on_error 1
foreach key {DIE INPUT_ODB OUTPUT_ODB} {
    if {![info exists ::env($key)] || $::env($key) eq ""} {
        error "Missing environment variable $key"
    }
}
set die $::env(DIE)
if {$die ni {compute_die memory_die}} { error "Unexpected die $die" }
set root [file normalize [file join [file dirname [info script]] ../..]]
set csv [file join $root package bump_maps ${die}.csv]
set input [file normalize $::env(INPUT_ODB)]
set output [file normalize $::env(OUTPUT_ODB)]
if {$input eq $output} { error "Refusing to overwrite the input ODB" }

proc is_null {obj} { expr {$obj eq "" || $obj eq "NULL"} }

# Prefer the exact planned supply net when its type is correct.
# Otherwise accept only a single unambiguous supply of the required type.
proc supply_net {block preferred kind} {
    set net [$block findNet $preferred]
    if {![is_null $net]} {
        if {[$net getSigType] ne $kind} {
            error "Net $preferred exists but is not typed $kind"
        }
        return $net
    }
    set candidates {}
    foreach n [$block getNets] {
        if {[$n getSigType] eq $kind} { lappend candidates $n }
    }
    if {[llength $candidates] != 1} {
        error "Cannot resolve $preferred: expected exactly one $kind net"
    }
    return [lindex $candidates 0]
}

read_db $input
set block [ord::get_db_block]
set vdd [supply_net $block VDD POWER]
set vss [supply_net $block VSS GROUND]
puts "POWER_NET: [$vdd getName]"
puts "GROUND_NET: [$vss getName]"

set f [open $csv r]
if {[gets $f] ne "die,bump_id,row,column_from_facing_edge,x_um,y_um,nominal_diameter_um,net,type,direction"} {
    close $f
    error "Unexpected CSV header"
}

# Preflight entire map before changing connectivity.
set assignments {}
set seen [dict create]
set counts [dict create D2D 0 SYSTEM 0 POWER 0 GROUND 0 SPARE 0]
while {[gets $f line] >= 0} {
    if {[string trim $line] eq ""} { continue }
    set fields [split $line ,]
    if {[llength $fields] != 10} { error "Malformed CSV: $line" }
    lassign $fields csvdie id row col x y diameter planned kind direction
    if {$csvdie ne $die || [dict exists $seen $id]} {
        error "Wrong die or duplicate bump: $id"
    }
    dict set seen $id 1
    if {![dict exists $counts $kind]} { error "Unknown bump type $kind" }
    dict incr counts $kind

    set inst [$block findInst $id]
    if {[is_null $inst]} { error "Missing bump instance $id" }
    if {[[$inst getMaster] getName] ne "MICRO_BUMP"} {
        error "Not a MICRO_BUMP: $id"
    }
    set iterm [$inst findITerm PAD]
    if {[is_null $iterm]} { error "Missing PAD pin: $id" }
    if {![is_null [$iterm getNet]]} {
        error "Bump already connected: $id. Use the 2_5 checkpoint."
    }

    set net ""
    switch -- $kind {
        D2D - SYSTEM {
            # Resolve actual net through the RTL top-level port, even if
            # the net name itself changed during synthesis.
            if {$direction ni {IN OUT}} {error "Invalid signal direction: $id"}
            set bterm [$block findBTerm $planned]
            if {[is_null $bterm]} { error "Missing RTL port: $planned ($id)" }
            set expected [expr {$direction eq "IN" ? "INPUT" : "OUTPUT"}]
            if {[$bterm getIoType] ne $expected} {
                error "Port direction mismatch: $planned, expected $expected"
            }
            set net [$bterm getNet]
            if {[is_null $net]} { error "RTL port has no net: $planned" }
        }
        POWER {
            if {$planned ne "VDD"} {error "Unexpected power assignment: $id"}
            set net $vdd
        }
        GROUND {
            if {$planned ne "VSS"} {error "Unexpected ground assignment: $id"}
            set net $vss
        }
        SPARE {
            if {$planned ne ""} { error "Spare has planned net: $id" }
        }
    }
    lappend assignments [list $id $iterm $net $planned $kind $direction]
}
close $f

set expected_system [expr {$die eq "compute_die" ? 3 : 2}]
set expected_spare [expr {$die eq "compute_die" ? 6 : 7}]
set expected_counts [dict create D2D 103 SYSTEM $expected_system POWER 16 GROUND 16 SPARE $expected_spare]
dict for {kind expected} $expected_counts {
    if {[dict get $counts $kind] != $expected} {
        error "Wrong $kind count: [dict get $counts $kind], expected $expected"
    }
}

# Ensure no extra bump instances exist outside the CSV.
set total 0
foreach inst [$block getInsts] {
    if {[[$inst getMaster] getName] eq "MICRO_BUMP"} {
        incr total
        if {![dict exists $seen [$inst getName]]} {
            error "Unexpected bump instance: [$inst getName]"
        }
    }
}
if {$total != 144 || [dict size $seen] != 144} { error "Expected 144 bumps" }

set connected 0
set report_rows {}
foreach a $assignments {
    lassign $a id iterm net planned kind direction
    set actual ""
    if {$kind ne "SPARE"} {
        # Connect only the instance terminal, preserving original top-level
        # ports and existing routing. This does not generate a wire or via.
        odb::dbITerm_connect $iterm $net
        set got [$iterm getNet]
        if {[is_null $got] || [$got getName] ne [$net getName]} {
            error "Connectivity verification failed at $id"
        }
        set actual [$got getName]
        incr connected
    } elseif {![is_null [$iterm getNet]]} {
        error "Spare incorrectly connected: $id"
    }
    lappend report_rows [list $id $planned $actual $kind $direction]
}

# Quote all report fields for names with special characters.
proc csvquote {s} {
    return "\"[string map [list \" \"\"] $s]\""
}
file mkdir [file dirname $output]
set report [file join [file dirname $output] 2_6_bump_connectivity.csv]
set rpt [open $report w]
puts $rpt "bump_id,planned_net,actual_net,type,direction"
foreach r $report_rows {
    puts $rpt [join [lmap field $r {csvquote $field}] ,]
}
close $rpt
puts "DIE: $die"
puts "BUMP_COUNT: $total"
dict for {kind count} $counts { puts "BUMP_$kind: $count" }
puts "BUMP_CONNECTED: $connected"
puts "BUMP_UNCONNECTED: $expected_spare"
puts "Routing not performed. Existing met5 overlaps are unresolved."
write_db $output
puts "Wrote $output"
puts "Wrote $report"
