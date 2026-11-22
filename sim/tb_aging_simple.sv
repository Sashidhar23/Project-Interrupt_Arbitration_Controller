`timescale 1ns/1ps

module tb_aging_simple;

    reg clk = 0;
    always #5 clk = ~clk;          // 100 MHz

    reg rst = 1;
    reg aging_en = 0;
    reg [1:0] req  = 2'b00;
    reg [1:0] done = 2'b00;

    wire [1:0] grant;
    wire [8:0] effective_priority0;
    wire [8:0] effective_priority1;

    // Same arbiter used in the actual project.
    arbiter dut (
        .clk(clk),
        .rst(rst),
        .req(req),
        .done(done),
        .grant(grant),

        .aging_en(aging_en),
        .age_thresh(16'd2),        // Short threshold for clear waveform
        .base_prio0(4'd3),         // Channel 0: higher fixed priority
        .base_prio1(4'd1),         // Channel 1: lower fixed priority

        .eff_prio0(effective_priority0),
        .eff_prio1(effective_priority1)
    );

    // Run three transactions with identical requests and service times.
    task run_phase(input enable_aging);
        integer transaction;
        begin
            rst      = 1;
            req      = 2'b00;
            done     = 2'b00;
            aging_en = enable_aging;

            repeat (2) @(negedge clk);
            rst = 0;
            req = 2'b11;          // Both channels continuously need service

            for (transaction = 0; transaction < 3;
                 transaction = transaction + 1) begin

                wait (grant != 2'b00);

                // Check the key decisions.
                if (!enable_aging && grant != 2'b01)
                    $fatal(1, "Fixed priority should select channel 0");

                if (enable_aging && transaction == 1 &&
                    grant != 2'b10)
                    $fatal(1, "Aging should select channel 1 here");

                // Finish the selected transaction after six clocks.
                // Grant must remain held until this completion.
                repeat (6) @(negedge clk);
                done = grant;

                @(negedge clk);
                done = 2'b00;
            end

            req = 2'b00;
            repeat (2) @(negedge clk);
        end
    endtask

    initial begin
        run_phase(1'b0);          // LEFT HALF: fixed priority
        run_phase(1'b1);          // RIGHT HALF: effective priority
        $display("PASS: fixed-priority and aging demonstrations");
        $finish;
    end

    initial begin
        #2000;
        $fatal(1, "Simulation timeout");
    end

endmodule
