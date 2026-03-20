`timescale 1ns/1ps // Sets the simulation time unit to 1ns and precision to 1ps.

interface i3c_if(input logic clk); // Defines an interface named 'i3c_if' which takes 'clk' as an input port.
    logic reset_n; // Active-low reset signal.
    // I3C signals
    wire scl; // The serial clock for the I3C bus. Driven by the master.
    // Use a 'wone' (wired-OR) net type to model the open-drain behavior of SDA.
    // When multiple drivers exist, if any driver outputs a '0', the net value is '0'.
    // If all drivers are high-impedance ('z'), the net value is '1' (pulled-up).
    // 'wone' is not universally supported, so we use a tri net with a pullup assignment.
    tri sda;
    assign (pull1, pull0) sda = 1'b1; // Models a pull-up resistor

    // Signal for the master (driver) to control SDA. 
    // 1 = Pull SDA low, 0 = Release SDA (High-Z)
    logic sda_oe;
    logic scl_out; // Internal signal for driving SCL
    assign sda = sda_oe ? 1'b0 : 1'bz;
    assign scl = scl_out; // Drive the wire from the logic signal
    
    // Modport for the master driver, defining signal directions from the master's perspective.
    // This clarifies which signals the master (our UVM agent) needs to control.
    modport master (
        input clk, reset_n,
        output scl_out, sda_oe,
        input sda
    );

endinterface // End of the interface definition.
