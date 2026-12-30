# Run with: source scripts/create_project.tcl
# Creates a project only. It deliberately does not launch any design runs.
set repo_root [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $repo_root out vivado]
if {[file exists [file join $project_dir fpga_image_processor.xpr]]} {
    error "Project already exists. Open out/vivado/fpga_image_processor.xpr instead."
}
create_project fpga_image_processor $project_dir -part xc7k325tffg900-2
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
set rtl_files [glob -directory [file join $repo_root src] */*.v]
add_files -norecurse $rtl_files
add_files -fileset constrs_1 -norecurse [file join $repo_root xdc genesys2_master.xdc]
set test_files [concat [glob -directory [file join $repo_root tb unit] *.v] [glob -directory [file join $repo_root tb system] *.v]]
add_files -fileset sim_1 -norecurse $test_files
set_property top fpga_img_accel_top [get_filesets sources_1]
set_property top tb_system_top [get_filesets sim_1]
set_property xsim.simulate.runtime all [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: [file join $project_dir fpga_image_processor.xpr]"
puts "No synthesis, implementation, simulation, or bitstream run was launched."
