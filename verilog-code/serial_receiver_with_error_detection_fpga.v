module uart_rx_with_error #(
    parameter CLK_FREQ  = 50000000,
    parameter BAUD_RATE = 9600
)(
    input  wire clk,
    input  wire reset,
    input  wire rx,

    output reg  [7:0] data_out,
    output reg  data_ready,

    output reg  parity_error,
    output reg  framing_error,
    output reg  overrun_error
);

    
    // Baud Rate Generator
   
    localparam BAUD_DIV = CLK_FREQ / BAUD_RATE;

    reg [15:0] baud_cnt = 0;
    reg baud_tick = 0;

    always @(posedge clk) begin
        if (reset) begin
            baud_cnt  <= 0;
            baud_tick <= 0;
        end
        else if (baud_cnt == BAUD_DIV - 1) begin
            baud_cnt  <= 0;
            baud_tick <= 1;
        end
        else begin
            baud_cnt  <= baud_cnt + 1;
            baud_tick <= 0;
        end
    end

    
    // Input Synchronizer
    
    reg rx_sync1, rx_sync2;

    always @(posedge clk) begin
        rx_sync1 <= rx;
        rx_sync2 <= rx_sync1;
    end

    
    // FSM States
    
    localparam IDLE   = 3'b000;
    localparam START  = 3'b001;
    localparam DATA   = 3'b010;
    localparam PARITY = 3'b011;
    localparam STOP   = 3'b100;
    localparam DONE   = 3'b101;

    reg [2:0] state = IDLE;

    reg [7:0] shift_reg = 0;
    reg [3:0] bit_count = 0;
    reg       rx_parity_bit;

    
    // UART Receiver FSM
    
    always @(posedge clk) begin
        if (reset) begin
            state         <= IDLE;
            shift_reg     <= 0;
            bit_count     <= 0;
            data_out      <= 0;
            data_ready    <= 0;
            parity_error  <= 0;
            framing_error <= 0;
            overrun_error <= 0;
        end
        else begin
            case(state)

                
                IDLE:
                
                begin
                    data_ready    <= 0;
                    parity_error  <= 0;
                    framing_error <= 0;

                    if (rx_sync2 == 0) begin
                        state <= START;
                    end
                end

                
                START:
                
                begin
                    if (baud_tick) begin
                        bit_count <= 0;
                        state <= DATA;
                    end
                end

                
                DATA:
                
                begin
                    if (baud_tick) begin
                        shift_reg <= {rx_sync2, shift_reg[7:1]};
                        bit_count <= bit_count + 1;

                        if (bit_count == 7)
                            state <= PARITY;
                    end
                end

                
                PARITY:
               
                begin
                    if (baud_tick) begin
                        rx_parity_bit <= rx_sync2;
                        state <= STOP;
                    end
                end

                
                STOP:
                
                begin
                    if (baud_tick) begin

                        // Parity Check (Even Parity)
                        if (^shift_reg != rx_parity_bit)
                            parity_error <= 1;

                        // Stop Bit Check
                        if (rx_sync2 != 1'b1)
                            framing_error <= 1;

                        state <= DONE;
                    end
                end

                
                DONE:
                
                begin
                    if (data_ready == 1)
                        overrun_error <= 1;

                    data_out   <= shift_reg;
                    data_ready <= 1;
                    state      <= IDLE;
                end

                default: state <= IDLE;

            endcase
        end
    end

endmodule
