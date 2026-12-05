`timescale 1ns/1ps

module tb_stopwatch_mm_ss;

    reg        clk;
    reg        rst;
    reg        start_stop;
    reg        lap;
    wire       running;
    wire       lap_mode;
    wire [3:0] min_tens;
    wire [3:0] min_ones;
    wire [3:0] sec_tens;
    wire [3:0] sec_ones;
    wire [3:0] an;
    wire [6:0] seg;

    stopwatch_mm_ss #(
        .CLK_DIV_MAX(4),   // 1 tick every 4 clock cycles for fast simulation
        .SCAN_DIV_MAX(2)   // Advance 7-segment scan every 2 clock cycles
    ) dut (
        .clk(clk),
        .rst(rst),
        .start_stop(start_stop),
        .lap(lap),
        .running(running),
        .lap_mode(lap_mode),
        .min_tens(min_tens),
        .min_ones(min_ones),
        .sec_tens(sec_tens),
        .sec_ones(sec_ones),
        .an(an),
        .seg(seg)
    );

    // 10 ns clock period (100 MHz)
    always #5 clk = ~clk;

    task pulse_start_stop;
        begin
            @(negedge clk);
            start_stop = 1'b1;
            @(negedge clk);
            start_stop = 1'b0;
        end
    endtask

    task pulse_lap;
        begin
            @(negedge clk);
            lap = 1'b1;
            @(negedge clk);
            lap = 1'b0;
        end
    endtask

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        start_stop = 1'b0;
        lap = 1'b0;

        $monitor("t=%0t | run=%b lap=%b | %0d%0d:%0d%0d | an=%b seg=%b",
                 $time, running, lap_mode, min_tens, min_ones, sec_tens, sec_ones, an, seg);

        // Release reset
        repeat (2) @(posedge clk);
        @(negedge clk) rst = 1'b0;

        // Start counting and advance ~12 seconds (3 mod-10 sec_ones rollovers)
        pulse_start_stop();
        repeat (48) @(posedge clk);

        // Trigger lap hold while internal counter keeps running
        pulse_lap();
        repeat (24) @(posedge clk);

        // Release lap hold to return to live display
        pulse_lap();
        repeat (16) @(posedge clk);

        // Pause stopwatch
        pulse_start_stop();
        repeat (12) @(posedge clk);

        // Reset stopwatch to 00:00
        @(negedge clk) rst = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk) rst = 1'b0;
        repeat (6) @(posedge clk);

        $finish;
    end

endmodule
