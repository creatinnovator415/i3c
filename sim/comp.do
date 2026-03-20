
# Compile vhdl file
proc comp {filename} {
  set UVM_PATH $::env(V_UVM_PATH)
  set PROJECT_PATH $::env(V_PROJECT_PATH)
  echo "The project path is: $PROJECT_PATH"
  if {[file exists ${PROJECT_PATH}/${filename}]} {
    set ext [file extension ${PROJECT_PATH}/${filename}]
    puts "## Compiling $filename"
    if {$ext eq ".vhd" || $ext eq ".vhdl"} {
      vcom -93 -quiet ${PROJECT_PATH}/${filename} -work work -lint
    } elseif {$ext eq ".sv" || $ext eq ".v"} {
      vlog +incdir+${UVM_PATH}  +incdir+[file dirname ${PROJECT_PATH}/${filename}] ${PROJECT_PATH}/${filename} -work work
    } else {
      puts "## WARNING: Unknown file extension: ${filename}"
    }
  } else {
    puts "## WARNING: File not found: ${filename}"
  }
}

# Create library "work" if necessary
catch {vlib work}

# Compile all sources in an order that respects dependencies.

# 1. DUT (Device Under Test)
# The i3c_Master.sv is not needed for the UVM testbench, as the agent acts as the master.
comp src/design/i3c_slave.sv

# 2. UVM Testbench Components
# The compilation order is critical for dependencies.
# Interface -> Sequence Item -> Components -> Package -> Tests -> Top
comp src/testbench/i3c_if.sv

# UVM Package (includes all class files via `include, so we only compile the package)
# The individual files (driver, monitor, etc.) should NOT be compiled separately.
comp src/testbench/i3c_pkg.sv

# UVM Tests (these import the package)
# Top-level module that instantiates the DUT and runs the test
comp src/testbench/i3c_top.sv