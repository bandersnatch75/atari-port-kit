#!/usr/bin/env python3
"""Beast 030 (Atari Falcon030 and TT030): makes the game's data files from your own copy of the game, on a PC or a
Mac (the same as INSTALL.PRG on the Atari, in about a minute).

Usage: install_pc.py <folder of your disks> <folder of the game> [picture of the painting]

  folder of your disks  two IPF images (DISK1.IPF, DISK2.IPF), or the files of a WHDLoad install (Init, Disk.1,
                        Disk.2); the US (NTSC) and the European (PAL, SPS 1357) releases are recognised
  folder of the game    where the .DAT files are written, next to BEAST030.PRG
  picture               optional: your own picture of the painting of the introduction (PNG, JPEG, BMP...: brought
                        to 640 x 400), instead of the 16-colour one of the disks

Needs Python 3 with numpy and pillow (pip install numpy pillow).

The chain is the one of INSTALL.PRG (docs/sources-inventory.md): the disks read in memory (disks.py: the 28 states,
the files of the game), the recipes run by the Python engine (recipe_engine.py, bytecode data/recipe_pc.lzb: our
operations, no value of the original), each output checked (data/packs.json), the packets laid out (pack.py) and
compressed (lzb.py) as tools-py/pack.py does it. Files written into a working folder, moved at the end only.
"""
import json
import os
import shutil
import struct
import sys
import tempfile
import time
import types

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.dirname(HERE)


def data_dir():
    """data/ of the converter's folder (scripts/byod-kit.sh), or build/data of the repository."""
    for d in (os.path.join(ROOT, "data"), os.path.join(ROOT, "build", "data")):
        if os.path.exists(os.path.join(d, "recipe_pc.lzb")):
            return d
    sys.exit("Stopped: data/recipe_pc.lzb is missing (run the folder made by scripts/byod-kit.sh)")


def step(text):
    print(f"  {text}...", flush=True)


def checksum(d):
    """rol.l #5 + byte (packs_table.checksum, cv_sums of the installer)."""
    c = 0
    for b in d:
        c = (((c << 5) | (c >> 27)) + b) & 0xFFFFFFFF
    return c


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__.split("The chain")[0])
    t0 = time.time()
    folder, game = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    picture = os.path.abspath(sys.argv[3]) if len(sys.argv) > 3 else None
    try:
        import numpy                         # noqa: F401
        import PIL                           # noqa: F401
    except ImportError as e:
        sys.exit(f"Stopped: {e.name} is missing (pip install numpy pillow)")
    if not os.path.isdir(folder):
        sys.exit(f"Stopped: {folder} is not a folder")
    if picture and not os.path.exists(picture):
        sys.exit(f"Stopped: {picture} not found")
    import disks
    import lzb
    import pack
    import recipe_engine
    import shift_gen
    data = data_dir()
    table = json.load(open(os.path.join(data, "packs.json")))

    step("Reading the disks")
    try:
        d = disks.read_folder(folder)
        print(f"  Release: {d.name}")
        disks.check(d)
        bmp = None
        if picture:
            import painting
            try:
                bmp = painting.bmp(painting.example(picture))
            except Exception as e:
                sys.exit(f"Stopped: {os.path.basename(picture)} is not a picture ({e})")
        step("The 28 states of the game")
        src = disks.sources(d, bmp)
    except disks.BadDisks as e:
        sys.exit(f"Stopped: {e}")

    step("Running the recipes")

    raw = lzb.unpack_in_place(open(os.path.join(data, "recipe_pc.lzb"), "rb").read())
    recipe = types.SimpleNamespace(code=list(struct.unpack(f">{len(raw) // 2}H", raw)),
                                   names=open(os.path.join(data, "recipe_names.txt")).read().split())
    outs = recipe_engine.run(recipe, src)
    bad = []
    for n, (s, length) in table["sums"].items():
        o = outs.get(n)
        if o is None:
            bad.append(n)
            continue
        c = pack_compact(shift_gen, n, bytes(o))
        if n in ("sound_plain", "sound_jetpack"):
            c = c[:-2]
        if (checksum(c), len(c)) != (s, length):
            bad.append(n)
    if bad:
        sys.exit(f"Stopped: {len(bad)} files of the game are not the expected ones ({', '.join(bad[:5])}): "
                 "nothing written")
    if bmp is None:                              # without your picture: the painting of the disks, at its place
        for a, b in table["player"]:
            outs[a] = outs[b]

    step("Packing the files")
    os.makedirs(game, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="beasttmp", dir=game)
    try:
        written = []
        for nme, files in table["packets"]:
            contents = [bytes(outs[f]) for f in files]
            _, _, raw, *_ = pack.layout([os.path.basename(f) for f in files], contents)
            z = lzb.compress(raw)
            open(os.path.join(tmp, nme + ".DAT"), "wb").write(z)
            written.append((nme + ".DAT", len(z)))
            print(f"    {nme}.DAT ({len(z) // 1024} KB)", flush=True)
        sky, k = bytes(outs[table["sky"]]), table["sky_codes"]
        z = lzb.compress(sky[:-k]) + sky[-k:]
        open(os.path.join(tmp, "SKY4.DAT"), "wb").write(z)
        written.append(("SKY4.DAT", len(z)))
        for nme, _ in written:
            os.replace(os.path.join(tmp, nme), os.path.join(game, nme))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    total = sum(n for _, n in written)
    print(f"Done in {time.time() - t0:.0f} s ({len(written)} files, {total // 1024} KB): copy them next to "
          "BEAST030.PRG. Your disks' files are no longer needed.")


def pack_compact(shift_gen, n, d):
    """An output in its compact format (packs_table.squeeze: without the shifted versions)."""
    keep = bytearray(d)
    for a, b, c, e in reversed(shift_gen.holes(shift_gen.blocks_file(os.path.basename(n), d))):
        for k in range(c - 1, -1, -1):
            del keep[a + k * e:a + k * e + b]
    return bytes(keep)


if __name__ == "__main__":
    main()
