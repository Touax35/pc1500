`timescale 1ns/1ps
module tb_upd1990;
  localparam int HZ = 16384;               // small clock so 1 s = 16384 cycles
  reg clk = 0, reset_n = 0, data_in = 0, clk_in = 0, stb_in = 0;
  reg [2:0] cmd_in = 0;
  wire data_out, tp_out;
  integer errors = 0;
  integer i, n, last;
  integer t_half;
  reg [39:0] want;
  time t_rel;
  integer elapsed_s;

  upd1990 #(.CLOCK_SPEED_HZ(HZ)) dut (
    .clk(clk), .reset_n(reset_n), .data_in(data_in), .clk_in(clk_in),
    .stb_in(stb_in), .cmd_in(cmd_in), .data_out(data_out), .tp_out(tp_out));

  always #5 clk = ~clk;

  task automatic check(input bit ok, input string msg);
    if (!ok) begin errors++; $display("FAIL: %s", msg); end
    else $display("ok:   %s", msg);
  endtask

  task automatic cycles(input integer c);
    repeat (c) @(posedge clk);
  endtask

  // One serial bit: present data, raise CLK for a few cycles, lower it.
  task automatic serial_bit(input bit b);
    data_in = b; cycles(2);
    clk_in = 1; cycles(3);
    clk_in = 0; cycles(2);
  endtask

  task automatic strobe(input [2:0] c);
    cmd_in = c; cycles(2);
    stb_in = 1; cycles(3);
    stb_in = 0; cycles(3);
  endtask

  // Measure one TP half period in clocks: wait for an edge, then the next one.
  task automatic measure_tp_half(output integer half);
    integer t1, t2;
    @(tp_out); t1 = $time;
    @(tp_out); t2 = $time;
    half = (t2 - t1) / 10;
  endtask

  initial begin
    // ---- reset -----------------------------------------------------------
    cycles(3); reset_n = 1; t_rel = $time; cycles(2);
    check(dut.time_counter == 40'h10_01_00_00_00,
          "power-on time is Jan (month=1), dow=0, 01 00:00:00");

    // ---- 1 Hz DATA OUT in REG_HOLD: toggles every half second (8192 clk) --
    @(posedge clk); last = data_out; n = 0;
    while (n < 3) begin
      @(posedge clk); n++;
      if (data_out !== last) break;
    end
    // measure interval between the next two edges
    begin : measure
      integer t1, t2;
      @(data_out); t1 = $time;
      @(data_out); t2 = $time;
      check((t2 - t1) == 8192 * 10,
            $sformatf("DATA OUT half period is 8192 clocks (got %0d)", (t2-t1)/10));
    end

    // ---- seconds advance ------------------------------------------------
    cycles(HZ * 2 + 100);
    elapsed_s = ($time - t_rel) / (10 * HZ);
    $display("elapsed whole seconds since reset: %0d, seconds field: %h", elapsed_s, dut.time_counter[7:0]);
    check(dut.time_counter[7:0] == elapsed_s, "seconds advance in REG_HOLD, one per second");

    // ---- serial time set: 12:34:56 day 25 dow 3 month 7 ----------------
    want = {4'd7, 4'd3, 8'h25, 8'h12, 8'h34, 8'h56};
    strobe(3'd1);                           // REG_SHIFT
    for (i = 0; i < 40; i++) serial_bit(want[i]);   // LSB first
    check(dut.shift_reg == want, "40 bits shifted in LSB first");
    strobe(3'd2);                           // TIME_SET
    check(dut.time_counter == want, "TIME_SET loads counter from shift register");

    // ---- counter hold while TIME_SET is active -----------------------------
    cycles(HZ * 2 + 100);
    check(dut.time_counter == want, "counter held during TIME_SET (no ticks)");

    // ---- release hold: one more tick increments seconds -------------------
    strobe(3'd0);                           // REG_HOLD
    cycles(HZ + 1000);
    check(dut.time_counter[7:0] == 8'h57, "counter runs again after leaving TIME_SET");

    // ---- TIME_READ: copy to shift register, DATA OUT is 1 Hz --------------
    strobe(3'd3);
    check(dut.shift_reg == dut.time_counter, "TIME_READ copies counter to shift register");
    begin : tr_out
      reg a, b;
      a = data_out; cycles(HZ / 2 + 10); b = data_out;
      check(a !== b, "DATA OUT toggles (1 Hz) in TIME_READ");
    end


    // ---- TP: 256 Hz, then serial-mode command 111 must not change it ------
    // HZ=16384: TP_256 half period = HZ/512 = 32 clocks. TP_4096 would be 2.
    strobe(3'd5);
    measure_tp_half(t_half);
    check(t_half == 32, $sformatf("TP 256 Hz half period is 32 clocks (got %0d)", t_half));
    strobe(3'd7);                           // serial command transfer mode
    measure_tp_half(t_half);
    check(t_half == 32, $sformatf("mode 111 leaves TP unchanged (half period %0d)", t_half));
    strobe(3'd0);                           // REG_HOLD: TP off
    cycles(200);
    check(tp_out == 1'b0, "TP off after REG_HOLD command");

    $display("RESULT: %0d error(s)", errors);
    $finish;
  end
endmodule
