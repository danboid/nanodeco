`timescale 1ns/1ps
// Timing-mode Verilator test of the complete Tang build with the real game:
// power-up -> menu -> START (Karnov) -> the flash loader copies the real
// nanodeco_roms.bin image (flash.hex) into the SDRAM model -> game runs.
// HDMI frames are written as PPM files.
module tb;
reg sys_clk=0;
always #18.5185 sys_clk = ~sys_clk;

wire [2:0] tmds_d_p, tmds_d_n; wire tmds_clk_p, tmds_clk_n;
wire joy1_strb, joy1_clk, joy2_strb, joy2_clk, joy1_data, joy2_data;
wire fcs, fclk, fmosi, fwp, fhold; reg fmiso=1;
wire [1:0] led; wire hp_bck, hp_ws, hp_din, pa_en;
wire sdram_clk, cke, ncs, ncas, nras, nwe; wire [31:0] dq; wire [10:0] sa; wire [1:0] sba; wire [3:0] dqm;
wire [15:0] sim_din;

nanodeco dut(
    .sys_clk(sys_clk),
    .tmds_d_p(tmds_d_p), .tmds_d_n(tmds_d_n), .tmds_clk_p(tmds_clk_p), .tmds_clk_n(tmds_clk_n),
    .joy1_strb(joy1_strb), .joy1_clk(joy1_clk), .joy1_data(joy1_data),
    .joy2_strb(joy2_strb), .joy2_clk(joy2_clk), .joy2_data(joy2_data),
    .flash_spi_cs_n(fcs), .flash_spi_clk(fclk), .flash_spi_mosi(fmosi), .flash_spi_miso(fmiso),
    .flash_spi_wp_n(fwp), .flash_spi_hold_n(fhold), .led(led),
    .hp_bck(hp_bck), .hp_ws(hp_ws), .hp_din(hp_din), .pa_en(pa_en),
    .O_sdram_clk(sdram_clk), .O_sdram_cke(cke), .O_sdram_cs_n(ncs), .O_sdram_cas_n(ncas), .O_sdram_ras_n(nras),
    .O_sdram_wen_n(nwe), .IO_sdram_dq(dq), .O_sdram_addr(sa), .O_sdram_ba(sba), .O_sdram_dqm(dqm),
    .sim_sdram_din(sim_din));

vsdram_model u_sdram(.clk(sdram_clk), .cke(cke), .cs_n(ncs), .ras_n(nras), .cas_n(ncas), .we_n(nwe),
    .addr(sa), .ba(sba), .dqm(dqm), .dq(dq), .sim_din(sim_din));

// ---- SNES pad 1 (4021 shift registers). [11:0] = R L X A RT LT DN UP START SELECT Y B
reg [11:0] btn1=0;
reg [15:0] sh1=16'hffff;
always @(posedge joy1_strb or posedge joy1_clk)
    if( joy1_strb ) sh1 <= {4'hf, ~btn1[11], ~btn1[10], ~btn1[9], ~btn1[8], ~btn1[7], ~btn1[6],
                               ~btn1[5], ~btn1[4], ~btn1[3], ~btn1[2], ~btn1[1], ~btn1[0]};
    else sh1 <= {1'b1, sh1[15:1]};
assign joy1_data = sh1[0];
assign joy2_data = 1'b1;

// ---- SPI flash with the real image: flash.hex holds bytes 0x300000-0x77FFFF
reg [7:0] flash [0:24'h47FFFF];
initial $readmemh("flash.hex", flash);
function [7:0] fbyte(input [23:0] a);
    fbyte = (a >= 24'h300000 && a < 24'h780000) ? flash[a-24'h300000] : 8'hff;
endfunction
reg [31:0] fsh=0; reg [5:0] fbits=0; reg [23:0] faddr=0; reg fdata_phase=0; reg [7:0] fout=0; reg [3:0] fbit=7;
always @(negedge fcs) begin fbits=0; fdata_phase=0; end
always @(posedge fclk) if( !fcs && !fdata_phase ) begin
    fsh = {fsh[30:0], fmosi}; fbits = fbits+1;
    if( fbits==32 ) begin
        faddr = fsh[23:0]; fdata_phase = 1; fout = fbyte(faddr); fbit = 7;
        $display("%t flash: command %h address %h", $time, fsh[31:24], faddr);
    end
end
always @(negedge fclk) if( !fcs && fdata_phase ) begin
    fmiso <= fout[fbit[2:0]];
    if( fbit==0 ) begin faddr = faddr+1; fout = fbyte(faddr); fbit = 7; end
    else fbit = fbit-1;
end

// ---- frame grabber (hdmi_lite takes the colour of last clock's cx/cy)
reg [23:0] fb [0:640*480-1];
integer frame=0, game_frame=0, fd, k, ncs_main=0;
reg [9:0] pcx=0, pcy=0;
reg [8*40-1:0] fname;
integer nalign=0;
always @(posedge dut.clk_pixel) if( dut.u_video.align_rst ) begin
    nalign = nalign + 1;
    $display("%t HDMI re-aligned to the game (%0d)", $time, nalign);
end
always @(posedge dut.clk_pixel) begin
    pcx <= dut.u_video.cx; pcy <= dut.u_video.cy;
    if( pcx < 640 && pcy < 480 ) fb[pcy*640 + {22'd0,pcx}] <= dut.u_video.rgb;
    if( dut.u_video.cx == 0 && dut.u_video.cy == 480 ) begin
        frame = frame + 1;
        if( dut.st == 2'd3 ) game_frame = game_frame + 1;
        if( frame==4 || (game_frame>0 && game_frame%`EVERY==0) ) begin
            $sformat(fname, "vframe_%04d.ppm", game_frame);
            fd = $fopen(fname, "wb");
            $fwrite(fd, "P6\n640 480\n255\n");
            for( k=0; k<640*480; k=k+1 ) $fwrite(fd, "%c%c%c", fb[k][23:16], fb[k][15:8], fb[k][7:0]);
            $fclose(fd);
            $display("%t frame %0d (game frame %0d) state=%0d sound nonzero clks=%0d max=%0d main ROM reads=%0d bank0 acks=%0d led=%b", $time, frame, game_frame, dut.st, snd_nz, snd_max, ncs_main, nba0, dut.led);
        end
        ncs_main = 0;
    end
