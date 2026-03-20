`include "uvm_macros.svh"

import uvm_pkg::*;

class i3c_ref_model extends uvm_component;
    `uvm_component_utils(i3c_ref_model)

    // Analysis import to receive transactions from the monitor
    uvm_analysis_imp #(i3c_seq_item, i3c_ref_model) item_collected_imp;

    // Analysis port to send expected transactions to the scoreboard
    uvm_analysis_port #(i3c_seq_item) expected_item_port;

    // Slave's hardcoded address (matches the DUT in i3c_top.sv)
    const bit [6:0] SLAVE_ADDR = 7'h39;

    function new(string name = "i3c_ref_model", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        item_collected_imp = new("item_collected_imp", this);
        expected_item_port = new("expected_item_port", this);
    endfunction

    // This `write` function is the core logic of the reference model.
    // It gets called when the monitor broadcasts a transaction.
    virtual function void write(i3c_seq_item item);
        i3c_seq_item exp_item;

        // Create a new transaction to hold the expected values
        exp_item = i3c_seq_item::type_id::create("exp_item");

        // 1. Copy the inputs from the actual transaction
        exp_item.addr = item.addr;
        exp_item.rw = item.rw;
        exp_item.data = item.data; // For a write, master provides data. For a read, this is what the monitor saw.

        // 2. Predict the slave's response based on the protocol
        if (item.addr == SLAVE_ADDR) 
            begin
            // The current slave design only supports Write operations.
            // It will ACK if address matches AND it is a write (rw == 0).
            if (item.rw == 0) 
                begin 
                    exp_item.addr_ack = 1'b0; // Predict ACK for Write
                    foreach (item.data[i]) 
                        begin
                            exp_item.data_ack.push_back(1'b0); // Predict ACK for every data byte
                        end
                end 
            else 
                begin
                    // For Read operations (rw == 1), the slave logic goes to S_WAIT_STOP, causing a NACK.
                    exp_item.addr_ack = 1'b1; // Predict NACK
                end
            end 
        else 
            begin
                exp_item.addr_ack = 1'b1; // Predict NACK if address doesn't match
            end

        // 3. Broadcast the complete expected transaction to the scoreboard
        expected_item_port.write(exp_item);
    endfunction

endclass
