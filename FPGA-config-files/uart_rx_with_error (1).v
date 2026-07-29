//  uart_rx_with_error.v  (v2 – flags held until start of next frame)
 
module uart_rx_with_error #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 9600
)(
    input  wire       clk,
    input  wire       reset,
    input  wire       rx,
    output reg  [7:0] data_out,
    output reg        data_ready,
    output reg        parity_error,
    output reg        framing_error,
    output reg        overrun_error
);

    localparam BAUD_DIV = CLK_FREQ / BAUD_RATE;

    // Baud tick 
    reg [15:0] baud_cnt;
    reg        baud_tick;
    always @(posedge clk or posedge reset) begin
        if (reset)                            { baud_cnt, baud_tick } <= 0;
        else if (baud_cnt == BAUD_DIV - 1)   { baud_cnt, baud_tick } <= { 16'd0, 1'b1 };
        else                                  { baud_cnt, baud_tick } <= { baud_cnt + 16'd1, 1'b0 };
    end

    // 2-FF synchroniser 
    reg rx_sync1, rx_sync2;
    always @(posedge clk or posedge reset) begin
        if (reset) { rx_sync1, rx_sync2 } <= 2'b11;
        else       { rx_sync2, rx_sync1 } <= { rx_sync1, rx };
    end

    // FSM 
    localparam IDLE=3'd0, START=3'd1, DATA=3'd2,
               PARITY=3'd3, STOP=3'd4, DONE=3'd5;

    reg [2:0] state;
    reg [7:0] shift_reg;
    reg [3:0] bit_count;
    reg       rx_parity_bit;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= IDLE;  shift_reg <= 0;  bit_count <= 0;
            data_out <= 0;  data_ready <= 0;
            parity_error <= 0;  framing_error <= 0;  overrun_error <= 0;
        end else begin
            case (state)

                IDLE: begin
                    // ── clear flags when next frame starts ───────────────
                    if (rx_sync2 == 1'b0) begin
                        overrun_error <= data_ready;   // new frame before read
                        data_ready    <= 1'b0;
                        parity_error  <= 1'b0;         // clear old flags here
                        framing_error <= 1'b0;
                        state         <= START;
                    end
                end

                START: begin
                    if (baud_tick) begin  bit_count <= 0;  state <= DATA;  end
                end

                DATA: begin
                    if (baud_tick) begin
                        shift_reg <= { rx_sync2, shift_reg[7:1] };
                        bit_count <= bit_count + 1;
                        if (bit_count == 7)  state <= PARITY;
                    end
                end

                PARITY: begin
                    if (baud_tick) begin
                        rx_parity_bit <= rx_sync2;
                        state <= STOP;
                    end
                end

                STOP: begin
                    if (baud_tick) begin
                        // set error flags – they STAY set until the next frame
                        if (^shift_reg != rx_parity_bit)  parity_error  <= 1'b1;
                        if (rx_sync2 != 1'b1)             framing_error <= 1'b1;
                        state <= DONE;
                    end
                end

                DONE: begin
                    data_out   <= shift_reg;
                    data_ready <= 1'b1;
                    state      <= IDLE;
                    // ── do NOT clear parity/framing here ─────────────────
                    // They stay asserted alongside data_ready so the host
                    // can read them together.
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
