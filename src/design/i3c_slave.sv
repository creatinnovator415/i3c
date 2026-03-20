// -----------------------------------------------------------
// File Name: i3c_slave.sv
// Module Name: i3c_slave
// Function: Basic I3C/I2C Slave with Address Matching and ACK
// -----------------------------------------------------------

module i3c_slave (
    input logic clk,
    input logic reset,
    input logic [6:0] slave_addr,    // The 7-bit address for this slave
    output logic [7:0] rx_data,      // Received data byte
    output logic       rx_data_valid,  // Pulse high when rx_data is valid
    inout logic SCL,
    inout logic SDA
);

  // --- Internal Signals ---
  logic sda_out;      // Value to drive on SDA when enabled
  logic sda_oe;       // Output Enable for the SDA line (1=Drive, 0=High-Z)

  // Tri-state buffer for SDA line
  assign SDA = sda_oe ? sda_out : 1'bz;

  // --- State Machine Definition ---
  typedef enum {
    S_IDLE,        // Waiting for a START condition
    S_SHIFT_ADDR,  // Shifting in the 7-bit address and R/W bit
    S_CHECK_ADDR,  // Check if the received address matches
    S_SEND_ACK,    // Drive ACK for address or data
    S_RECV_DATA,   // Shifting in a data byte
    S_WAIT_STOP    // Wait for transaction to end (e.g., read op, addr mismatch)
  } slave_state_t;

  slave_state_t state, next_state;

  // --- Internal Registers ---
  logic [2:0] bit_cnt;      // Counts bits received (0-7)
  logic [7:0] addr_shifter; // Shift register to capture address+RW
  logic [7:0] data_shifter; // Shift register to capture received data
  logic scl_sync, scl_d1;   // Synchronized SCL and delayed version for edge detection
  logic sda_sync, sda_d1;   // Synchronized SDA and delayed version for edge detection
  logic start_det, stop_det; // Detected START and STOP conditions
  logic scl_rising, scl_falling; // Detected SCL edges

  // --- Logic Implementation ---

  // 1. Synchronize inputs and detect edges
  // This is crucial for reliably detecting bus conditions.
  always @(posedge clk) 
  begin
    if (reset) 
      begin
        scl_sync <= 1'b1;
        scl_d1   <= 1'b1;
        sda_sync <= 1'b1;
        sda_d1   <= 1'b1;
      end 
    else 
      begin
        scl_sync <= SCL;
        scl_d1   <= scl_sync;
        sda_sync <= SDA;
        sda_d1   <= sda_sync;
      end
  end

  // Detect START/STOP conditions (changes on SDA while SCL is high)
  assign start_det = scl_d1 &  sda_d1 & ~sda_sync;
  assign stop_det  = scl_d1 & ~sda_d1 &  sda_sync;

  // Detect SCL edges
  assign scl_rising  = ~scl_d1 & scl_sync;
  assign scl_falling =  scl_d1 & ~scl_sync;

  // 2. State Register Update (Sequential)
  always @(posedge clk) begin
    if (reset) 
      begin
      state <= S_IDLE;
      bit_cnt <= 3'b0;
      addr_shifter <= 8'b0;
      data_shifter <= 8'b0;
      rx_data <= 8'b0;
      rx_data_valid <= 1'b0;
      end 
    else
      begin
        // Reset state machine on STOP condition, regardless of current state
        if (stop_det)
          begin
            rx_data_valid <= 1'b0; // De-assert on stop
            state <= S_IDLE;
            bit_cnt <= 3'b0;
          end
        // A REPEATED START condition also aborts the current operation and starts a new one.
        // This is checked only when not in IDLE to avoid conflict with a normal START.
        else if (start_det && state != S_IDLE)
          begin
            state <= S_SHIFT_ADDR;
            bit_cnt <= 3'b0;
            addr_shifter <= 8'b0;
            rx_data_valid <= 1'b0;
          end
        else 
          begin
          state <= next_state;
          // Update registers based on decisions in the combinational block
          rx_data_valid <= 1'b0; // Default to not valid, pulse for one cycle
          if (state == S_IDLE && next_state == S_SHIFT_ADDR) 
            begin
              bit_cnt <= 3'b0;
              addr_shifter <= 8'b0;
            end 
          else if (state == S_SHIFT_ADDR && scl_rising) 
            begin
              bit_cnt <= bit_cnt + 1;
              addr_shifter <= {addr_shifter[6:0], sda_sync};
            end
          else if (state == S_SEND_ACK && next_state == S_RECV_DATA) 
            begin
              bit_cnt <= 3'b0; // Reset bit counter for data byte
            end 
          else if (state == S_RECV_DATA && scl_rising) 
            begin
              bit_cnt <= bit_cnt + 1;
              data_shifter <= {data_shifter[6:0], sda_sync};
              if (bit_cnt == 7) begin
                rx_data <= {data_shifter[6:0], sda_sync};
                rx_data_valid <= 1'b1;
              end
            end
          end
      end
  end

  // 3. Next State and Output Logic (Combinational)
  always_comb 
    begin
      // Default values
      next_state = state;
      sda_oe  = 1'b0; // Default to High-Z
      sda_out = 1'b1;

      case (state)
        S_IDLE: 
          begin
            // If a START is detected, begin shifting in the address
            if (start_det) 
              begin
                next_state = S_SHIFT_ADDR;
              end
          end

        S_SHIFT_ADDR: 
          begin
            // After 8 bits have been shifted in (on the 8th rising SCL edge)
            if (bit_cnt == 7 && scl_rising) 
              begin
                next_state = S_CHECK_ADDR;
              end
          end

        S_CHECK_ADDR: 
          begin
            // Check if the received address matches this slave's address
            // and it's a write operation (R/W bit = 0)
            if (addr_shifter[7:1] == slave_addr && addr_shifter[0] == 1'b0) 
              begin
                next_state = S_SEND_ACK;
              end 
            else 
              begin
                // Not our address, or it's a read op (unsupported).
                // Ignore the rest of the transaction until a STOP.
                next_state = S_WAIT_STOP;
              end
          end

        S_SEND_ACK: 
          begin
            // Drive SDA low for the 9th clock pulse to acknowledge
            sda_oe  = 1'b1;
            sda_out = 1'b0;
            // After the ACK bit is sent, prepare to receive a data byte
            if (scl_falling) 
              begin
                next_state = S_RECV_DATA;
              end
          end

        S_RECV_DATA: 
          begin
            // Master is sending data. We are just shifting it in.
            // After 8 bits are received (on the 8th rising SCL),
            // we need to send an ACK.
            if (bit_cnt == 7 && scl_rising) 
              begin
                next_state = S_SEND_ACK;
              end
          end

        S_WAIT_STOP: 
          begin
            // For now, we just release the bus and wait for a STOP condition.
            // The global stop_det logic in the sequential block will handle the reset to IDLE.
            sda_oe  = 1'b0;
            sda_out = 1'b1;
          end

        default: 
          begin
            next_state = S_IDLE;
          end
      endcase
    end

endmodule