`timescale 1ns/1ps
// Full-CPU lock-step test of the compact 8051 microcode: the original
// jtframe_8751mcu/jt8051 and the Tang version (suffix _n) run the same
// random 4 kB program with the same inputs; ports, external bus and PC are
// compared at every cen edge. CEN_GAP sets the clock-enable spacing
// (3 = cen_mcu in jtkarnov: 8 MHz from 24 MHz).
module tb;
reg clk=0, rst=1, cen=0, int0n=1, int1n=1;
always #5 clk=~clk;
reg [7:0] p0=0,p1=0,p2=0,p3=0;
wire [7:0] a0,a1,a2,a3, b0,b1,b2,b3, ax_dout, bx_dout;
wire [15:0] ax_addr, bx_addr; wire ax_wr, bx_wr, ax_acc, bx_acc;
function [7:0] xmem(input [15:0] a); xmem = a[7:0] ^ a[15:8] ^ 8'h3c; endfunction
jtframe_8751mcu   #(.ROMBIN(`ROM)) u_ref(.rst(rst),.clk(clk),.cen(cen),.int0n(int0n),.int1n(int1n),
  .p0_i(p0),.p1_i(p1),.p2_i(p2),.p3_i(p3),.p0_o(a0),.p1_o(a1),.p2_o(a2),.p3_o(a3),
  .x_din(xmem(ax_addr)),.x_dout(ax_dout),.x_addr(ax_addr),.x_wr(ax_wr),.x_acc(ax_acc),
  .clk_rom(clk),.prog_addr(12'd0),.prom_din(8'd0),.prom_we(1'b0));
jtframe_8751mcu_n #(.ROMBIN(`ROM)) u_new(.rst(rst),.clk(clk),.cen(cen),.int0n(int0n),.int1n(int1n),
  .p0_i(p0),.p1_i(p1),.p2_i(p2),.p3_i(p3),.p0_o(b0),.p1_o(b1),.p2_o(b2),.p3_o(b3),
  .x_din(xmem(bx_addr)),.x_dout(bx_dout),.x_addr(bx_addr),.x_wr(bx_wr),.x_acc(bx_acc),
  .clk_rom(clk),.prog_addr(12'd0),.prom_din(8'd0),.prom_we(1'b0));
wire [63:0] sa = {a0,a1,a2,a3,ax_addr,ax_wr,ax_acc, ax_wr ? ax_dout : 8'd0};
wire [63:0] sb = {b0,b1,b2,b3,bx_addr,bx_wr,bx_acc, bx_wr ? bx_dout : 8'd0};
integer n=0, ncen=0, errs=0, k=0, seed=`SEED;
always @(posedge clk) begin
    n <= n+1;
    if( cen && !rst ) begin
        ncen = ncen+1;
        if( sa !== sb || u_ref.u_mcu.pc !== u_new.u_mcu.pc ) begin
            errs = errs+1;
            if( errs<6 ) $display("cen %0d MISMATCH ref=%h pc=%h  new=%h pc=%h", ncen, sa, u_ref.u_mcu.pc, sb, u_new.u_mcu.pc);
        end
    end
end
initial begin
    repeat(4) @(negedge clk); rst=0;
    repeat(`CYCLES) begin
        @(negedge clk);
        k = k==`CEN_GAP-1 ? 0 : k+1;
        cen = k==0;
        if( cen ) begin
            if( ($random(seed)&63)==0 ) p0=$random(seed);
            if( ($random(seed)&63)==0 ) p1=$random(seed);
            if( ($random(seed)&63)==0 ) p2=$random(seed);
            if( ($random(seed)&63)==0 ) p3=$random(seed);
            int0n = ($random(seed)&255)>3;
            int1n = ($random(seed)&255)>3;
        end
    end
    $display("ROM %s gap=%0d: %0d cen cycles, final pc=%h, %0d mismatches", `ROM, `CEN_GAP, ncen, u_ref.u_mcu.pc, errs);
    $finish;
end
endmodule
