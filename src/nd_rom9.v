// NanoDeco: initialised ROMs built from 2048x9 block RAMs (x9 mode only).
// Used for the 8051 microcode index (gen/jt8051_dict.vh), which Yosys would
// otherwise put in the 4-bit mode. The x9 mode is what the menu font and text
// use; the 4-bit mode with initial contents has not been tested on the board.
module nd_rom9x2 #(parameter FILE="pidx9_0.hex") (
    input            clk,
    input     [10:0] a0,
    input     [10:0] a1,
    output reg [8:0] q0,
    output reg [8:0] q1
);
    reg [8:0] mem[0:2047];
    initial $readmemh(FILE, mem);
    always @(posedge clk) q0 <= mem[a0];
    always @(posedge clk) q1 <= mem[a1];
endmodule

module nd_rom9x1 #(parameter FILE="pidx9_0.hex") (
    input            clk,
    input     [10:0] a,
    output reg [8:0] q
);
    reg [8:0] mem[0:2047];
    initial $readmemh(FILE, mem);
    always @(posedge clk) q <= mem[a];
endmodule
