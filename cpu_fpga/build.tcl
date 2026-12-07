# ============================================================
# build.tcl - Vivado batch build for Arty A7-100T (F-04 Unit 3)
# (ASCII only: Vivado prints non-ASCII text as garbled characters)
#
# Run from this folder:
#   Vivado GUI Tcl Console:
#     cd C:/fpga_work/cpu_fpga
#     source build.tcl
#   Windows cmd / Linux shell:
#     vivado -mode batch -source build.tcl
#
# CPU selection (automatic):
#   hw/PipelineCPU_FPGA.v exists -> pipeline CPU (USE_PIPELINE)
#   otherwise                    -> single-cycle CPU (hw/SingleCycleCPU_FPGA.v)
#
# Output: build/cpu_top_arty.bit
# The C program is loaded from hw/MEMORY_PRELOAD.mem
# ============================================================
set use_ref [expr {[llength $argv] > 0 && [lindex $argv 0] eq "ref"}]
set use_pipe [file exists hw/PipelineCPU_FPGA.v]
if {$use_ref} {
    puts "INFO: building with TEACHER REFERENCE CPU"
} elseif {$use_pipe} {
    puts "INFO: building with STUDENT PIPELINE CPU (hw/PipelineCPU_FPGA.v + your Lab4 modules)"
} else {
    puts "INFO: building with STUDENT CPU (hw/SingleCycleCPU_FPGA.v + your Lab3 modules)"
}

create_project -force cofpga_arty build/vivado -part xc7a100tcsg324-1

set srcs [list hw/cpu_top_arty.v hw/SelfCheckLED.v hw/TCM_wrapper.v hw/dual_port_dist_ram.v \
               hw/uart_tx.v hw/uart_rx.v hw/parameters.vh]
if {$use_ref} {
    lappend srcs teacher_reference/SingleCycleCPU_FPGA.v
} else {
    # Student build: every other .v in hw/ (SingleCycleCPU_FPGA.v and the Lab3 modules)
    set student_files {}
    foreach f [glob hw/*.v] {
        if {[lsearch -exact $srcs $f] < 0} { lappend srcs $f; lappend student_files $f }
    }
}
add_files $srcs
if {!$use_ref} {
    # Lab3 is checked with Verilator, which accepts SystemVerilog constructs
    # (e.g. the template Control.v drives reg outputs with assign).
    # Compile the student modules as SystemVerilog so Vivado accepts them too.
    foreach f $student_files { set_property file_type SystemVerilog [get_files [file normalize $f]] }
}
add_files -norecurse hw/MEMORY_PRELOAD.mem
set_property file_type {Memory Initialization Files} [get_files MEMORY_PRELOAD.mem]
set_property include_dirs [list [file normalize hw]] [current_fileset]
add_files -fileset constrs_1 constraints/arty_a7_100t.xdc
set_property top cpu_top_arty [current_fileset]
if {$use_pipe && !$use_ref} {
    set_property verilog_define {USE_PIPELINE} [current_fileset]
}

launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {
    puts "ERROR: synthesis failed. Open the project and check the Messages tab."
    return
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    puts "ERROR: implementation failed. Open the project and check the Messages tab."
    return
}
file copy -force build/vivado/cofpga_arty.runs/impl_1/cpu_top_arty.bit build/cpu_top_arty.bit
puts "=============================================="
puts " DONE: build/cpu_top_arty.bit"
puts " Next: Open Hardware Manager > Open Target >"
puts "       Auto Connect > Program Device"
puts "=============================================="
