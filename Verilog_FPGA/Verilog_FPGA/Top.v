module top(
    input  wire       clk,        // 50 MHz
    input  wire       rst_btn,    // active-high reset
    input  wire       uart_rx,    // from ESP32 TX
    output wire       uart_tx,    // to ESP32 RX
    output reg  [7:0] leds
);
wire rst = rst_btn;
    wire [7:0] rx_byte;
    wire       rx_valid;

    // ---- UART Receiver ----
    uart_rx #(
        .CLK_FREQ (50_000_000),
        .BAUD_RATE(921600)
    ) u_rx (
.clk       (clk),
        .rst       (rst),
        .rx        (uart_rx),
        .data_out  (rx_byte),
        .data_valid(rx_valid)
    );

    // ---- Simple TX echo driver ----
    // When a byte is received, latch it into a shift register and send it back.
    // 1 start bit + 8 data bits + 1 stop bit = 10 bit times.
    reg [9:0] tx_shift = 10'h3FF;   // idle high
    reg [3:0] tx_bit   = 4'd0;
    reg       tx_busy  = 1'b0;
localparam integer BAUD_DIV = 50_000_000 / 921600; // 54
    reg [15:0] tx_cnt = 0;

    assign uart_tx = tx_shift[0];

    always @(posedge clk) begin
        if (rst) begin
            tx_shift <= 10'h3FF;
            tx_bit   <= 4'd0;
            tx_busy  <= 1'b0;
            tx_cnt   <= 0;
        end else begin
if (!tx_busy && rx_valid) begin
                // Load: stop(1) | data[7:0] | start(0)
                tx_shift <= {1'b1, rx_byte, 1'b0};
                tx_bit   <= 4'd0;
                tx_busy  <= 1'b1;
                tx_cnt   <= 0;
            end else if (tx_busy) begin
                if (tx_cnt == BAUD_DIV - 1) begin
                    tx_cnt   <= 0;
tx_shift <= {1'b1, tx_shift[9:1]};
                    tx_bit   <= tx_bit + 1'b1;
                    if (tx_bit == 4'd9)
                        tx_busy <= 1'b0;
                end else begin
                    tx_cnt <= tx_cnt + 1'b1;
                end
            end
        end
    end

    // ---- Frame capture logic ----
localparam HEADER_0 = 8'hAA;
    localparam HEADER_1 = 8'h55;
    localparam HEADER_2 = 8'hAA;
    localparam HEADER_3 = 8'h55;

    reg [1:0]  header_idx   = 2'd0;
    reg        frame_active = 1'b0;
    reg [18:0] pixel_count  = 19'd0;

    reg [15:0] pixel_buffer [0:15];
    reg [3:0]  buffer_idx   = 4'd0;
    reg        byte_hi      = 1'b0;   // 0 = expect high byte, 1 = expect low byte

always @(posedge clk) begin
        if (rst) begin
            header_idx   <= 2'd0;
            frame_active <= 1'b0;
            pixel_count  <= 19'd0;
            buffer_idx   <= 4'd0;
            byte_hi      <= 1'b0;
            leds         <= 8'h00;
        end else if (rx_valid) begin
            if (!frame_active) begin
case (header_idx)
                    2'd0: header_idx <= (rx_byte == HEADER_0) ? 2'd1 : 2'd0;
                    2'd1: header_idx <= (rx_byte == HEADER_1) ? 2'd2 : 2'd0;
                    2'd2: header_idx <= (rx_byte == HEADER_2) ? 2'd3 : 2'd0;
                    2'd3: begin
                        if (rx_byte == HEADER_3) begin
								frame_active <= 1'b1;
                            pixel_count  <= 19'd0;
                            buffer_idx   <= 4'd0;
                            byte_hi      <= 1'b0;
                            leds         <= 8'h01;
                        end
                        header_idx <= 2'd0;
 end
                endcase
            end else begin
                // Assemble 16-bit RGB565 pixels
                if (!byte_hi) begin
                    if (buffer_idx < 4'd16)
                        pixel_buffer[buffer_idx][15:8] <= rx_byte;
                    byte_hi <= 1'b1;
                end else begin
if (buffer_idx < 4'd16) begin
                        pixel_buffer[buffer_idx][7:0] <= rx_byte;
                        buffer_idx <= buffer_idx + 1'b1;
                    end
                    byte_hi <= 1'b0;
                end
pixel_count <= pixel_count + 1'b1;

                // QVGA = 320*240*2 = 153,600 bytes
                if (pixel_count == 19'd153599) begin
                    frame_active <= 1'b0;
                    leds         <= 8'hFF;
                end
            end
        end
    end

endmodule