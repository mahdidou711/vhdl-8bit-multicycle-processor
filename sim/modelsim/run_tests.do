# Self-checking regression for the 8-bit processor, for ModelSim.
#
# Usage, from the repository root:
#   vsim -c -do sim/modelsim/run_tests.do
#
# A test fails when its testbench stops on an assertion of severity "failure"
# (final FAIL verdict, protocol violation or watchdog timeout). The exit code
# is 0 when all tests pass, 1 on a test or tool failure, and 2 when the script
# is not started from the repository root.

onerror {quit -f -code 1}

if {![file exists rtl/proc_8.vhd]} {
    echo "error: run this script from the repository root"
    quit -f -code 2
}

if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

# Compilation order follows the component hierarchy
foreach source_file {
    rtl/addsub_8.vhd
    rtl/logic_8.vhd
    rtl/shifter_8.vhd
    rtl/mult_shift_add.vhd
    rtl/sqrt16.vhd
    rtl/ual_8.vhd
    rtl/proc_8.vhd
    tb/tb_pkg.vhd
    tb/tb_addsub_8.vhd
    tb/tb_logic_8.vhd
    tb/tb_shifter_8.vhd
    tb/tb_mult_shift_add.vhd
    tb/tb_sqrt16.vhd
    tb/tb_ual_8.vhd
    tb/tb_proc_8.vhd
} {
    vcom -93 -work work $source_file
}

# Test name, top-level unit, generic overrides
set tests {
    {addsub_8       tb_addsub_8       {}}
    {logic_8        tb_logic_8        {}}
    {shifter_8      tb_shifter_8      {}}
    {mult_shift_add tb_mult_shift_add {}}
    {sqrt16         tb_sqrt16         {}}
    {ual_8          tb_ual_8          {}}
    {proc_8_program tb_proc_8         {-gRUN_TO_HALT=false}}
    {proc_8_halt    tb_proc_8         {-gRUN_TO_HALT=true}}
}

set failed {}

foreach test $tests {
    set name     [lindex $test 0]
    set top      [lindex $test 1]
    set generics [lindex $test 2]

    echo "=== $name ==="
    eval vsim -quiet $generics work.$top

    # Break only on severity "failure", then continue with this script
    set BreakOnAssertion 3
    set test_failed 0
    onbreak {set test_failed 1; resume}
    run -all
    quit -sim

    if {$test_failed} {
        lappend failed $name
        echo "\[FAIL\] $name"
    } else {
        echo "\[PASS\] $name"
    }
}

set total [llength $tests]
set errors [llength $failed]
echo "Summary: [expr {$total - $errors}] passed, $errors failed"

if {$errors != 0} {
    echo "RESULT: FAIL ($failed)"
    quit -f -code 1
}
echo "RESULT: OK"
quit -f -code 0
