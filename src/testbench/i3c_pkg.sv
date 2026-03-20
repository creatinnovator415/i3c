`timescale 1ns/1ps // Sets the simulation time unit and precision.
package i3c_pkg; // Defines a package named 'i3c_pkg'.
    import uvm_pkg::*; // Imports the UVM library, making its contents available inside this package.
    `include "uvm_macros.svh" // Includes the file containing UVM macros.
    `include "i3c_seq_item.sv" // Includes the transaction item definition.
    `include "i3c_driver.sv" // Includes the driver class definition.
    `include "i3c_monitor.sv" // Includes the monitor class definition.
    `include "i3c_agent.sv" // Includes the agent class definition.
    `include "i3c_ref_model.sv" // Includes the reference model class definition.
    `include "i3c_scoreboard.sv" // Includes the scoreboard class definition.
    `include "i3c_env.sv" // Includes the environment class definition.
    // The base test is included in the package to make it available to specific tests.
    `include "i3c_base_test.sv"
    // Include the concrete test to ensure factory registration
    `include "simple_test.sv"
endpackage // End of the package definition.
