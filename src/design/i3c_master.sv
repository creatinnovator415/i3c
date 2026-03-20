// -----------------------------------------------------------
// File Name: i3c_master.sv
// Module Name: i3c_master
// Function: Implement basic I3C Master operations (START, STOP, Address)
// -----------------------------------------------------------

module i3c_master (
    // System Inputs
    input logic clk,     // System Clock (e.g., 50MHz)
    input logic reset,   // Reset Signal (Active High)

    // Control Inputs
    input logic start_cmd, // Command to start an I2C transfer (Pulse signal)
    input logic [6:0] slave_addr, // 7-bit Slave Address
    input logic rw_bit,          // Read/Write Bit (0=Write, 1=Read)
    output logic ack_error,      // Goes high if slave does not ACK

    // I2C Physical I/O (Need to connect to Pad)
    inout logic SCL, // I2C Clock Line
    inout logic SDA  // I2C Data Line
  );

  // ------------------- I3C Frequency Parameters -------------------
  // Assume system clock clk = 50 MHz
  // Set I3C SDR speed to approx 12.5 MHz
  localparam SYS_CLK_FREQ  = 50_000_000; // 50 MHz
  localparam I3C_CLK_FREQ  = 12_500_000; // 12.5 MHz
  localparam I3C_CLK_COUNT = SYS_CLK_FREQ / I3C_CLK_FREQ; // 4

  // ------------------- Internal Signals & State Machine Definition -------------------
  // Internal Control Signals
  logic SCL_out; // Master output SCL signal (1=Release/High-Z, 0=Pull Low)
  logic SDA_out; // Master output SDA signal (1=Release/High-Z, 0=Pull Low)
  logic SDA_in;  // Actual read bus SDA signal
  logic sda_pp_mode; // 1 = Push-Pull, 0 = Open-Drain

  // I3C Master States
  typedef enum {
            IDLE,          // Idle state, waiting for start_cmd
            START_PULSE,   // Generate START condition
            SEND_ADDR,     // Transmit 7-bit address + R/W bit
            WAIT_ACK,      // Wait for Slave ACK/NACK
            STOP_PULSE     // Generate STOP condition
          } i3c_state_t;

  i3c_state_t state, next_state;

  logic [3:0] bit_cnt; // Bit counter (0 to 7)
  logic [3:0] next_bit_cnt;
  logic next_ack_error;

  // Clock Divider Counter (Used to generate I2C frequency)
  logic [8:0] clk_div_cnt;
  logic i2c_clk_half; // Generate half I2C clock cycle signal (Used to control SCL edge)


  // ------------------- 1. Open-Drain I/O Processing -------------------
  // I3C SCL is Push-Pull in SDR mode. SDA is Open-Drain for Address, Push-Pull for Data (Write).
  assign SCL = SCL_out; // Push-Pull for I3C SCL
  // SDA: Open-Drain (0 or Z) or Push-Pull (0 or 1)
  assign SDA = sda_pp_mode ? SDA_out : (SDA_out ? 1'bz : 1'b0);

  // Read actual signal on the bus
  assign SDA_in = SDA;


  // ------------------- 2. I3C Clock Generator -------------------
  // Internal count to generate I3C frequency (SCL)
  always @(posedge clk)
  begin
    if (reset)
      begin
        clk_div_cnt <= 0;
        i2c_clk_half <= 0;
      end
    else
      begin
        if (clk_div_cnt >= (I3C_CLK_COUNT/2 - 1))
          begin
            clk_div_cnt <= 0;
            i2c_clk_half <= ~i2c_clk_half; // Toggle, generate SCL cycle
          end
        else
          begin
            clk_div_cnt <= clk_div_cnt + 1;
          end
      end
  end

  // SCL Output Logic
  // SCL stays high (released) during IDLE/STOP states
  assign SCL_out = (state == IDLE || state == STOP_PULSE) ? 1'b1 : i2c_clk_half;


  // ------------------- 3. State Machine & Output Logic -------------------

  // State Register Update (Sequential Logic)
  always @(posedge clk)
  begin
    if (reset)
      begin
        state <= IDLE;
        bit_cnt <= 0;
        ack_error <= 1'b0;
      end
    else
      begin
        state <= next_state;
        bit_cnt <= next_bit_cnt;
        ack_error <= next_ack_error;
      end
  end

  // Output Logic & Next State Calculation (Combinational Logic)
  always_comb
  begin
    next_state = state;
    next_bit_cnt = bit_cnt;
    SDA_out = 1'b1; // Default release SDA bus (Keep High)
    sda_pp_mode = 1'b0; // Default Open-Drain
    next_ack_error = ack_error; // By default, keep the current error status

    case (state)
      IDLE:
        begin
          if (start_cmd)
            begin
              next_state = START_PULSE;
              next_ack_error = 1'b0; // Clear error on a new transaction
            end
        end

      // Generate START condition: When SCL=1, SDA changes from 1 to 0
      START_PULSE:
        begin
          if (i2c_clk_half)
            begin
              // SCL High: Pull SDA Low (START)
              SDA_out = 1'b0;
            end
          else
            begin
              // SCL Low: Enter next state
              next_state = SEND_ADDR;
              next_bit_cnt = 0; // Reset bit counter
            end
        end

      // Transmit 8 bits (Address + R/W)
      SEND_ADDR:
        begin
          // Data on SDA must be stable when SCL is high.
          // We change data when SCL is low, so we set the output based on the current bit_cnt.
          // bit_cnt is updated only when SCL is low, so SDA is stable during SCL high.
          if (bit_cnt < 7)
            begin
              // Transmit 7-bit address (Starting from MSB)
              SDA_out = slave_addr[6 - bit_cnt];
            end
          else
            begin
              // Transmit R/W bit
              SDA_out = rw_bit;
            end

          // On the falling edge of SCL, advance to the next bit or state
          if (!i2c_clk_half)
            begin
              if (bit_cnt == 7) 
                begin
                  next_state = WAIT_ACK;
                end 
              else 
                begin
                  next_bit_cnt = bit_cnt + 1;
                end
            end
        end

      // Wait for Slave ACK/NACK
      WAIT_ACK:
        begin
          // Master releases SDA (SDA_out = 1'b1) so the slave can drive it low for ACK.
          // The slave must pull SDA low before SCL goes high and hold it until SCL goes low again.
          // Master samples SDA when SCL is high. Here we check on the falling edge of SCL.
          // NOTE: In a real ASIC, you would sample SDA_in into a flip-flop during the SCL high phase
          // and check the flop's value here to avoid race conditions.
          if (!i2c_clk_half)
            begin
              // SCL Low, Master prepares next action
              if (SDA_in == 1'b1) 
                begin // '1' means NACK (Not Acknowledged)
                  next_ack_error = 1'b1;
                end
              next_state = STOP_PULSE;
            end
        end

      // Generate STOP condition: When SCL=1, SDA changes from 0 to 1
      STOP_PULSE:
        begin
          if (i2c_clk_half)
            begin
              SDA_out = 1'b1; // SCL High, Release SDA (STOP Complete)
              next_state = IDLE;
            end
          else
            begin
              SDA_out = 1'b0; // SCL Low, Pull SDA Low
            end
        end

      default:
        next_state = IDLE;
    endcase
  end

endmodule
