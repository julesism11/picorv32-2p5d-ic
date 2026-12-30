CHIPLET ?= compute_die

export DESIGN_NAME = $(CHIPLET)
export DESIGN_NICKNAME = $(CHIPLET)

export PLATFORM = sky130hd

# Select RTL files based on chiplet
ifeq ($(CHIPLET),compute_die)

export VERILOG_FILES = \
    /project/rtl/picorv32.v \
    /project/rtl/compute_die.v

else ifeq ($(CHIPLET),memory_die)

export VERILOG_FILES = \
    /project/rtl/memory_die.v

# Allow synthesis of 8192-bit memory
export SYNTH_MEMORY_MAX_BITS = 16384
export SYNTH_MOCK_LARGE_MEMORIES = 0

else

$(error Unsupported chiplet: $(CHIPLET))

endif

# Timing constraints
export SDC_FILE = /project/constraints/chiplet.sdc

# Physical design settings for later stages
export CORE_UTILIZATION = 50
export CORE_ASPECT_RATIO = 1.0
export CORE_MARGIN = 5
export PLACE_DENSITY = 0.60

# Physical cell insertion
export TAPCELL_TCL = /project/scripts/floorplan/tapcell.tcl

# Power distribution network
export PDN_TCL = /project/scripts/floorplan/pdn.tcl
