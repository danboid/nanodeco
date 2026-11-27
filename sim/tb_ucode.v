`timescale 1ns/1ps
// Lock-step equivalence test: original jt8051_ctrl (combinational 32k-word
// microcode ROM) against the Tang version (index ROM + block-RAM dictionary).
// Random opcodes, interrupts, resets and clock enables; every output is
// compared on every clock.
module tb;
reg clk=0, rst=1, cen=0, irq=0; reg [7:0] ir=0;
always #5 clk=~clk;
`define OUTS alu_sel,src_sel,dst_sel,addr_sel,pc_sel,cond_sel,flag_sel,code_sel,x_sel,wr,sp_inc,sp_dec,x_acc,xwr_sel,latch,irq_take,reti,instruction_end,next_instruction
wire [4:0] a0,s0,d0,a1,s1,d1; wire [2:0] ad0,ad1,f0,f1; wire [3:0] p0,p1,c0,c1; wire [1:0] cs0,cs1,x0,x1,xw0,xw1;
wire wr0,wr1,si0,si1,sd0,sd1,xa0,xa1,l0,l1,it0,it1,r0,r1,ie0,ie1,ni0,ni1;
jt8051_ctrl      u_ref(.rst(rst),.clk(clk),.cen(cen),.ir(ir),.irq(irq),.alu_sel(a0),.src_sel(s0),.dst_sel(d0),.addr_sel(ad0),.pc_sel(p0),.cond_sel(c0),.flag_sel(f0),.code_sel(cs0),.x_sel(x0),.wr(wr0),.sp_inc(si0),.sp_dec(sd0),.x_acc(xa0),.xwr_sel(xw0),.latch(l0),.irq_take(it0),.reti(r0),.instruction_end(ie0),.next_instruction(ni0));
jt8051_ctrl_dict u_new(.rst(rst),.clk(clk),.cen(cen),.ir(ir),.irq(irq),.alu_sel(a1),.src_sel(s1),.dst_sel(d1),.addr_sel(ad1),.pc_sel(p1),.cond_sel(c1),.flag_sel(f1),.code_sel(cs1),.x_sel(x1),.wr(wr1),.sp_inc(si1),.sp_dec(sd1),.x_acc(xa1),.xwr_sel(xw1),.latch(l1),.irq_take(it1),.reti(r1),.instruction_end(ie1),.next_instruction(ni1));
wire [63:0] o0={a0,s0,d0,ad0,p0,c0,f0,cs0,x0,wr0,si0,sd0,xa0,xw0,l0,it0,r0,ie0,ni0, u_ref.uaddr};
wire [63:0] o1={a1,s1,d1,ad1,p1,c1,f1,cs1,x1,wr1,si1,sd1,xa1,xw1,l1,it1,r1,ie1,ni1, u_new.uaddr};
integer n=0, errs=0, instr=0, seed=1;
reg [255:0] seen; integer i;
initial seen=0;
always @(posedge clk) begin
    n <= n+1;
    if( n>3 && o0!==o1 ) begin
        errs = errs+1;
        if( errs<10 ) $display("cycle %0d MISMATCH ref=%h new=%h uaddr=%h", n, o0, o1, u_ref.uaddr);
    end
    if( ie0 && cen ) begin instr=instr+1; seen[ir]=1; end
end
initial begin
    repeat(3) @(negedge clk); rst=0;
    repeat(3000000) begin
        @(negedge clk);
        cen = ($random(seed) % 3)==0;          // ~1/3 like cen_mcu
        if( ($random(seed) & 15)==0 ) ir = $random(seed);
        irq = ($random(seed) & 255) < 8;
        if( ($random(seed) & 32'hffff)==0 ) rst = 1; else rst = 0;
    end
    for(i=0;i<256;i=i+1) if(!seen[i]) $display("opcode %h never completed", i);
    $display("cycles=%0d instructions=%0d mismatches=%0d", n, instr, errs);
    $finish;
end
endmodule
