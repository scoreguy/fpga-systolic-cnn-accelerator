create_project -in_memory -part xc7a35tcpg236-1
read_verilog [glob rtl/*.v]
synth_design -rtl -top pointwise -part xc7a35tcpg236-1
start_gui
show_schematic [get_cells -hier -filter {IS_PRIMITIVE == 0}]
write_schematic -force -format pdf reports/elaborated_design.pdf
exit
