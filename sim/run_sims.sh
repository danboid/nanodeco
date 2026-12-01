#!/bin/sh
# Simulations for the Tang port (Icarus Verilog 12). Run from the project root:
#   JTCORES=/path/to/jtcores sim/run_sims.sh
set -e
: "${JTCORES:?set JTCORES}"
P=$(pwd); W=$P/sim/work; mkdir -p "$W"; cd "$W"
DEFS="$(sed 's/^/-D/' $P/build/defines.txt | tr '\n' ' ') -DSIMULATION"
INC="-I$P/gen -I$JTCORES/modules/jtframe/hdl/inc -I$P/sim"
expand() { sed "s#\$JTCORES#$JTCORES#; s#^\([a-z]\)#$P/\1#" "$1"; }
cp $P/src/menu_text.hex $P/src/font0.hex $P/gen/*.uc $P/gen/*.hex .
cp $JTCORES/modules/jtframe/hdl/sound/*.hex .
J=$JTCORES/modules/jtframe/hdl
echo "== SDRAM timing calibration (board delays in ns: clock, outputs min..max, data in)"
for d in "0 0.5 1 0" "2 2 5 2" "3 2 6 3" "4 3 8 4" "3 4 9 6"; do
  set -- $d
  iverilog -g2012 -o cal $DEFS -DWL2=8 -DDCLK=$1 -DDOMIN=$2 -DDOMAX=$3 -DDIN=$4 -I$J/inc $(expand $P/sim/cal/files.txt) && vvp -n cal | grep DCLK
done
echo "== 8051 microcode equivalence"
sed 's/^module jt8051_ctrl(/module jt8051_ctrl_dict(/' $P/src/jt8051_patch/jt8051_ctrl.v > ctrl_dict.v
iverilog -g2012 -o ucode -I$P/gen $P/sim/tb_ucode.v ctrl_dict.v $JTCORES/modules/jt8051/hdl/jt8051_ctrl.v && vvp -n ucode | tail -2 | head -1
echo "== Menu text in block RAM against the previous version (17 frames, about 7 minutes)"
iverilog -g2012 -DHDMI_NO_SERIALIZER -o menu $P/sim/menu/tb_menu.v $P/src/tang_video.v $P/sim/menu/tang_video_old.v \
  $P/src/hdmi_lite.v $J/video/jtframe_font.v $J/ram/jtframe_ram.v $P/sim/gowin/gowin_stubs.v && vvp -n menu | grep "menu text:"
echo "== HDMI encoder (UzeTang checker, 768x544 mode)"
iverilog -DHDMI_NO_SERIALIZER -o hdmi $P/sim/hdmi/tb_hdmi.v $P/src/hdmi_lite.v && vvp -n hdmi > /dev/null && python3 $P/sim/hdmi/check_hdmi.py | tail -3
echo "== I2S"; iverilog -g2012 -o i2s $P/sim/tb_i2s.v $P/src/tang_i2s.v && vvp -n i2s | tail -2 | head -1
