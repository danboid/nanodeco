`timescale 1ns/1ps
module tb;
reg clk=0; always #10 clk=~clk;
reg [15:0] lfsr=16'hace1;
reg enPhi1=0, enPhi2=0, extReset=1, pwrUp=1;
integer cyc=0, gap=0; reg nextphi=0;
always @(posedge clk) begin
    cyc <= cyc+1;
    lfsr <= {lfsr[14:0], lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
    enPhi1 <= 0; enPhi2 <= 0;
    if( gap==0 ) begin
        if( nextphi ) enPhi2 <= 1; else enPhi1 <= 1;
        nextphi <= ~nextphi;
        gap <= 1 + lfsr[0];     // 2 or 3 clocks between enables
    end else gap <= gap-1;
    if( cyc==100 ) begin extReset<=0; pwrUp<=0; end
end
// memory
reg [15:0] rom[0:'h2ffff];
reg [15:0] ram[0:'h7ffff];
initial begin $readmemh("rom.hex", rom); for(int i=0;i<'h80000;i++) ram[i]=16'h0; end
wire ASn, UDSn, LDSn, eRWn, FC0, FC1, FC2; wire [23:1] eab; wire [15:0] oEdb;
wire gASn, gUDSn, gLDSn, geRWn, gFC0, gFC1, gFC2; wire [23:1] geab; wire [15:0] goEdb; wire gE, gVMAn, gBGn, gRst, gHalt;
wire E, VMAn, BGn, oRESETn, oHALTEDn;
reg [15:0] din;
wire iack = FC0 & FC1 & FC2;
always @(*) din = eab[23:1] < 23'h30000 ? rom[eab[18:1]] : ram[eab[19:1]];
always @(posedge clk) if( !ASn && !eRWn && !iack && eab[23:1] >= 23'h30000 ) begin
    if(!UDSn) ram[eab[19:1]][15:8] <= oEdb[15:8];
    if(!LDSn) ram[eab[19:1]][ 7:0] <= oEdb[ 7:0];
end
reg [2:0] ipl=3'b111;
always @(posedge clk) begin
    if( cyc % 400000 == 1000 ) ipl <= 3'b001;     // level 6
    if( !ASn && iack ) ipl <= 3'b111;
end
wire DTACKn = ASn | iack;
wire VPAn = ~(!ASn & iack);
fx68k u_ref(.clk(clk), .HALTn(1'b1), .extReset(extReset), .pwrUp(pwrUp), .enPhi1(enPhi1), .enPhi2(enPhi2),
  .eRWn(eRWn), .ASn(ASn), .LDSn(LDSn), .UDSn(UDSn), .E(E), .VMAn(VMAn),
  .FC0(FC0), .FC1(FC1), .FC2(FC2), .BGn(BGn), .oRESETn(oRESETn), .oHALTEDn(oHALTEDn),
  .DTACKn(DTACKn), .VPAn(VPAn), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
  .IPL0n(ipl[0]), .IPL1n(ipl[1]), .IPL2n(ipl[2]), .iEdb(din), .oEdb(oEdb), .eab(eab));
fx68k_gl u_gl(.clk(clk), .HALTn(1'b1), .extReset(extReset), .pwrUp(pwrUp), .enPhi1(enPhi1), .enPhi2(enPhi2),
  .eRWn(geRWn), .ASn(gASn), .LDSn(gLDSn), .UDSn(gUDSn), .E(gE), .VMAn(gVMAn),
  .FC0(gFC0), .FC1(gFC1), .FC2(gFC2), .BGn(gBGn), .oRESETn(gRst), .oHALTEDn(gHalt),
  .DTACKn(DTACKn), .VPAn(VPAn), .BERRn(1'b1), .BRn(1'b1), .BGACKn(1'b1),
  .IPL0n(ipl[0]), .IPL1n(ipl[1]), .IPL2n(ipl[2]), .iEdb(din), .oEdb(goEdb), .eab(geab));
integer nbus=0, nerr=0;
reg ASn_l=1;
always @(posedge clk) begin
    ASn_l <= ASn;
    if( ASn_l && !ASn ) nbus = nbus+1;
    if( cyc>110 && ( {ASn,UDSn,LDSn,eRWn,FC2,FC1,FC0,eab,oHALTEDn} !== {gASn,gUDSn,gLDSn,geRWn,gFC2,gFC1,gFC0,geab,gHalt}
        || (!eRWn && !ASn && oEdb !== goEdb) ) ) begin
        nerr = nerr+1;
        if( nerr<10 ) $display("MISMATCH cyc %0d bus %0d: ref AS%b RW%b FC%b%b%b A=%06x D=%04x halt%b | gl AS%b RW%b FC%b%b%b A=%06x D=%04x halt%b",
            cyc, nbus, ASn, eRWn, FC2,FC1,FC0, {eab,1'b0}, oEdb, oHALTEDn, gASn, geRWn, gFC2,gFC1,gFC0, {geab,1'b0}, goEdb, gHalt);
        if( nerr==10 ) $finish;
    end
    if( cyc % 1000000 == 0 ) $display("cyc %0d bus cycles %0d  A=%06x halted=%b errors %0d", cyc, nbus, {eab,1'b0}, ~oHALTEDn, nerr);
    if( cyc == `CYCLES ) begin $display("done: %0d bus cycles, %0d mismatches", nbus, nerr); $finish; end
end
endmodule
