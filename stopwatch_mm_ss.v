module stopwatch_mm_ss #(
    parameter integer CLK_DIV_MAX  = 50_000_000, // Cycles per 1-second tick (set smaller in sim)
    parameter integer SCAN_DIV_MAX = 50_000      // Cycles per 7-segment digit scan step
)(
    input  wire       clk,
    input  wire       rst,        // Synchronous reset (active high)
    input  wire       start_stop, // Pulse/strobe to toggle running vs paused
    input  wire       lap,        // Pulse/strobe to toggle lap-hold vs live display
    output reg        running,    // 1 = counting, 0 = paused
    output reg        lap_mode,   // 1 = display frozen at lap time, 0 = live time
    output reg  [3:0] min_tens,   // Minutes tens  (0..5)
    output reg  [3:0] min_ones,   // Minutes ones  (0..9)
    output reg  [3:0] sec_tens,   // Seconds tens  (0..5)
    output reg  [3:0] sec_ones,   // Seconds ones  (0..9)
    output reg  [3:0] an,         // Active-low digit anodes (an[0]=sec_ones .. an[3]=min_tens)
    output reg  [6:0] seg         // Active-low 7-segment outputs {g,f,e,d,c,b,a}
);

    reg [31:0] clk_cnt;
    reg [31:0] scan_cnt;
    reg [1:0]  scan_idx;

    reg [3:0] disp_min_tens;
    reg [3:0] disp_min_ones;
    reg [3:0] disp_sec_tens;
    reg [3:0] disp_sec_ones;
    reg [3:0] active_bcd;

    wire sec_tick = (clk_cnt == (CLK_DIV_MAX - 1));

    // Control flags: start/stop toggle and lap toggle
    always @(posedge clk) begin
        if (rst) begin
            running  <= 1'b0;
            lap_mode <= 1'b0;
        end else begin
            if (start_stop)
                running <= ~running;
            if (lap)
                lap_mode <= ~lap_mode;
        end
    end

    // 1-second tick prescaler (runs only when 'running' is asserted)
    always @(posedge clk) begin
        if (rst) begin
            clk_cnt <= 32'd0;
        end else if (running) begin
            if (sec_tick)
                clk_cnt <= 32'd0;
            else
                clk_cnt <= clk_cnt + 32'd1;
        end else begin
            clk_cnt <= 32'd0;
        end
    end

    // Chained modulo counters: mod-10 -> mod-6 -> mod-10 -> mod-6
    always @(posedge clk) begin
        if (rst) begin
            sec_ones <= 4'd0;
            sec_tens <= 4'd0;
            min_ones <= 4'd0;
            min_tens <= 4'd0;
        end else if (running && sec_tick) begin
            if (sec_ones == 4'd9) begin
                sec_ones <= 4'd0;
                if (sec_tens == 4'd5) begin
                    sec_tens <= 4'd0;
                    if (min_ones == 4'd9) begin
                        min_ones <= 4'd0;
                        if (min_tens == 4'd5)
                            min_tens <= 4'd0; // Wrap 59:59 -> 00:00
                        else
                            min_tens <= min_tens + 4'd1;
                    end else begin
                        min_ones <= min_ones + 4'd1;
                    end
                end else begin
                    sec_tens <= sec_tens + 4'd1;
                end
            end else begin
                sec_ones <= sec_ones + 4'd1;
            end
        end
    end

    // Latch lap snapshot when entering lap_mode; otherwise track live counters
    always @(posedge clk) begin
        if (rst) begin
            disp_min_tens <= 4'd0;
            disp_min_ones <= 4'd0;
            disp_sec_tens <= 4'd0;
            disp_sec_ones <= 4'd0;
        end else if (!lap_mode) begin
            disp_min_tens <= min_tens;
            disp_min_ones <= min_ones;
            disp_sec_tens <= sec_tens;
            disp_sec_ones <= sec_ones;
        end
    end

    // Multiplexed display scan counter
    always @(posedge clk) begin
        if (rst) begin
            scan_cnt <= 32'd0;
            scan_idx <= 2'd0;
        end else if (scan_cnt == (SCAN_DIV_MAX - 1)) begin
            scan_cnt <= 32'd0;
            scan_idx <= scan_idx + 2'd1;
        end else begin
            scan_cnt <= scan_cnt + 32'd1;
        end
    end

    // Digit select (active-low anodes) and BCD mux
    always @(*) begin
        an         = 4'b1111;
        active_bcd = 4'd0;

        case (scan_idx)
            2'd0: begin
                an         = 4'b1110; // Digit 0: seconds ones
                active_bcd = disp_sec_ones;
            end
            2'd1: begin
                an         = 4'b1101; // Digit 1: seconds tens
                active_bcd = disp_sec_tens;
            end
            2'd2: begin
                an         = 4'b1011; // Digit 2: minutes ones
                active_bcd = disp_min_ones;
            end
            2'd3: begin
                an         = 4'b0111; // Digit 3: minutes tens
                active_bcd = disp_min_tens;
            end
            default: begin
                an         = 4'b1111;
                active_bcd = 4'd0;
            end
        endcase
    end

    // 7-segment decoder (active-low segments: {g,f,e,d,c,b,a})
    always @(*) begin
        case (active_bcd)
            4'd0:    seg = 7'b1000000;
            4'd1:    seg = 7'b1111001;
            4'd2:    seg = 7'b0100100;
            4'd3:    seg = 7'b0110000;
            4'd4:    seg = 7'b0011001;
            4'd5:    seg = 7'b0010010;
            4'd6:    seg = 7'b0000010;
            4'd7:    seg = 7'b1111000;
            4'd8:    seg = 7'b0000000;
            4'd9:    seg = 7'b0010000;
            default: seg = 7'b1111111; // Blank
        endcase
    end

endmodule
