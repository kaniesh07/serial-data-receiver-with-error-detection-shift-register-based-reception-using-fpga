//  top_uart_test.v
//  Top-level for Intel MAX 10 FPGA  –  Terasic DE10-Lite (10M50DAF484C7G)
//
//  
//    Board Controls                                                     
//     KEY[0]   (active-LOW) → reset                                    
//     KEY[1]   (active-LOW) → run selected test  (edge-detected)       
//     SW[1:0]  → test select  00=T1  01=T2  10=T3  11=T4               
//  
//    LED Indicators  (active-HIGH on DE10-Lite)                        
//     LEDR[0]  → data_ready   (data received without error)            
//     LEDR[1]  → parity_error                                          
//     LEDR[2]  → framing_error                                         
//     LEDR[3]  → overrun_error                                         
//     LEDR[9]  → TX active  (test generator running)                   
//  
//   7-Segment Displays  (active-LOW, common-anode)                    
//     HEX0  → lower nibble of received data_out                        
//     HEX1  → upper nibble of received data_out                        
//     HEX3  → selected test number  (1 – 4)                           
//     HEX5  → 'U' (UART indicator, always on)                         
//  
//
//  Test  SW[1:0]  Expected result
//  ────  ───────  ─────────────────────────────────────────────────────
//   1     00      LEDR[0]=1  data=A5  no error LEDs
//   2     01      LEDR[1]=1  (parity_error)
//   3     10      LEDR[2]=1  (framing_error)
//   4     11      LEDR[3]=1  (overrun_error)  data shows 0xAA

module top_uart_test (
    input  wire       MAX10_CLK1_50,    // 50 MHz oscillator  PIN_P11
    input  wire [1:0] KEY,              // Push-buttons, active-LOW
    input  wire [1:0] SW,              // Slide switches
    output wire [9:0] LEDR,            // Red LEDs, active-HIGH
    output wire [6:0] HEX0,            // 7-seg digits (active-LOW)
    output wire [6:0] HEX1,
    output wire [6:0] HEX2,
    output wire [6:0] HEX3,
    output wire [6:0] HEX4,
    output wire [6:0] HEX5
);

    
    //  Clock & Reset
    
    wire clk   = MAX10_CLK1_50;
    wire reset = ~KEY[0];               // KEY[0] active-LOW → invert

    
    //  KEY[1] falling-edge detector  (button press → single-cycle run pulse)
    
    reg  key1_r, key1_rr;
    wire run_pulse;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            key1_r  <= 1'b1;
            key1_rr <= 1'b1;
        end else begin
            key1_r  <= KEY[1];
            key1_rr <= key1_r;
        end
    end

    assign run_pulse = key1_rr & ~key1_r;  // high for one clock on falling edge

    
    //  Inter-module wires
    
    wire       tx_serial;       // test_gen → uart_rx
    wire [7:0] data_out;
    wire       data_ready;
    wire       parity_error;
    wire       framing_error;
    wire       overrun_error;
    wire       gen_running;

    
    //  UART Test Generator
    
    uart_test_gen #(
        .CLK_FREQ  (50_000_000),
        .BAUD_RATE (9600)
    ) u_gen (
        .clk      (clk),
        .reset    (reset),
        .test_sel (SW[1:0]),
        .run      (run_pulse),
        .tx       (tx_serial)
    );

    // We expose "generator running" by monitoring tx going low (start bit)
    // Simple indicator: gen_running = (tx_serial == 0)
    assign gen_running = ~tx_serial;

    
    //  UART Receiver with Error Detection
    
    uart_rx_with_error #(
        .CLK_FREQ  (50_000_000),
        .BAUD_RATE (9600)
    ) u_rx (
        .clk          (clk),
        .reset        (reset),
        .rx           (tx_serial),      // loopback: generator → receiver
        .data_out     (data_out),
        .data_ready   (data_ready),
        .parity_error (parity_error),
        .framing_error(framing_error),
        .overrun_error(overrun_error)
    );

    
    //  LED Assignments
    
    assign LEDR[0] = data_ready;
    assign LEDR[1] = parity_error;
    assign LEDR[2] = framing_error;
    assign LEDR[3] = overrun_error;
    assign LEDR[4] = 1'b0;
    assign LEDR[5] = 1'b0;
    assign LEDR[6] = 1'b0;
    assign LEDR[7] = 1'b0;
    assign LEDR[8] = 1'b0;
    assign LEDR[9] = gen_running;       // shows TX activity

    
    //  7-Segment Decoders
    
    // HEX0: lower nibble of received data
    hex_to_7seg u_seg0 (
        .hex_in  (data_ready ? data_out[3:0] : 4'hF),
        .seg_out (HEX0)
    );

    // HEX1: upper nibble of received data
    hex_to_7seg u_seg1 (
        .hex_in  (data_ready ? data_out[7:4] : 4'hF),
        .seg_out (HEX1)
    );

    // HEX2: blank
    assign HEX2 = 7'b111_1111;

    // HEX3: selected test number  (1–4)
    hex_to_7seg u_seg3 (
        .hex_in  ({2'b00, SW[1:0]} + 4'd1),    // 00→1, 01→2, 10→3, 11→4
        .seg_out (HEX3)
    );

    // HEX4: blank
    assign HEX4 = 7'b111_1111;

    // HEX5: letter 'U'  (constant UART indicator)
    // U = segments e,d,c,b,a on → {g,f,e,d,c,b,a} = 0b1000001 = 7'h41
    assign HEX5 = 7'b100_0001;

endmodule
