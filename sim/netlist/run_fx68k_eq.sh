#!/bin/sh
# Checks the 68000 as Yosys synthesises it for the GW2A against the reference
# fx68k RTL: both run Karnov's main program side by side (same clock enables,
# memory and interrupts), and every bus signal is compared on every clock.
#   JTCORES=/path/to/jtcores sim/netlist/run_fx68k_eq.sh nanodeco_roms.bin   (from the project root)
# Needs Yosys (or YoWASP) and Verilator 5. Prints "done: N bus cycles, 0 mismatches".
set -e
: "${JTCORES:?set JTCORES}"
ROMS=$(realpath "${1:?give the nanodeco_roms.bin made by tools/mkflash.py}")
P=$(pwd); W=$P/sim/netlist/work; mkdir -p "$W"; cd "$W"
YOSYS=${YOSYS:-$(command -v yosys || command -v yowasp-yosys)}
SHARE=$(yosys-config --datdir 2>/dev/null || python3 -c "
import sys, os
for p in sys.path:
    d = os.path.join(p, 'yowasp_yosys', 'share')
    if os.path.exists(os.path.join(d, 'gowin', 'cells_sim.v')): print(d); break")
cp "$P"/gen/*.mem . 2>/dev/null || cp "$JTCORES"/modules/fx68k/hdl/*.mem .
cat > syn.ys <<YS
read_verilog -lib -specify +/gowin/cells_sim.v +/gowin/cells_xtra_gw2a.v
read_verilog -sv $P/gen/fx68k.sv $P/gen/fx68kAlu.sv $P/gen/uaddrPla.sv
hierarchy -check -top fx68k
synth_gowin -family gw2a -nowidelut -top fx68k
rename fx68k fx68k_gl
write_verilog -noattr -noexpr gl_fx68k.v
YS
"$YOSYS" -q -l syn.log syn.ys
# cells_sim.v without its block-RAM black boxes (gw_models.v has models)
python3 - "$SHARE/gowin/cells_sim.v" <<'PY'
import sys
s=open(sys.argv[1]).read()
for m in ('SP','SPX9'):
    i=s.index('module %s ('%m); j=s.index('endmodule',i)+len('endmodule')
    k=s.rfind('(* blackbox *)',0,i)
    if k!=-1 and i-k<40: i=k
    s=s[:i]+s[j:]
open('cells_sim_gl.v','w').write(s)
PY
python3 -c "import sys; d=open(sys.argv[1],'rb').read()[16:16+0x60000]; open('rom.hex','w').write('\n'.join('%04x'%(d[2*i]|d[2*i+1]<<8) for i in range(len(d)//2))+'\n')" "$ROMS"
V=$JTCORES/modules/fx68k/hdl/verilator
verilator --binary --timing -O1 -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN -Wno-UNOPTFLAT -Wno-PINMISSING \
  --top-module tb -DCYCLES=5000000 $V/fx68k.sv $V/fx68kAlu.sv $V/uaddrPla.sv gl_fx68k.v cells_sim_gl.v \
  "$P/sim/netlist/gw_models.v" "$P/sim/netlist/tb_fx68k_eq.sv" -o vtb > build.log
./obj_dir/vtb
