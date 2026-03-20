class i3c_seq_item extends uvm_sequence_item; // Defines the sequence item class, representing a single I3C transaction.
    // TODO: Implement and refine I3C specific transaction fields as needed.
    rand bit [6:0] addr; // A 7-bit random variable for the slave address.
    rand bit       rw; // A random variable for the read/write control bit (0 for write, 1 for read).
    rand byte      data[$]; // A queue of random bytes for the data payload.
    rand bit       expect_nack; // Control flag to suppress NACK errors (e.g. for scanning)

    // Acknowledge bits
    rand bit     addr_ack;    // Acknowledge bit for the address phase
    bit          data_ack[$];  // A queue of acknowledge bits for each data byte

    // Register with factory and enable field automation macros for print, copy, compare, etc.
    `uvm_object_utils_begin(i3c_seq_item)
        `uvm_field_int(addr, UVM_DEFAULT)
        `uvm_field_int(rw, UVM_DEFAULT)
        `uvm_field_queue_int(data, UVM_DEFAULT)
        `uvm_field_int(expect_nack, UVM_DEFAULT)
        `uvm_field_int(addr_ack, UVM_ALL_ON | UVM_NOCOMPARE)
        `uvm_field_queue_int(data_ack, UVM_ALL_ON | UVM_NOCOMPARE)
    `uvm_object_utils_end

    // Constraints to ensure valid I3C transactions
    constraint addr_c { addr != 0; } // Avoid general call address if not supported
    constraint data_size_c { data.size() inside {[1:32]}; } // Limit payload size
    constraint expect_nack_c { soft expect_nack == 0; } // Default to expecting ACK
    constraint addr_ack_c { soft addr_ack == expect_nack; } // Expect addr_ack to match expect_nack flag

    // Constructor for the i3c_seq_item class.
    function new(string name = "i3c_seq_item");
        super.new(name); // Calls the parent class (uvm_sequence_item) constructor.
    endfunction

endclass // End of the class definition.