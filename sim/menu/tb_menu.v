// Checks the block-RAM menu text in tang_video.v against the version it
// replaced (sim/menu/tang_video_old.v): both run side by side on the
// same inputs, with a stand-in game picture, and their pixel colour (rgb,
// what hdmi_lite encodes) is compared on every pixel clock over the menu
// (each selection and set of games found), the loading screen with its
// progress bar, and the game.
`timescale 1ns/1ps
module tb;
reg clk = 0, clk_pixel = 0, clk_tmds = 0, hdmi_rst = 1;
always #10.4  clk = ~clk;               // 48 MHz
always #19.84 clk_pixel = ~clk_pixel;   // 25.2 MHz
always #3.97  clk_tmds = ~clk_tmds;

// a stand-in game picture: 384x272 frame, 256x240 visible, as NanoDeco's
reg [11:0] pxl_acc = 0; reg pxl_cen = 0;
always @(posedge clk) begin
    pxl_cen <= pxl_acc + 12'd408 >= 12'd3125;
    pxl_acc <= pxl_acc + 12'd408 >= 12'd3125 ? pxl_acc + 12'd408 - 12'd3125 : pxl_acc + 12'd408;
end
reg [8:0] hc = 0, vc = 0;
always @(posedge clk) if( pxl_cen ) begin
    hc <= hc == 383 ? 0 : hc + 1;
    if( hc == 383 ) vc <= vc == 271 ? 0 : vc + 1;
end
wire LHBL = hc < 256, LVBL = vc >= 16 && vc < 256;
wire [3:0] red = hc[3:0] ^ vc[4:1], green = hc[7:4], blue = vc[7:4];

reg menu_on = 1, loading = 0;
reg [1:0] sel = 0; reg [2:0] avail = 3'b111; reg [5:0] progress = 0;
wire signed [15:0] snd = 0;
wire [2:0] a_p, a_n, b_p, b_n; wire ac_p, ac_n, bc_p, bc_n;

tang_video        u_new( .clk(clk), .pxl_cen(pxl_cen), .red(red), .green(green), .blue(blue),
    .LHBL(LHBL), .LVBL(LVBL), .snd(snd), .menu_on(menu_on), .loading(loading), .sel(sel),
    .avail(avail), .progress(progress), .clk_pixel(clk_pixel), .clk_tmds(clk_tmds),
    .hdmi_rst(hdmi_rst), .tmds_d_p(a_p), .tmds_d_n(a_n), .tmds_clk_p(ac_p), .tmds_clk_n(ac_n) );
tang_video_old    u_old( .clk(clk), .pxl_cen(pxl_cen), .red(red), .green(green), .blue(blue),
    .LHBL(LHBL), .LVBL(LVBL), .snd(snd), .menu_on(menu_on), .loading(loading), .sel(sel),
    .avail(avail), .progress(progress), .clk_pixel(clk_pixel), .clk_tmds(clk_tmds),
    .hdmi_rst(hdmi_rst), .tmds_d_p(b_p), .tmds_d_n(b_n), .tmds_clk_p(bc_p), .tmds_clk_n(bc_n),
    .txt_waddr(11'd0), .txt_wdata(8'd0), .txt_we(1'b0) );

integer px = 0, diffs = 0, lit = 0;
always @(posedge clk_pixel) if( !hdmi_rst ) begin
    px = px + 1;
    if( u_new.rgb !== u_old.rgb ) begin
        diffs = diffs + 1;
        if( diffs < 5 ) $display("%t: pixel (%0d,%0d) new %h old %h", $time, u_new.cx, u_new.cy, u_new.rgb, u_old.rgb);
    end
    if( u_new.rgb != 0 ) lit = lit + 1;
end

task frames(input integer n); repeat(n*800*525) @(posedge clk_pixel); endtask
initial begin
    repeat(20) @(posedge clk_pixel); hdmi_rst = 0;
    frames(2);                                  // menu, first game selected
    sel = 1; frames(1); sel = 2; frames(1);     // the other selections
    avail = 3'b101; sel = 0; frames(1);         // a game missing
    avail = 3'b000; frames(1);                  // no games
    avail = 3'b111; loading = 1;                // loading, progress bar
    repeat(8) begin progress = progress + 5; frames(1); end
    loading = 0; menu_on = 0; frames(3);        // the game
    $display("menu text: %0d pixels compared, %0d lit, %0d differences: %s",
        px, lit, diffs, diffs == 0 ? "PASS" : "FAIL");
    $finish;
end
endmodule
