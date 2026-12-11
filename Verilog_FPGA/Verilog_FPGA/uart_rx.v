module uart_rx #(
    parameter CLK_FREQ  = 50_000_000,
    parameter BAUD_RATE = 921600
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] data_out,
    output reg        data_valid
);
// 16x oversampling tick
    localparam integer BAUD_DIV = CLK_FREQ / (BAUD_RATE * 16);
    reg [15:0] baud_cnt = 0;
    reg        baud_tick = 0;

    always @(posedge clk) begin
        if (rst) begin
            baud_cnt  <= 0;
            baud_tick <= 0;
        end else if (baud_cnt == BAUD_DIV - 1) begin
            baud_cnt  <= 0;
            baud_tick <= 1;
        end else begin
baud_cnt  <= baud_cnt + 1;
            baud_tick <= 0;
        end
    end

    // FSM
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    reg [1:0] state = IDLE;
    reg [2:0] bit_idx = 0;
    reg [3:0] sample_cnt = 0;
	 always @(posedge clk) begin
        if (rst) begin
            state      <= IDLE;
            data_valid <= 0;
            data_out   <= 8'h00;
            bit_idx    <= 0;
            sample_cnt <= 0;
        end else begin
            data_valid <= 1'b0;
 case (state)
                IDLE: begin
                    if (rx == 1'b0) begin
                        state      <= START;
                        sample_cnt <= 4'd0;
                    end
                end

                START: begin
                    if (baud_tick) begin
						   if (sample_cnt == 4'd7) begin
                            // Mid-bit check of start bit
                            if (rx == 1'b0) begin
                                state      <= DATA;
                                bit_idx    <= 3'd0;
                                sample_cnt <= 4'd0;
                            end else begin
                                state <= IDLE;  // false start
                            end
end else begin
                            sample_cnt <= sample_cnt + 1'b1;
                        end
                    end
                end

                DATA: begin
                    if (baud_tick) begin
                        if (sample_cnt == 4'd15) begin
                            data_out[bit_idx] <= rx;
                            sample_cnt        <= 4'd0;
if (bit_idx == 3'd7)
                                state <= STOP;
                            else
                                bit_idx <= bit_idx + 1'b1;
                        end else begin
                            sample_cnt <= sample_cnt + 1'b1;
                        end
                    end
                end
STOP: begin
                    if (baud_tick) begin
                        data_valid <= 1'b1;
                        state      <= IDLE;
                    end
                end
            endcase
        end
    end

endmodule