// NanoDeco: a smaller stand-in for jtframe_rcmix with Karnov's settings
// (three mono channels: OPN 16 bits, OPL 16 bits, PSG 10 bits with DC
// removal; channel gains and a global gain in 1.7 fixed point; 192 kHz).
// It drops rcmix's per-channel pole filters (all set to 0 Hz, i.e. unused,
// for this core), its 19.9 kHz output low-pass and the VU/peak outputs, to
// save about 300 logic cells so that the design still places with sound.
module nd_mix(
    input                    rst,
    input                    clk,
    input      signed [15:0] ch0,   // OPN
    input      signed [15:0] ch1,   // OPL
    input      signed [ 9:0] ch2,   // PSG
    input             [ 7:0] g0, g1, g2,
    input             [ 7:0] gain,
    output                   sample,
    output reg signed [15:0] mixed
);
    wire nc;
    jtframe_frac_cen #(.WC(9)) u_cen(
        .clk ( clk ), .n( 9'd1 ), .m( 9'd250 ), .cen( {nc, sample} ), .cenb()
    );

    // DC removal on the PSG: y = x - lowpass(x), lowpass with a 2^-10 step
    wire signed [15:0] x2 = { ch2, 6'd0 };
    reg  signed [25:0] dc_acc;
    wire signed [15:0] dc = dc_acc[25:10];
    reg  signed [16:0] y2;
    always @(posedge clk) begin
        if( rst ) begin
            dc_acc <= 0;
            y2     <= 0;
        end else if( sample ) begin
            dc_acc <= dc_acc + { {10{x2[15]}}, x2 } - { {10{dc[15]}}, dc };
            y2     <= x2 - dc;
        end
    end

    function signed [15:0] sat16( input signed [24:0] v );
        sat16 = (v > 25'sd32767) ? 16'sh7fff : (v < -25'sd32768) ? -16'sh8000 : v[15:0];
    endfunction

    reg  signed [24:0] m0, m1, m2, sum;
    wire signed [24:0] tot = m0 + m1 + m2;
    always @(posedge clk) begin
        if( rst ) begin
            m0 <= 0; m1 <= 0; m2 <= 0; sum <= 0; mixed <= 0;
        end else if( sample ) begin
            m0  <= ( ch0 * $signed({1'b0, g0}) ) >>> 7;
            m1  <= ( ch1 * $signed({1'b0, g1}) ) >>> 7;
            m2  <= ( y2  * $signed({1'b0, g2}) ) >>> 7;
            sum <= sat16( tot );                // limit the sum
            mixed <= sat16( ( sum * $signed({1'b0, gain}) ) >>> 7 );
        end
    end
endmodule
