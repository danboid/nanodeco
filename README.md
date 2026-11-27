# NanoDeco

NanoDeco is a port of Jotego's **jtkarnov** MiSTer core (from
[jtcores](https://github.com/jotego/jtcores)), which enables playing
Data East's *Karnov*, *Chelnov* and *Wonder Planet* arcade games on the
Sipeed Tang Nano 20K.

<img src="karnov-cab.jpg" alt="Karnov arcade cabinet" />

<img src="chelnov-cab.jpg" alt="Chelnov arcade cabinet" />

<img src="karnov-PCB.jpg" alt="Karnov PCB" />

## Features

* an on-screen menu to pick **Karnov**, **Chelnov** or **Wonder Planet**;
* ROMs loaded from the board's SPI flash into the embedded SDRAM;
* **SNES controllers on the same pins as SNESTang/NESTang**, read with
  UzeTang's pad scanner;
* HDMI output at standard **640x480, 60 Hz** with 48 kHz audio, using
  UzeTang's `hdmi_lite` encoder (see "Video" below);
* the same sound on the board's MAX98357A speaker amplifier;
* status LEDs to help find problems on the board.

**Status: Karnov and Chelnov run on the board** with picture and sound
(HDMI audio confirmed). Wonder Planet support is new in this build and has
not been tried on the board yet (see "Wonder Planet" below). The long-running black/garbage screen on earlier builds
was the SDRAM data bus: Yosys silently turned JTFRAME's tri-state data
output into an always-driven output, so every SDRAM read returned the
FPGA's own last write data (see patch 8 under "Patches"). See "What has and
hasn't been verified" below.

The game logic is unmodified jtcores. This repository has the Tang board
layer, the JTFRAME-generated glue, and a few small, documented patches.

## Hardware

| Function | Tang Nano 20K pins | Notes |
|---|---|---|
| SNES pad 1 | strobe 28, clock 27, data 25 | same as SNESTang/NESTang |
| SNES pad 2 | strobe 29, clock 26, data 30 | same as SNESTang/NESTang |
| HDMI | on-board connector (33-40) | |
| Speaker | PA_EN 51, DIN 54, WS 55, BCK 56 | on-board MAX98357A, pins from Sipeed's audio example |
| SPI flash | on-board (59-63) | MSPI pins used as GPIO after configuration |
| LEDs | 15-20 | see "Status LEDs" |

The pad pins and pull-ups are the same as in SNESTang and
[UzeTang](https://github.com/danboid/UzeTang).

**A PCB with two SNES controller ports:** UzeTang has an
[experimental PCB](https://github.com/danboid/UzeTang/tree/main/PCB) for
the Tang Nano 20K that fits the Uzebox 3D-printed case. It uses the same
controller pins as NanoDeco (pad 1: latch 28, clock 27, data 25; pad 2:
latch 29, clock 26, data 30), so it should work with NanoDeco too. It hasn't
been tested yet, by UzeTang or with NanoDeco, so build it at your own risk.

Controls (the same buttons in all three games). On Chelnov, SELECT goes to
the game's second coin slot: its first slot can only be set to give 2 or
more credits per coin (the default DIP setting is 1 coin = 2 credits), the
second one defaults to 1 coin = 1 credit.

| SNES | Karnov, Chelnov | Wonder Planet |
|---|---|---|
| D-pad | move | move |
| B | shoot | fire |
| A | jump | bomb |
| Y | twist | - |
| SELECT | coin | coin |
| START | start | start |
 In the menu, UP/DOWN chooses the game and A or START loads it.
In a game, hold **SELECT+START for 2 seconds** to go back to the menu.

## SDRAM timing

The SDRAM clock pin runs at a fixed 180 degrees, and the controller takes
read data on the falling clock edge, which is the SDRAM's own clock edge.
That is the textbook CAS-latency-2 sampling point and, in `sim/cal`, works
for any total FPGA-to-SDRAM-and-back delay from 0 to about 15 ns.

`src/sdram_cal_sweep.v` is a power-up calibration that tests all 16 clock
phases and uses the middle of the passing ones. Test build 6 (no sound) used
it and both games ran. It no longer fits together with the sound, so this
build uses the fixed setting (`src/sdram_cal.v`). Earlier builds reported
that every phase passed: that was the tri-state bug in patch 8 (the reads
returned the data the FPGA had just written), so those results meant
nothing.

## Status LEDs

The six LEDs next to the USB connector, numbered from pin 15:

| LED | Pin | On means |
|---|---|---|
| 0 | 15 | loading a game from flash |
| 1 | 16 | a game is running |
| 2 | 17 | blinks (about 0.5 s on, 0.5 s off) while the game's video timing runs |
| 3 | 18 | the 68000 read its program from the SDRAM in the last frame |
| 4 | 19 | the game drew something that isn't black in the last frame |
| 5 | 20 | always on (fixed SDRAM timing, see "SDRAM timing") |

If a game shows a black screen, LEDs 2-4 say where it stops. For example,
LED 3 off means the 68000 isn't running its program; LED 4 on with a black
picture means the game is drawing but the picture is lost on the way to the
HDMI output.

## Quick start (no building needed)

You need:

* **Python 3** (nothing else to install for the ROM step);
* **openFPGALoader** (to write to the Tang Nano 20K);
* your own MAME ROM sets **`karnov.zip`**, **`chelnov.zip`** and/or
  **`wndrplnt.zip`**.

You do not need jtcores, jtframe or any FPGA tools for this.

1. **Make the ROM image** from your zips. `tools/mkflash.py` uses the MRA
   files in `tools/mra/` (from jotego/jtbin) to assemble each game, checks
   the result against the MRA's checksum, and adds the default DIP
   switches and volume:

   ```sh
   python3 tools/mkflash.py --romdir /path/to/folder/with/the/zips
   ```

   It writes `nanodeco_roms.bin`. You don't need all three games. A game is
   left out of the image if its zip is missing, if a file is missing from
   the zip, or if a file's CRC or the assembled ROM's checksum doesn't match
   the MRA (your zip is then from a different MAME version or set; the MRAs
   are for MAME 0.282). `--force` includes mismatching games anyway.

   At power-up NanoDeco reads the header of each game slot in flash, and
   the menu only lists the games it finds there. If there are none, the
   menu says so.

2. **Write the ROM image** to the board's flash at 0x300000:

   ```sh
   openFPGALoader -b tangnano20k --external-flash -o 0x300000 nanodeco_roms.bin
   ```
   
   Under older versions of openFPGALoader there is no need for the `-b tangnano20k` parameter.

3. **Write the bitstream** (the prebuilt one, or your own build):

   ```sh
   openFPGALoader -b tangnano20k -f prebuilt/nanodeco.fs
   ```

   Steps 2 and 3 can be done in either order. Each only needs repeating if
   that part changes.

Flash layout: bitstream at 0 (about 0.9 MB), Karnov at 0x300000, Chelnov
at 0x480000, Wonder Planet at 0x600000, 1.5 MB each, ending at 0x780000.
Each game slot starts with a 16-byte header (length, DIP switches, volume)
that the FPGA's loader reads.

### Wonder Planet

* **You need a current MAME set.** Wonder Planet's protection
  microcontroller program (`ea.k14`) was dumped later than the rest of the
  game, so older `wndrplnt.zip` sets don't have it, and the game can't run
  without it. `mkflash.py` says so if it's missing. The bundled MRA is for
  MAME 0.282.
* **It's a vertical game, and NanoDeco shows it sideways.** The arcade
  machine had its monitor turned on its side. MiSTer rotates the picture
  with a frame buffer; NanoDeco has no room for one (the FPGA is full), so
  the picture comes out rotated by 90 degrees. Turn the display on its side,
  or play it sideways.
* The core detects Wonder Planet from its ROM by itself (Jotego's
  `wndrplnt` flag in `jtkarnov_game.v`); it uses the same bitstream.

## Building the bitstream yourself (optional)

The build needs Jotego's **jtcores** repository, which has the game logic,
at the commit this port was made against. It's about 490 MB. Only three
submodules are needed:

```sh
git init jtcores && cd jtcores
git remote add origin https://github.com/jotego/jtcores.git
git fetch --depth 1 origin 3d9e0db6ea7dfbd69b46976a2321387ba4b2cda7
git checkout FETCH_HEAD
git submodule update --init --depth 1 modules/fx68k modules/jt12 modules/jtopl
git -C modules/jt12 submodule update --init --depth 1 jt49
cd ..
```

The JTFRAME files that are normally generated with Jotego's `jtframe`
command-line tool are already in `gen/`, so you don't need to build it.

**Open-source flow.** It takes about 30-40 minutes. The design is close to
what nextpnr can place: with some placer seeds it stalls or stops with
"Unable to find legal placement". `build_oss.sh` uses seed 16, which worked
for the prebuilt bitstream; set `SEED=` to try others. It packs the bitstream through UzeTang's
`tools/gowin_pack_bank33.py`; see "SNES pads and the open-source flow"
below.

```sh
pip install yowasp-yosys yowasp-nextpnr-himbaechel-gowin apycula==0.35   # or native tools
JTCORES=$PWD/jtcores ELAB_ONLY=1 nanodeco/build/build_oss.sh   # 2-minute check that all files are found
JTCORES=$PWD/jtcores nanodeco/build/build_oss.sh               # -> nanodeco/build/work/nanodeco.fs
```

Keep jtcores somewhere under your home folder: the YoWASP (WebAssembly)
builds of the tools can't read files in `/tmp`.

**Gowin EDA:** `cd nanodeco && JTCORES=/path/to/jtcores gw_sh build/gowin.tcl`. This is
**untested**. It uses `src/tangnano20k.cst` (ELVDS HDMI buffers and
`BANK_VCCIO=3.3`, as SNESTang and UzeTang do) and passes the JTFRAME macros
as a header compiled first. That relies on Gowin treating all files as one
compilation unit. If it doesn't, the macros in `build/defines.txt` must be
set in the project. UzeTang's README has notes on running `gw_sh` headless.

`TANG_TLVDS` (set by `build_oss.sh`) uses TLVDS_OBUF for HDMI, because
Apicula treats pins 33-40 as true-LVDS pins. The Gowin flow uses ELVDS.

### SNES pads and the open-source flow

These two fixes come from UzeTang, which had the same controller problems:

* **Pad scanner** (`src/snes_pad.v`, UzeTang's `snes_pad_scan`): it polls
  every 4 ms and lets each bit settle for 60 us, where NESTang's
  `controller_snes` uses 6 us. A new state is only accepted when two scans
  in a row agree. With fast timing, some pads and adapters let a pressed
  bit leak into the next one.
* **Bitstream packing** (`tools/gowin_pack_bank33.py`): the pad pins 25-30
  share I/O bank 5 with the HDMI pins. With true-LVDS outputs in the bank,
  Apicula's `gowin_pack` sets the bank and the pad data inputs differently
  from the Gowin IDE, and the pad data then reads wrongly: every pressed
  button also shows up as the next one, B reads as held, and START reads as
  START+UP. The wrapper keeps the bank at 3.3 V and sets those fuses as
  Gowin does. It needs Apicula 0.35.

## Resource use (open-source flow, `build_oss.sh`)

| Resource | Used | Available | Use |
|---|---|---|---|
| LUT4 | 15,315 | 20,736 | 74% |
| ALU | 2,616 | | (shares LUT sites: ~85% combined) |
| Flip-flops | 8,453 | 15,552 | 54% |
| Block RAM | 40 | 46 | 87% |
| Multipliers 18x18 / 9x9 | 6 / 1 | 48 / 96 | |
| PLLs | 2 | 2 | |

Timing (nextpnr, every clock constrained to 48 MHz):

| Clock | Needs | Achieves |
|---|---|---|
| clk (whole game, SDRAM) | 48 MHz | 64.1 MHz |
| HDMI pixel | 25.2 MHz | 121.3 MHz |

nextpnr reports small hold-time warnings (worst -0.12 ns) between the
68000's nanocode address registers and the block RAM next to them, as in
the earlier builds that ran on the board.

With the sound included the design is right at what nextpnr's placer can
handle. For the previous build seeds 1-5 and 7 failed with "Unable to find
legal placement" and seed 6 worked; for the three-game build seeds 6 and 9
failed and seed 8 worked; for this one seeds 8, 10, 11, 13 and 14 failed and
seed 16 worked. If you change the design, expect to try several seeds.

## How it works

`src/nanodeco.v` is the top level.

* **Clocks** (`tang_pll.v`): PLL A makes 48 MHz for the game and SDRAM, a
  copy for the SDRAM clock pin whose phase is set at run time (the PLL's
  dynamic phase inputs, fixed at 180 degrees by `sdram_cal.v`). PLL B
  makes 126 MHz, divided by 5 to a 25.2 MHz pixel clock. Both come from the
  27 MHz crystal, so 25.2 MHz / 48 MHz is exactly 21/40.
* **One clock for the whole game.** JTFRAME cores run the MCU, sound CPU and
  FM chips from a separate 24 MHz clock (`clk24`) and pass signals between it
  and the 48 MHz clock without synchronisers. That is safe on MiST/MiSTer,
  where both are PLL outputs with aligned edges. On the Tang the 24 MHz clock
  would come from the PLL's divider output, whose edges aren't guaranteed to
  line up, and nextpnr doesn't check the paths between the two clocks. So
  `clk24` is connected to the 48 MHz clock, and the two clock-enable
  generators for that part of the game in `gen/jtkarnov_game_sdram.v` divide
  by twice as much (8 MHz MCU, 6 MHz sound CPU, the same as before).
* **Video** (`tang_video.v`): standard 640x480 at 60 Hz (800x525 total,
  CEA-861 VIC 1, a mode every HDMI display must accept). The arcade picture
  is 256x240 at 57.44 Hz (6 MHz pixels, 384x272 total). Rather than add a
  frame buffer, the game's pixel clock enable is raised to 6.267 MHz
  (48 MHz x 408/3125), which makes the arcade frame exactly as long as the
  HDMI frame. The arcade lines then arrive a little faster than HDMI reads
  them (one per two HDMI lines), and a 16-line buffer covers the difference.
  The picture is scaled 2.5x across (pixels 3, 2, 3, 2... wide) and 2x down,
  so it fills the 4:3 screen as on the arcade monitor.

  The trade-off: the game runs 4.4% faster than the arcade, because the game
  logic runs once per frame. The CPUs and sound chips keep their own clocks,
  so music pitch is unchanged. SNESTang does much the same (it speeds the
  SNES up slightly and pauses it once per frame).

  Why not a full frame buffer: a 256x240 frame in 12-bit colour is 737 kbit,
  but the GW2AR-18 has 828 kbit of block RAM in total and the game already
  uses most of it. NESTang keeps its frame in block RAM because the NES only
  has 64 colours (6 bits per pixel). A frame buffer in SDRAM would compete
  with the game for the SDRAM and need more logic, and the core already uses
  73% of the logic and is close to what the placer can handle. It would also
  repeat a frame about 2.5 times a second, which shows as judder in
  scrolling.
* **HDMI** (`hdmi_lite.v`): UzeTang's plain-Verilog HDMI encoder, retimed for
  this mode. It sends AVI (VIC 1) and Audio InfoFrames, Audio Clock
  Regeneration (N 6144, CTS 25200) and 48 kHz audio packets. Plain Verilog
  means the same encoder works in Gowin EDA, Yosys and Icarus.
* **SDRAM** (`tang_sdram.v`): JTFRAME's own `jtframe_sdram64` controller on the
  low 16 bits of the 32-bit embedded SDRAM. Addresses are remapped to the
  2048-row x 256-column geometry, which gives 1 MB per bank. The work RAM
  offset moves from 0x100000 to 0x40000 words to fit.
* **SDRAM timing**: the controller takes read data on the falling clock
  edge, half a cycle earlier than JTFRAME normally does with a 180-degree
  SDRAM clock. In `sim/cal` this works for any total board delay from 0 to
  about 15 ns, where the rising edge only works up to about 5 ns. See
  "SDRAM timing" above.
* **Loader** (`flash_loader.v`): SPI READ at 12 MHz into JTFRAME's download
  port, about 1 second per game.
* **Menu**: text overlay drawn with JTFRAME's 8x8 font.
* **Audio**: the game's mix goes to HDMI (48 kHz) and, through
  `tang_i2s.v`, to the on-board amplifier (16-bit I2S at 46.875 kHz).
  The three sound chips are mixed by `src/nd_mix.v` (see patch 10).

### Patches to upstream code (all in this repository)

1. **jt8051 microcode** (`src/jt8051_patch/jt8051_ctrl.v`,
   `gen/jt8051_dict.vh`). The generated 32768x48 microcode ROM is about
   1.5 Mbit, more than the chip's whole block RAM. It has only 173 distinct
   words, so it is stored as a per-routine base table (logic), a packed index
   (block RAM) and a dictionary (block RAM). It is read starting from the next
   micro-address, so outputs are valid one clock after each clock enable.
   This is exact only when clock enables are at least 3 cycles apart, which
   holds for the MCU here (8 MHz from 24 MHz). `sim/tb_mcu.v` ran the
   original and patched 8051 side by side on 4 random 4 kB programs:
   800,000 CPU cycles, no mismatch. With 2-cycle spacing it does diverge.
   `tools/compact_8051_ucode.py` regenerates the files.
2. **Main CPU ROM cache removed**: `cache_size: 1kB` was dropped from
   `cores/karnov/cfg/mem.yaml` before generating
   `gen/jtkarnov_game_sdram.v`. This saved about 1,500 LUTs plus LUT-RAM
   and was what made the design fit. JTFRAME's 68000 clock-enable recovers
   lost cycles, but 68000 ROM access is slower than on MiSTer. Watch for
   slowdowns.
3. `fx68k.sv` (Yosys only; Gowin and Quartus synthesis don't need these):
   * `typedef struct` changed to `typedef struct packed`.
   * **The fix for the black screen.** A few lines in the address unit were
     wrapped in `// synthesis translate_off` / `translate_on`. Yosys skips
     the code between those comments but still runs the `` `define`` inside
     them, so it dropped the `auResult` wire while keeping the code that uses
     it. On the chip the address calculation was always zero: the 68000 read
     its reset vector and never got any further. The comments are removed;
     both versions of the code compute the same sum.
     `sim/netlist/run_fx68k_eq.sh` runs the synthesised 68000 netlist next
     to the reference RTL on Karnov's program and compares every bus signal
     on every clock: before the fix they differ at the second bus access,
     after it they agree over 223,000 bus cycles (with interrupts).
4. `jtframe_ramslot_ctrl.v`: a loop with a variable bound rewritten (Yosys).
   `jtframe_rpwp_ram.v`: Intel `m9k` RAM-style hint replaced.
5. `jtframe_sdram64.v` / `jtframe_board_sdram.v`: an extra `dq_neg` input
   that takes read data from a falling-edge register, half a cycle earlier
   (always on here). The controller runs with `SHIFTED=0`
   (`JTFRAME_180SHIFT=0`), as on MiST.
6. Removed to make room for the working 68000:
   * `src/jt8051_patch/jt8051_serial.v`: the MCU's serial port is a stub
     that stays idle. Neither game's MCU program touches the serial port
     registers (SCON/SBUF, SFRs 98h/99h, or their bits).
   * `jtframe_ioctl_dump` in `gen/jtkarnov_game_sdram.v` is replaced by the
     direct connections it makes when no RAM dump is running (the dump is
     for saving RAM through MiSTer's download port).
7. `gen/jtkarnov_game_sdram.v`: the `clk24` clock-enable generators divide
   by 6 and 8 instead of 3 and 4, because `clk24` is 48 MHz here (see "One
   clock for the whole game").

8. **The fix that made the games run** (`jtframe_sdram64.v`): JTFRAME drives
   the SDRAM data pins with `dq_pad <= wr_cycle ? data : 16'hzzzz;`. Quartus
   turns that into a tri-state output with a registered enable. Yosys cannot
   register a `z`, so it made the pins always driven, and read the "input"
   from the same register. Every SDRAM read then returned the FPGA's own last
   write data: zero for the read-only game banks, and, while loading, the
   very data being checked. The output data and output enable are now
   separate registers (`assign sdram_dq = dq_oe ? dq_pad : 'z`). The
   simulations didn't show it because JTFRAME uses a separate data-in path
   under Verilator. It was found by recording the 68000's first bus cycles
   on the board: every read, including the reset vector, returned 0000.
9. **8051 microcode index in 2048x9 block RAMs** (`src/nd_rom9.v`,
   `tools/mkrom9.py`, `gen/pidx9_*.hex`): Yosys put this initialised
   4096x8 ROM in the block RAM's 4-bit mode, which has not been checked on
   the board; the 9-bit mode it uses now is the one the menu font uses. It
   takes the same two block RAMs. (While chasing the black screen, test
   builds also moved the 68000 microcode into 9-bit blocks. That wasn't the
   cause and has been undone to save block RAM: the board traces showed the
   68000's microcode in its 18/36-bit blocks working correctly.)

10. **Sound mixer** (`src/nd_mix.v`, `NANODECO_LEANMIX`): JTFRAME's
    `jtframe_rcmix` is replaced by a smaller mixer with the same channel
    gains (OPN and OPL 0.70, PSG 1.00), the same DC removal on the PSG, the
    global volume from the ROM header, saturation, and 192 kHz sample rate.
    It leaves out rcmix's 19.9 kHz output low-pass and its VU/peak outputs
    (the per-channel filters are unused in this core). This saves enough
    logic for the design to place with the sound included. Remove
    `NANODECO_LEANMIX` from `build/defines.txt` to use rcmix.

`gen/` also holds files generated by `jtframe mem karnov --target mist
--nodbg` and `jtframe ucode` (65c02 and jt8051).

## What has and hasn't been verified

On hardware (user reports):

* the menu shows on a portable HDMI display and on a Samsung LE26C450 TV
  (640x480 60 Hz), and the SNES pad works in it;
* test build 6 (SDRAM tri-state fix, patch 8): **Karnov and Chelnov both
  run with a correct picture.** That build had no sound, to leave room for
  diagnostics;
* earlier builds: black screen or garbage stripes after loading, all
  explained by patch 8 (the CPU read zeros instead of its program).

Not yet tested on the board: this build, with sound (the sound CPU, the
YM2203/YM3526 and the MCU's coin/sound handling).

In simulation (`JTCORES=... sim/run_sims.sh` runs the Icarus tests;
`JTCORES=... sim/vtop/run.sh nanodeco_roms.bin` runs the full system):

* **Full system with the real game** (`sim/vtop`, Verilator, needs your
  `nanodeco_roms.bin`): menu, START, the flash
  loader copying the real Karnov image into an SDRAM model, then the game
  running. The 68000 reaches the high-score screen and then the title screen
  (`sim/sim_karnov_title.png`, game frame 320) at the same points as
  Jotego's own simulation of the stock core. `WNDRPLNT=1` selects the third
  menu entry instead. Chelnov (`CHELNOV=1`) reaches
  its title screen too (`sim/sim_chelnov_title.png`). With `COIN=1` the
  testbench inserts a coin at game frame 10; the sound chips then produce
  output through the new mixer (patch 10). The SDRAM model there
  returns read data 6 ns after its clock edge.
* **SDRAM timing calibration** (`sim/cal`, Icarus): JTFRAME's controller and
  the calibration against an SDRAM model with tAC/tOH and board delays,
  where signals are undefined while they may be changing. With the old fixed
  180-degree setting, reads fail once the delays add up to more than about
  5 ns. Now a good window of 7 to 12 phases is found for every delay set
  tried.
* **HDMI encoder** (`sim/hdmi`, UzeTang's checker): sync timing, data
  islands, InfoFrames, ACR and audio samples decoded as a sink would.
* **The whole synthesised game** (Yosys netlist of `jtkarnov_game_sdram`
  with block RAM and multiplier models from `sim/netlist/gw_models.v`, the
  board layer as RTL, real Karnov ROMs): reaches the high-score screen like
  the RTL simulation. (It could not show the SDRAM tri-state bug: the SDRAM
  controller is outside that netlist.)
* **The synthesised 68000** (`sim/netlist`, Yosys + Verilator): see patch 3
  under "Patches to upstream code". Why the full-system simulation above
  didn't catch the bug: it simulates the source code, where `auResult` is
  defined.
* **I2S framing** (`tb_i2s.v`) and **8051 microcode equivalence**
  (`tb_ucode.v`, `tb_mcu.v`).

## Credits and licences

* Tang Nano port: Dan MacDonald (also shown at the bottom of the menu).
* jtcores / JTFRAME, jt8051, jt680x, jt12, jtopl: Jose Tejada (Jotego), GPL-3.0.
* fx68k: Jorge Cwik.
* From [UzeTang](https://github.com/danboid/UzeTang) (GPL-3.0):
  `src/hdmi_lite.v` (retimed; the horizontal/vertical region tests are
  registered flags instead of comparators, to save carry chains: the TMDS
  output in simulation is bit-identical), `src/snes_pad.v` (`snes_pad_scan`),
  `tools/gowin_pack_bank33.py`, and the HDMI checker in `sim/hdmi`.
* `tools/mra/*.mra`: from [jotego/jtbin](https://github.com/jotego/jtbin), GPL-2.0.
* Tang Nano 20K pinout and PLL/HDMI approach: NESTang / SNESTang (nand2mario).
* Everything else in this repository: GPL-3.0.
