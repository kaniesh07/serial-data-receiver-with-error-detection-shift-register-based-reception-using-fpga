//  uart_test_gen.v
//  Generates pre-defined UART test frames for the 4 test cases in the table.
//
//  Frame encoding stored in frame_data[N:0], sent LSB-first:
//    [0]     = start bit (always 0)
//    [1..8]  = D0..D7  (LSB-first data)
//    [9]     = parity bit
//    [10]    = stop bit
//
//  Test 1 : 0xA5  – correct parity=0, stop=1  → no errors
//  Test 2 : 0x3C  – injected parity=1(wrong)  → parity_error
//  Test 3 : 0x5A  – stop forced LOW            → framing_error
//  Test 4 : 0xAA then 0x55 back-to-back        → overrun_error

module uart_test_gen #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 9600
)(
    input  wire       clk,
    input  wire       reset,    // active-HIGH
    input  wire [1:0] test_sel, // 00=T1, 01=T2, 10=T3, 11=T4
    input  wire       run,      // single-cycle pulse → start transmission
    output reg        tx        // serial output  (idle HIGH)
);

    localparam BAUD_DIV = CLK_FREQ / BAUD_RATE;   // 5208

    
    //  Pre-computed bit sequences
    //  Frame[bit 10 .. bit 0] written MSB-left so frame_data[0] = start bit.
    //
    //  0xA5 = 10100101b  d0..d7 = 1,0,1,0,0,1,0,1  even-parity = 0
    //    T1: {stop=1, par=0, d7=1,d6=0,d5=1,d4=0,d3=0,d2=1,d1=0,d0=1, start=0}
    //        = 11'b10101001010
    //
    //  0x3C = 00111100b  d0..d7 = 0,0,1,1,1,1,0,0  even-parity = 0 → inject 1
    //    T2: {stop=1, par=1(wrong), d7=0,d6=0,d5=1,d4=1,d3=1,d2=1,d1=0,d0=0, start=0}
    //        = 11'b11001111000
    //
    //  0x5A = 01011010b  d0..d7 = 0,1,0,1,1,0,1,0  even-parity = 0  stop→0
    //    T3: {stop=0(forced), par=0, d7=0,d6=1,d5=0,d4=1,d3=1,d2=0,d1=1,d0=0, start=0}
    //        = 11'b00010110100
    //
    //  0xAA = 10101010b  d0..d7 = 0,1,0,1,0,1,0,1  parity=0  stop=1
    //    F1: 11'b10101010100
    //  0x55 = 01010101b  d0..d7 = 1,0,1,0,1,0,1,0  parity=0  stop=1
    //    F2: 11'b10010101010
    //  T4 = {F2, F1} (22 bits), F1 sent first via frame_data[10:0]
    

    reg [21:0] frame_data;
    reg [4:0]  total_bits;
    reg [4:0]  bit_idx;
    reg [15:0] baud_cnt;
    reg        running;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            running    <= 1'b0;
            tx         <= 1'b1;         // idle HIGH
            bit_idx    <= 5'd0;
            baud_cnt   <= 16'd0;
            frame_data <= 22'd0;
            total_bits <= 5'd0;

        end else if (!running && run) begin
           
            //  Load the requested frame and start transmitting immediately.
            //  tx is set to frame_data[0] = start bit = 0 right away.
            
            running  <= 1'b1;
            bit_idx  <= 5'd0;
            baud_cnt <= 16'd0;
            tx       <= 1'b0;           // start bit (always 0)

            case (test_sel)
                2'b00: begin            // Test 1: 0xA5 – no errors
                    frame_data <= {11'd0,           11'b10101001010};
                    total_bits <= 5'd11;
                end
                2'b01: begin            // Test 2: 0x3C – wrong parity
                    frame_data <= {11'd0,           11'b11001111000};
                    total_bits <= 5'd11;
                end
                2'b10: begin            // Test 3: 0x5A – stop bit forced LOW
                    frame_data <= {11'd0,           11'b00010110100};
                    total_bits <= 5'd11;
                end
                2'b11: begin            // Test 4: 0xAA then 0x55 back-to-back
                    frame_data <= {11'b10010101010, 11'b10101010100};
                    total_bits <= 5'd22;
                end
            endcase

        end else if (running) begin
            
            //  Count one baud period per bit.
            
            if (baud_cnt == BAUD_DIV - 1) begin
                baud_cnt <= 16'd0;
                if (bit_idx == total_bits - 1) begin
                    // All bits sent → return to idle
                    running <= 1'b0;
                    tx      <= 1'b1;
                end else begin
                    bit_idx <= bit_idx + 5'd1;
                    tx      <= frame_data[bit_idx + 5'd1];   // next bit
                end
            end else begin
                baud_cnt <= baud_cnt + 16'd1;
            end

        end else begin
            tx <= 1'b1;     // idle
        end
    end

endmodule
