#!/usr/bin/env python3
"""Build the SPI-flash ROM image for NanoDeco on the Tang Nano 20K.

Simplest use: point it at the folder with your MAME zips (karnov.zip,
chelnov.zip, wndrplnt.zip). It uses the MRA files bundled in tools/mra (from jotego/jtbin)
to assemble each game's .rom, checks it against the MRA's checksum, and
writes nanodeco_roms.bin:

    python3 tools/mkflash.py --romdir ~/mame/roms
    openFPGALoader --external-flash -o 0x300000 nanodeco_roms.bin

Games whose zip is missing, incomplete or doesn't match the MRA's checksums
are left out (--force includes mismatching ones anyway), and the menu only
lists the games in the image. You can leave games out. You can also use other MRAs (--karnov-mra,
--chelnov-mra, --wndrplnt-mra, e.g. the Japanese sets from jtbin's
mra/_alternatives) or ready-made .rom files (--karnov, --chelnov, --wndrplnt,
with --*-dips/--*-vol).

Flash layout: Karnov at 0x300000, Chelnov at 0x480000, Wonder Planet at
0x600000 (0x180000 bytes each, ending at 0x780000). Each slot starts with
a 16-byte header (must match flash_loader.v):
    0-3   "JTKN"
    4-7   length of the .rom in bytes, big endian
    8-9   DIP switches, little endian (JTFRAME dipsw[15:0])
    10    sound volume (JTFRAME snd_vol)
    11-15 zero
"""
import argparse
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mra2rom  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
FLASH_BASE = 0x300000
SLOTS = {"karnov": 0x300000, "chelnov": 0x480000, "wndrplnt": 0x600000}
SLOT_SIZE = 0x180000
END = 0x780000
BUNDLED_MRA = {
    "karnov": os.path.join(HERE, "mra", "Karnov (US, rev 6).mra"),
    "chelnov": os.path.join(HERE, "mra", "Atomic Runner Chelnov (World).mra"),
    "wndrplnt": os.path.join(HERE, "mra", "Wonder Planet (Japan).mra"),
}
ZIPNAME = {"karnov": "karnov.zip", "chelnov": "chelnov.zip", "wndrplnt": "wndrplnt.zip"}
# Used only with ready-made .rom files and no MRA (values from the MRAs)
DEFAULT_VOL = {"karnov": 0x82, "chelnov": 0x48, "wndrplnt": 0x60}
DEFAULT_DIPS = {"karnov": 0xFFBF, "chelnov": 0xFF7F, "wndrplnt": 0xFF7F}


def header(length, dips, vol):
    return b"JTKN" + struct.pack(">I", length) + struct.pack("<H", dips) + bytes([vol]) + bytes(5)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--romdir", help="folder with the MAME zips (karnov.zip, chelnov.zip, wndrplnt.zip)")
    for g in SLOTS:
        ap.add_argument(f"--{g}", metavar="ROM", help=f"ready-made {g} .rom file instead of building it")
        ap.add_argument(f"--{g}-mra", metavar="MRA", help=f"use this MRA instead of the bundled one")
        ap.add_argument(f"--{g}-dips", metavar="HEX", help="override the DIP switches (hex, 16 bits)")
        ap.add_argument(f"--{g}-vol", metavar="HEX", help="override the sound volume (hex)")
    ap.add_argument("-o", "--output", default="nanodeco_roms.bin")
    ap.add_argument("--force", action="store_true",
                    help="include games whose ROMs don't match the MRA's checksums")
    args = ap.parse_args()

    image = bytearray(b"\xff" * (END - FLASH_BASE))
    used = 0
    problems = 0
    for g, base in SLOTS.items():
        rom_path = getattr(args, g)
        mra = getattr(args, f"{g}_mra") or BUNDLED_MRA[g]
        dips, vol = DEFAULT_DIPS[g], DEFAULT_VOL[g]
        if rom_path:
            data = open(rom_path, "rb").read()
            info = mra2rom.settings(mra)
            dips = info.get("dips", dips)
            vol = info.get("volume", vol)
            src = rom_path
        elif args.romdir:
            if not any(f.lower() == ZIPNAME[g] for f in os.listdir(args.romdir)) and not getattr(args, f"{g}_mra"):
                print(f"{g:8s} skipped: no {ZIPNAME[g]} in {args.romdir}")
                continue
            try:
                data, bad_crc, info = mra2rom.build(mra, args.romdir)
            except mra2rom.MraError as e:
                print(f"{g:8s} SKIPPED: {e}")
                ver = mra2rom.settings(mra).get("mameversion")
                print(f"{'':8s}  The MRA was made for MAME {ver or 'version unknown'}; older sets can lack")
                print(f"{'':8s}  files (older wndrplnt sets have no ea.k14, the MCU program).")
                print(f"{'':8s}  It is left out of the menu.")
                problems += 1
                continue
            dips = info.get("dips", dips)
            vol = info.get("volume", vol)
            src = os.path.basename(mra)
            if bad_crc or not info["md5_ok"]:
                problems += 1
                print(f"{g:8s} {'WARNING' if args.force else 'SKIPPED'}: the assembled ROM does not match the MRA's checksum.")
                print(f"{'':8s}  Your {ZIPNAME[g]} may be a different MAME version or set.")
                if bad_crc:
                    print(f"{'':8s}  Files with an unexpected CRC: {', '.join(dict.fromkeys(bad_crc))}")
                if not args.force:
                    print(f"{'':8s}  It is left out of the menu. Use --force to include it anyway.")
                    continue
        else:
            continue
        if getattr(args, f"{g}_dips"):
            dips = int(getattr(args, f"{g}_dips"), 16)
        if getattr(args, f"{g}_vol"):
            vol = int(getattr(args, f"{g}_vol"), 16)
        if len(data) + 16 > SLOT_SIZE:
            sys.exit(f"{g}: {len(data)} bytes does not fit in the {SLOT_SIZE:#x} byte slot")
        blob = header(len(data), dips, vol) + data
        off = base - FLASH_BASE
        image[off:off + len(blob)] = blob
        used += 1
        print(f"{g:8s} {len(data):#9x} bytes at {base:#08x}  dips={dips:04X} vol={vol:02X}  ({src})")
    if not used:
        sys.exit("nothing to write: give --romdir with karnov.zip, chelnov.zip and/or "
                 "wndrplnt.zip (or --karnov/--chelnov/--wndrplnt .rom files)")
    open(args.output, "wb").write(image)
    print(f"wrote {args.output}; flash it with:")
    print(f"  openFPGALoader --external-flash -o {FLASH_BASE:#x} {args.output}")
    if problems:
        print(f"{problems} problem(s) above: games with missing or wrong ROMs are not in the image"
              f"{' (--force: wrong ROMs were included)' if args.force else ''}.")


if __name__ == "__main__":
    main()
