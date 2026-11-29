create_project edge_cnn ./project -part xc7a35tcpg236-1
add_files [glob ./rtl/*.v]
set_property top pointwise [current_fileset]
add_files -fileset sim_1 ./sim/integration.sv
set_property top integration [get_filesets sim_1]
update_compile_order -fileset sources_1
synth_design -top pointwise -part xc7a35tcpg236-1 -mode out_of_context -max_dsp 0 -flatten_hierarchy rebuilt
report_utilization -file reports/utilization.rpt
report_utilization -hierarchical -file reports/hierarchy.rpt
write_checkpoint -force reports/pointwise.dcp
catch {show_schematic [get_cells -hier -filter {IS_PRIMITIVE == 0}] -name accelerator; write_schematic -force -format pdf reports/vivado_schematic.pdf} msg
puts $msg
