open_project project/edge_cnn.xpr
foreach name {x w b mult shift output} {
    set path [file normalize sim/$name.hex]
    add_files -fileset sim_1 $path
    set_property file_type {Memory Initialization Files} [get_files $path]
}
set_property xsim.simulate.runtime all [get_filesets sim_1]
close_project
