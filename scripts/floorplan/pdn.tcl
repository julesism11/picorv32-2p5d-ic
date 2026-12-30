# Define voltage domain
set_voltage_domain \
    -name CORE \
    -power VDD \
    -ground VSS

# Define standard-cell power grid
define_pdn_grid \
    -name grid \
    -voltage_domains CORE \
    -pins {met5}

# MET1: standard-cell power rails
add_pdn_stripe \
    -grid grid \
    -layer met1 \
    -width 0.48 \
    -pitch 5.44 \
    -offset 0 \
    -followpins

# MET4: vertical power straps
add_pdn_stripe \
    -grid grid \
    -layer met4 \
    -width 1.60 \
    -pitch 27.14 \
    -offset 13.57

# MET5: horizontal power straps
add_pdn_stripe \
    -grid grid \
    -layer met5 \
    -width 1.60 \
    -pitch 27.20 \
    -offset 13.60

# Connect standard-cell rails to met4
add_pdn_connect \
    -grid grid \
    -layers {met1 met4}

# Connect met4 to met5
add_pdn_connect \
    -grid grid \
    -layers {met4 met5}
