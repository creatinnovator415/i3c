`timescale 1ns/1ps

import uvm_pkg::*;
import i3c_pkg::*;

module i3c_top;

    // Clock and Reset
    logic clk;
    logic reset_n;

    // I3C Interface
    i3c_if vif(clk);

    // DUT Instantiation (I3C Slave)
    // The UVM agent acts as the master, so the DUT is the slave.
    i3c_slave dut (
        .clk(clk),
        .reset(reset_n), // Assuming active-low reset for consistency with TB
        .slave_addr(7'h39), // Hardcoded address, matches ref_model
        .rx_data(),         // Output port, can be left open for now
        .rx_data_valid(),   // Output port, can be left open for now
        .SCL(vif.scl),
        .SDA(vif.sda)
    );

    // Clock Generator (50 MHz)
    initial 
        begin
            clk = 0;
            forever #10 clk = ~clk;
        end

    // Connect reset to the interface
    assign vif.reset_n = reset_n;

    // Main test execution block
    initial 
        begin
            uvm_config_db#(virtual i3c_if)::set(null, "uvm_test_top", "vif", vif);
            run_test("simple_test");
        end

endmodule