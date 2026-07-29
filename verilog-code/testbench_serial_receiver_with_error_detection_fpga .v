`timescale 1ns/1ps

module uart_rx_with_error_tb;

    // Parameters
    parameter CLK_FREQ  = 50000000;
    parameter BAUD_RATE = 9600;
    parameter BIT_PERIOD = 1000000000 / BAUD_RATE; // in ns

    // Testbench signals
    reg clk;
    reg reset;
    reg rx;

    wire [7:0] data_out;
    wire data_ready;
    wire parity_error;
    wire framing_error;
    wire overrun_error;

    // Instantiate DUT
    uart_rx_with_error #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(clk),
        .reset(reset),
        .rx(rx),
        .data_out(data_out),
        .data_ready(data_ready),
        .parity_error(parity_error),
        .framing_error(framing_error),
        .overrun_error(overrun_error)
    );

    // Clock generation (50 MHz ? 20ns period)
    always #10 clk = ~clk;

    
    // Task to Send UART Frame (8E1)
   
    task send_uart_frame;
        input [7:0] data;
        input parity_error_enable;
        input framing_error_enable;

        integer i;
        reg parity_bit;

        begin
            // Compute EVEN parity
            parity_bit = ^data;

            if (parity_error_enable)
                parity_bit = ~parity_bit; // Force wrong parity

            // START bit
            rx = 0;
            #(BIT_PERIOD);

            // DATA bits (LSB first)
            for (i = 0; i < 8; i = i + 1) begin
                rx = data[i];
                #(BIT_PERIOD);
            end

            // PARITY bit
            rx = parity_bit;
            #(BIT_PERIOD);

            // STOP bit
            if (framing_error_enable)
                rx = 0;   // Force wrong stop bit
            else
                rx = 1;

            #(BIT_PERIOD);

            // Return to idle
            rx = 1;
            #(BIT_PERIOD);
        end
    endtask

    
    // Test Sequence
    
    initial begin
        clk = 0;
        reset = 1;
        rx = 1;  // Idle state

        #100;
        reset = 0;

        
        // Test 1: Valid Frame
        
        $display("Test 1: Valid Frame");
        send_uart_frame(8'hA5, 0, 0);
        #200000;

        
        // Test 2: Parity Error
        
        $display("Test 2: Parity Error");
        send_uart_frame(8'h3C, 1, 0);
        #200000;

        
        // Test 3: Framing Error
        
        $display("Test 3: Framing Error");
        send_uart_frame(8'h5A, 0, 1);
        #200000;

        
        // Test 4: Overrun Error
        
        $display("Test 4: Overrun Error");
        send_uart_frame(8'hAA, 0, 0);
        send_uart_frame(8'h55, 0, 0);  // Immediate next frame
        #200000;

        $display("Simulation Complete");
        $stop;
    end

endmodule
