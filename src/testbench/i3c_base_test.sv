import uvm_pkg::*; // Imports the main UVM library package.
`include "uvm_macros.svh" // Includes UVM macros for factory registration, reporting, etc.

class i3c_base_test extends uvm_test; // Defines the base test class, inheriting from the UVM base test class.
    `uvm_component_utils(i3c_base_test) // Registers this class with the UVM factory.

    i3c_env m_env; // Declares a handle for the I3C environment component.
    virtual i3c_if vif; // Declares a handle for the virtual interface to connect to the DUT.

    // Constructor for the i3c_base_test class.
    function new(string name = "i3c_base_test", uvm_component parent = null);
        super.new(name, parent); // Calls the parent class (uvm_test) constructor.
    endfunction

    // The build_phase is used to construct components in the testbench hierarchy.
    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase); // Calls the parent class build_phase.
        m_env = i3c_env::type_id::create("m_env", this); // Creates an instance of the I3C environment.

        // Get the virtual interface handle from the configuration database.
        if (!uvm_config_db#(virtual i3c_if)::get(this, "", "vif", vif)) 
            begin
                // If the virtual interface is not found, report a fatal error and stop the simulation.
                uvm_report_fatal("NOVIF", "Virtual interface must be set for i3c_base_test");
            end

        // Set the virtual interface handle in the configuration database for the driver and monitor.
        uvm_config_db#(virtual i3c_if)::set(this, "m_env.m_agent.m_driver", "vif", vif);
        uvm_config_db#(virtual i3c_if)::set(this, "m_env.m_agent.m_monitor", "vif", vif);
    endfunction

    // A task to apply a reset sequence to the DUT.
    task reset_dut();
        uvm_report_info("RESET", "Starting DUT reset", UVM_MEDIUM);
        vif.reset_n <= 1'b0; // Drive the active-low reset signal low.
        repeat(5) @(posedge vif.clk); // Wait for 5 clock cycles.
        vif.reset_n <= 1'b1; // De-assert the reset signal.
        uvm_report_info("RESET", "DUT reset complete", UVM_MEDIUM);
    endtask

endclass