// NanoDeco: the 8051 serial port, stubbed out to save logic. The Karnov and
// Chelnov MCU programs never touch SCON/SBUF (SFRs 98h/99h) or their bits,
// so the port stays idle: no data, no TI/RI interrupts, lines high.
module jt8051_serial(
    input             rst,
    input             clk,
    input             cen,
    input             tick12,
    input             t1_ovf,
    input      [ 7:0] pcon,
    input      [ 7:0] scon,
    input             sbuf_we,
    input      [ 7:0] sbuf_din,
    input             rxd,
    output            rxd_o,
    output            txd,
    output            ti_set,
    output            rx_valid,
    output            ri_set,
    output     [ 7:0] rx_data,
    output            rx_rb8
);
assign rxd_o = 1, txd = 1, ti_set = 0, rx_valid = 0, ri_set = 0, rx_data = 0, rx_rb8 = 0;
endmodule
