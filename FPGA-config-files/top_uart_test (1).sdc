#  top_uart_test.sdc  –  Synopsys Design Constraints
#  Intel Quartus Prime timing constraints for DE10-Lite @ 50 MHz


# 50 MHz system clock  (period = 20 ns)
create_clock -name {MAX10_CLK1_50} -period 20.000 -waveform {0.000 10.000} [get_ports {MAX10_CLK1_50}]

# Derive PLL clocks (none used here, but good practice)
derive_pll_clocks

# Derive clock uncertainty
derive_clock_uncertainty

# Relax I/O constraints (switches / LEDs are quasi-static)
set_false_path -from [get_ports {KEY[*]}]  -to [all_registers]
set_false_path -from [get_ports {SW[*]}]   -to [all_registers]
set_false_path -from [all_registers]        -to [get_ports {LEDR[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX0[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX1[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX2[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX3[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX4[*]}]
set_false_path -from [all_registers]        -to [get_ports {HEX5[*]}]
