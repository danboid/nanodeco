#!/bin/sh
# Full-system simulation with the real game (Verilator 5, --timing):
# power-up SDRAM calibration -> menu -> START -> flash loader copies your
# nanodeco_roms.bin into the SDRAM model -> Karnov runs. HDMI frames are
# written as vframe_NNNN.ppm (every 20 game frames, 60 game frames in all;
# change EVERY/GAMEFRAMES in defs.vh). About 15 minutes on a fast PC.
#   JTCORES=/path/to/jtcores sim/vtop/run.sh nanodeco_roms.bin      (from the project root)
# Add CHELNOV=1 or WNDRPLNT=1 to select Chelnov or Wonder Planet instead of Karnov.
set -e
: "${JTCORES:?set JTCORES}"
ROMS=$(realpath "${1:?give the nanodeco_roms.bin made by tools/mkflash.py}")
P=$(pwd); W=$P/sim/vtop/work; mkdir -p "$W"; cd "$W"
sed "s#\$JTCORES#$JTCORES#; s#\$P#$P#" "$P/sim/vtop/files.txt" > files.f
cp "$P"/src/menu_text.hex "$P"/src/font0.hex "$P"/gen/*.uc "$P"/gen/*.hex .
cp "$JTCORES"/modules/fx68k/hdl/microrom.mem "$JTCORES"/modules/fx68k/hdl/nanorom.mem .
cp "$JTCORES"/modules/jtframe/hdl/sound/*.hex .
python3 -c "import sys; d=open(sys.argv[1],'rb').read(); open('flash.hex','w').write('\n'.join('%02x'%b for b in d)+'\n')" "$ROMS"
verilator --binary --timing -j 2 -O2 --x-assign 0 --x-initial 0 -Wno-fatal -Wno-lint -Wno-style \
  -Wno-MULTIDRIVEN -Wno-UNOPTFLAT -Wno-PINMISSING --top-module tb -I"$P/gen" -I"$JTCORES/modules/jtframe/hdl/inc" \
  "$P/sim/vtop/defs.vh" "$P/sim/vtop/tb_vtop.v" "$P/sim/vtop/vsdram_model.v" "$P/sim/gowin/gowin_stubs.v" \
  "$P/sim/vtop/tang_pll_sim.v" ${CHELNOV:+-DCHELNOV} ${WNDRPLNT:+-DWNDRPLNT} ${COIN:+-DCOIN} ${COINLEN:+-DCOINLEN=$COINLEN} -CFLAGS "-O2" -f files.f -o vtb > build.log
./obj_dir/vtb | grep -v "^INFO"
