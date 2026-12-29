# Clock frequency: 20 MHz
create_clock -name clk -period 50.0 [get_ports clk]

# Clock uncertainty
set_clock_uncertainty -setup 0.5 [get_clocks clk]
set_clock_uncertainty -hold 0.1 [get_clocks clk]

# Input delays
set_input_delay -clock clk -max 5.0 \
    [all_inputs -no_clocks]

set_input_delay -clock clk -min 0.0 \
    [all_inputs -no_clocks]

# Output delays
set_output_delay -clock clk -max 5.0 \
    [all_outputs]

set_output_delay -clock clk -min 0.0 \
    [all_outputs]

# Input transition and output loading
set_input_transition 0.1 [all_inputs -no_clocks]
set_load 0.02 [all_outputs]
