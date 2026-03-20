`include "uvm_macros.svh"

// Sequence to scan all I3C addresses (0-127)
class i3c_scan_sequence extends uvm_sequence #(i3c_seq_item);
    `uvm_object_utils(i3c_scan_sequence)

    function new(string name = "i3c_scan_sequence");
        super.new(name);
    endfunction

    virtual task body();
        i3c_seq_item item;
        `uvm_info("SEQUENCE", "Starting I3C address scan...", UVM_MEDIUM)
        for (int i = 0; i < 128; i++) begin
            item = i3c_seq_item::type_id::create("item");
            start_item(item);
            item.addr = i;
            item.rw = 0; // Write mode (check for ACK)
            item.data.delete(); // No data payload, just address phase
            finish_item(item);
        end
        `uvm_info("SEQUENCE", "I3C address scan finished.", UVM_MEDIUM)
    endtask
endclass

class simple_test extends i3c_base_test; // Defines a specific test that inherits from i3c_base_test.
    `uvm_component_utils(simple_test) // Registers this class with the UVM factory.

    // Constructor for the simple_test class.
    function new(string name = "simple_test", uvm_component parent = null);
        super.new(name, parent); // Calls the parent class (i3c_base_test) constructor.
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
    endfunction

    // The run_phase is where time-consuming simulation activity occurs.
    virtual task run_phase(uvm_phase phase);
        i3c_scan_sequence seq; // Declares a handle for the sequence to be run.
        phase.raise_objection(this); // Prevents the simulation from ending prematurely.

        // 1. Reset the DUT using the task from the base class.
        reset_dut();

        // 2. Create and start the sequence on the agent's sequencer.
        seq = i3c_scan_sequence::type_id::create("seq"); // Creates an instance of the simple_sequence.
        seq.start(m_env.m_agent.m_sequencer); // Starts the sequence, which will generate transactions.

        phase.drop_objection(this); // Signals that this phase is complete, allowing the simulation to end.
    endtask
endclass