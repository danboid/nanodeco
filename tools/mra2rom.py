#!/usr/bin/env python3
"""Build a JTFRAME .rom file from an MRA file and MAME ROM zips.

A small pure-Python version of `jtframe mra2rom` (jtcores) for the MRA
features the Karnov/Chelnov MRAs use: <part> from a zip (by CRC, then by
name; offset/length), inline <part> data with repeat, and <interleave>
with byte maps. It follows the same rules as jtframe's mra/mra2rom.go and
checks the result against the MRA's asm_md5.

usage:  mra2rom.py file.mra romdir [out.rom]
"""
import hashlib
import os
import sys
import xml.etree.ElementTree as ET
import zipfile
import zlib


class MraError(Exception):
    pass


def _hexbytes(text):
    return bytes(int(t, 16) for t in (text or "").split())


class ZipSet:
    """The zips named in <rom zip="a.zip|b.zip">, searched in romdir."""

    def __init__(self, names, romdir):
        self.files = []          # (basename, crc, zipfile, info)
        missing = []
        for name in names:
            path = self._find(name, romdir)
            if path is None:
                missing.append(name)
                continue
            zf = zipfile.ZipFile(path)
            for info in zf.infolist():
                if not info.is_dir():
                    self.files.append((os.path.basename(info.filename).lower(), info.CRC, zf, info))
        if not self.files:
            raise MraError(f"cannot find {' or '.join(names)} in {romdir}")
        self.missing = missing

    @staticmethod
    def _find(name, romdir):
        if os.path.isfile(os.path.join(romdir, name)):
            return os.path.join(romdir, name)
        for f in os.listdir(romdir):          # case-insensitive match
            if f.lower() == name.lower():
                return os.path.join(romdir, f)
        return None

    def read(self, part):
        crc = part.get("crc")
        name = (part.get("name") or "").lower()
        hit = None
        if crc:
            want = int(crc, 16)
            hit = next((f for f in self.files if f[1] == want), None)
        if hit is None:
            hit = next((f for f in self.files if f[0] == name), None)
        if hit is None:
            raise MraError(f"cannot find {part.get('name')} (crc {crc}) in the zip files")
        data = hit[2].read(hit[3])
        off = int(part.get("offset", "0"), 0)
        ln = int(part.get("length", "0"), 0)
        end = len(data) if ln == 0 or ln > len(data) else ln + off
        return data[off:end], hit[1] == (int(crc, 16) if crc else hit[1])


def _interleave(node, zs, bad_crc):
    width = int(node.get("output"), 0) >> 3
    fingers = []
    for p in node.findall("part"):
        data, ok = zs.read(p)
        if not ok:
            bad_crc.append(p.get("name"))
        m = p.get("map")
        fingers.append({"data": data, "map": m, "step": max(int(c) for c in m), "pos": 0})
    sel = []
    for j in range(width):
        sel.append(next(k for k, f in enumerate(fingers) if f["map"][j] != "0"))
    out = bytearray()
    while True:
        for j in range(width - 1, -1, -1):         # rightmost map character first
            f = fingers[sel[j]]
            out.append(f["data"][f["pos"] + int(f["map"][j]) - 1])
        done = False
        for f in fingers:
            f["pos"] += f["step"]
            if f["pos"] >= len(f["data"]):
                done = True
        if done:
            return bytes(out)


def settings(mra_path):
    """DIP switch defaults and sound volume from an MRA (no zips needed)."""
    root = ET.parse(mra_path).getroot()
    info = {"mameversion": root.findtext("mameversion")}
    # core settings ROM (index 1): byte 1 is the sound volume in jtcores MRAs
    core = next((r for r in root.findall("rom") if r.get("index") == "1"), None)
    if core is not None:
        cb = b"".join(_hexbytes(p.text) for p in core.findall("part") if not p.get("name"))
        if len(cb) >= 2:
            info["volume"] = cb[1]
    sw = root.find("switches")
    if sw is not None and sw.get("default"):
        raw = [int(x, 16) for x in sw.get("default").replace(" ", "").split(",") if x] + [0xFF]
        info["dips"] = raw[0] | (raw[1] << 8)
    return info


def build(mra_path, romdir):
    """Return (rom bytes, md5 matches?, list of files whose CRC differed, info)."""
    root = ET.parse(mra_path).getroot()
    rom = next(r for r in root.findall("rom") if r.get("index") == "0")
    zs = ZipSet(rom.get("zip", "").split("|"), romdir)
    bad_crc = []
    out = bytearray()
    for node in rom:
        if node.tag == "part":
            if node.get("name"):
                data, ok = zs.read(node)
                if not ok:
                    bad_crc.append(node.get("name"))
                out += data
            else:
                out += _hexbytes(node.text) * int(node.get("repeat", "1"), 0)
        elif node.tag == "interleave":
            out += _interleave(node, zs, bad_crc)
    for patch in rom.findall("patch"):
        off = int(patch.get("offset"), 0)
        data = _hexbytes(patch.text)
        out[off:off + len(data)] = data
    md5 = hashlib.md5(out).hexdigest()
    want = rom.get("asm_md5")
    info = {
        "setname": root.findtext("setname"),
        "name": root.findtext("name"),
        "md5": md5,
        "md5_ok": (want is None or want == "None" or want == md5),
    }
    info.update(settings(mra_path))
    return bytes(out), bad_crc, info


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    data, bad, info = build(sys.argv[1], sys.argv[2])
    out = sys.argv[3] if len(sys.argv) > 3 else info["setname"] + ".rom"
    open(out, "wb").write(data)
    print(f"{out}: {len(data):#x} bytes, md5 {info['md5']} "
          f"{'matches the MRA' if info['md5_ok'] else 'DOES NOT match the MRA'}")
    if bad:
        print("files with a different CRC than the MRA expects:", ", ".join(dict.fromkeys(bad)))


if __name__ == "__main__":
    main()