end
always @(posedge dut.clk) if( dut.u_game.main_cs && dut.u_game.main_ok ) ncs_main = ncs_main + 1;
integer nba0=0;
integer snd_max=0, snd_nz=0;
always @(posedge dut.clk) if( dut.st==3 ) begin if( dut.u_game.opn!=0 || dut.u_game.opl!=0 || dut.u_game.psg!=0 ) snd_nz=snd_nz+1; if( $signed(dut.snd) > snd_max ) snd_max=$signed(dut.snd); end
always @(posedge dut.clk) if( dut.ba_rd[0] && dut.ba_ack[0] ) nba0 = nba0 + 1;

initial begin
    wait( dut.cal_started && !dut.cal_busy && !dut.cal_sweep );
    $display("%t SDRAM calibration: good=%b setting=%0d", $time, dut.cal_good, dut.cal_setting);
`ifdef CHELNOV
    repeat(4000000) @(posedge dut.clk);
    btn1[5] = 1;                                    // DOWN: select Chelnov
    repeat(1000000) @(posedge dut.clk);
    btn1[5] = 0;
`endif
`ifdef WNDRPLNT
    repeat(2) begin
        repeat(4000000) @(posedge dut.clk);
        btn1[5] = 1;                                // DOWN twice: Wonder Planet
        repeat(1000000) @(posedge dut.clk);
        btn1[5] = 0;
    end
`endif
    repeat(4000000) @(posedge dut.clk);             // let the pad scanner see the buttons released
    btn1[3] = 1;                                    // START: load the selected game
    wait( dut.st == 2'd1 ); $display("%t loading started", $time);
    btn1[3] = 0;
    wait( dut.st == 2'd3 ); $display("%t game running, dipsw=%h vol=%h", $time, dut.dipsw, dut.snd_vol);
`ifdef COIN
    wait( game_frame == 10 );
    btn1[2] = 1;                                    // SELECT: insert a coin
`ifndef COINLEN
`define COINLEN 3000000
`endif
    repeat(`COINLEN) @(posedge dut.clk);
    btn1[2] = 0;
    $display("%t coin inserted", $time);
`endif
    wait( game_frame == `GAMEFRAMES );
    $display("done");
    $finish;
end
endmodule
