#!/usr/bin/env python3
"""The player's disks -> the sources of the recipes (recipe_engine.run), in memory, without an emulator: the
conversion on a PC or a Mac (tools-py/install_pc.py, "bring your own disks", docs/sources-inventory.md).

Transcription of src/convert.i (cv_edition, cv_mem, cv_entry, cv_state, cv_ntsc, cv_zone10), taken from
beast-ste (tools-py/disques.py, branch byod, itself from convert.i): same tables of ours (state_loads.json,
pal_map.json). Only the unpacker of the original (sub_28960) works in place: its output overlaps the start of the
packed data, a "clean" unpacking differs there.

Sources: two IPF images (ipf.py), or the files of a WHDLoad install (Init, Disk.1, Disk.2); US (NTSC) or European
(PAL, SPS 1357) release, recognised by the length of their tracks. Other disks (damaged, cracked, another release)
are refused: they would not give the game (fingerprint of ours, FINGERPRINTS).

Usage: disks.py <folder of the disks>   (release and fingerprint)
"""
import hashlib
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ipf  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
TRACK_NTSC, TRACK_PAL = 0x190C, 6200
TABLE_NTSC, TABLE_PAL = 0x385B0, 0x385A6      # table of the game's files: 44 entries {offset, size}
ENTRIES = 44
BOOT = 0x126                                  # Init + $126: the code the bootblock unpacks at $8
LOADER_NTSC, LOADER_PAL = 0, 0xD4             # the loader, packed, in Disk.1
LOADER_ADR, LOADER_TABLE = 0x68000, 0x69200   # the loader in memory and its table of 8 files
# the 8 files of the loader, in its order (= recipe_engine.LOADER after the loader itself)
PIECES = [(0x500, "000500_code_intro.bin"), (0x6C780, "06c780_intro_2.bin"), (0x763C0, "0763c0_intro_image.bin"),
          (0x6C780, "06c780_intro_4.bin"), (0x32000, "032000_brut_128k.bin"), (0x1E986, "01e986_jeu_code.bin"),
          (0x27620, "027620_jeu_2.bin"), (0x58F00, "058f00_jeu_3.bin")]
BUFFER = 0x40000                              # largest unpacked size of a file (CV_TMP_SIZE)
SIGNATURE = 43                                # entry $38708: the signature of the disk
PF2_FILE, PF1_FILE = 2, 1                     # entries $385c0 and $385b8: playfield 2, wall and fence of the plain
PAL_OFFSETS = {1: (-0xC1C0, 0), 2: (0, -0xA988)}
# Zone 10 (static_states.zone10_colours: what make_assets.py reads of the entry segment of zone 10)
Z10_STATES = {"jet10": 0x126, "pf1": 0x168, "pf2": 0x26E, "pf3": 0x2A0, "pf4": 0x5DF, "pf5": 0x903, "pf6": 0x9B9,
              "pf7": 0xB09, "pf8": 0xCDC}     # (world bases of the states)
Z10_TABLE = 0x5B38E
Z10_COPIES = [(0x1EEAC, 0x1F72C, 7, 4), (0x1F58C, 0x1FE0C, 6, 4), (0x1F5E8, 0x1FE68, 7, 4),
              (0x1F66C, 0x1FEEC, 7, 4), (0x1F5A8, 0x1FE28, 8, 8), (0x1F000, 0x1F880, 10, 4)]
Z10_CONST = [(0x1F488, 0x100), (0x1FD08, 0x100), (0x1F258, 0x223), (0x1FAD8, 0x223),
             (0x1F25C, 0x112), (0x1FADC, 0x112), (0x1F260, 0x001), (0x1FAE0, 0x001)]
Z10_PP = (0x1EF00, 0x1F780)
# (make_assets.PF_PP_START, PF_PASSAGES: base, table to the right; addresses of the tables, not their values)
PF_PP_START = 0x3B098
PF_PASSAGES = [(0xFD, 0x5B1F8), (0x1F6, 0x3B0A6), (0x43D, 0x5B1F8), (0x586, 0x3B0B4), (0x71C, 0x3B0B4),
               (0x866, 0x3B0C2), (0x990, 0x3B0D0), (0xA08, 0x3B0D0), (0xA94, 0x3B0DE), (0xBCA, 0x3B0DE),
               (0xBCC, 0x5B1CE), (0xC66, 0x3B0EC)]
STATE_SIZE = 0x80000                          # what the recipes read of a state
# Fingerprints of the expected data (memory at the start of the game and files of the table, in order): values of
# ours, nothing of the original (the same as beast-ste)
FINGERPRINTS = {"NTSC": "7c413ebdc9781c1b9c1453418d926665a37aafbd5933a622a21b1abf2726b635",
                "PAL": "987fef2f143ad9382a7cbf4e6b7e27a8349b9669e58e69b68f2d974d57e425b7"}


class BadDisks(Exception):
    """Message for the player."""


def unpack(data, start=0):
    """ByteKiller block at position start of data -> output (bytes), or None if the checksum is wrong."""
    mem = bytearray(data[start:])
    n = struct.unpack(">I", mem[:4])[0]
    if n < 16 or n > len(mem):
        return None
    size = struct.unpack(">I", mem[n - 4:n])[0]
    out = bytearray(size)
    ok = _in_place(bytes(mem), 0, out, 0)
    return bytes(out) if ok else None


def _in_place(rd, a0, wr, a1):
    """The unpacker of the original: packed data at rd[a0:], output at wr[a1:] (both may be the same buffer: the
    read then sees what was already written, as on the Amiga). -> checksum right."""
    pos = a0 + int.from_bytes(rd[a0:a0 + 4], "big") - 4
    end = a1 + int.from_bytes(rd[pos:pos + 4], "big")
    pos -= 4
    total = int.from_bytes(rd[pos:pos + 4], "big")
    pos -= 4
    word = int.from_bytes(rd[pos:pos + 4], "big")
    total ^= word
    dst = end

    def bit():
        nonlocal word, pos, total
        b = word & 1
        word >>= 1
        if word == 0:
            pos -= 4
            word = int.from_bytes(rd[pos:pos + 4], "big")
            total ^= word
            b = word & 1
            word = (word >> 1) | 0x80000000
        return b

    def bits(n):
        v = 0
        for _ in range(n):
            v = (v << 1) | bit()
        return v

    while dst > a1:
        if not bit():
            if not bit():
                n = bits(3) + 1                 # 00: 1 to 8 bytes
            else:
                off = bits(8)                   # 01: copy of 2 bytes
                for _ in range(2):
                    dst -= 1
                    wr[dst] = wr[dst + off]
                continue
        else:
            t = bits(2)
            if t == 3:
                n = bits(8) + 9                 # 111: 9 to 264 bytes
            elif t < 2:
                off = bits(9 + t)               # 100, 101: copy of 3 or 4 bytes
                for _ in range(t + 3):
                    dst -= 1
                    wr[dst] = wr[dst + off]
                continue
            else:
                n = bits(8)                     # 110: copy of n + 1 bytes
                off = bits(12)
                for _ in range(n + 1):
                    dst -= 1
                    wr[dst] = wr[dst + off]
                continue
        for _ in range(n):
            dst -= 1
            wr[dst] = bits(8)
    return total == 0


class Disks:
    """A release: its images (WHDLoad layout), its memory at the start of the game, its files."""

    def __init__(self, init, d1, d2):
        self.init, self.images = init, {1: d1, 2: d2}
        # (a whole number of tracks: length of Disk.2, like cv_edition)
        track = TRACK_NTSC if len(d2) % TRACK_NTSC == 0 else TRACK_PAL if len(d2) % TRACK_PAL == 0 else 0
        if not track:
            raise BadDisks("tracks of an unknown length: neither the US nor the European release")
        self.track, self.pal = track, track == TRACK_PAL
        self.name = "PAL" if self.pal else "NTSC"
        self.table = TABLE_PAL if self.pal else TABLE_NTSC
        self.zones = []
        if self.pal:
            zmap = json.load(open(os.path.join(HERE, "pal_map.json")))["zones"]
            num = lambda x: int(x[1:], 16) if isinstance(x, str) else x  # noqa: E731
            self.zones = [tuple(num(v) for v in z) for z in zmap]
        self._cache = {}
        self.mem = self.memory()
        self.packed, self.files = self.read_table()

    def virtual(self, off, size, disk):
        """Virtual offset of the game -> bytes of the image (rule of the WHDLoad .slave, sotb_disk.py), or None."""
        if not self.pal:
            if off > 0xC53E8:
                disk = 2
            if off >= 0x86A08:
                off -= 0xAF54
        if disk != 2:
            off -= self.track
            if off < 0:
                return None
        d = self.images[disk]
        return d[off:off + size] if off + size <= len(d) else None

    def memory(self):
        boot = unpack(self.init, BOOT)
        if boot is None:
            raise BadDisks("the bootblock does not unpack: not the expected disks")
        loader = unpack(self.images[1], LOADER_PAL if self.pal else LOADER_NTSC)
        if loader is None:
            raise BadDisks("the loader does not unpack: not the expected disks")
        mem = bytearray(0x80000)
        self.pieces = {"loader_68000.bin": loader}
        mem[8:8 + len(boot)] = boot
        mem[LOADER_ADR:LOADER_ADR + len(loader)] = loader
        for k, (adr, nme) in enumerate(PIECES):
            t = LOADER_TABLE - LOADER_ADR + 8 * k
            off, size = struct.unpack(">II", loader[t:t + 8])
            raw = self.virtual(off, size, 1)
            if raw is None:
                raise BadDisks("a file is outside the disks: not the expected ones")
            d = unpack(raw) if self.is_packed(raw) else None
            d = raw if d is None else d
            self.pieces[nme] = d
            mem[adr:adr + len(d)] = d
        return bytes(mem)

    @staticmethod
    def is_packed(b):
        n = int.from_bytes(b[:4], "big")
        if n < 16 or n > len(b):
            return False
        u = int.from_bytes(b[n - 4:n], "big")
        return n <= u <= BUFFER

    def valid(self, r):
        """Bytes read on a disk -> the file (ByteKiller block unpacked, or music: starts with the movem of the
        player), or None."""
        if self.is_packed(r):
            d = unpack(r)
            if d is not None:
                return d
        return r if r[:2] == b"\x48\xe7" else None

    def read_table(self):
        """-> {entry: {disk: packed data}}, {entry: {disk: file}}: the valid files of the table on each disk (some
        offsets have one on each disk: the game reads the disk in the drive)."""
        packed, files = {}, {}
        for e in range(ENTRIES):
            t = self.table + 8 * e
            off, size = struct.unpack(">II", self.mem[t:t + 8])
            for disk in (1, 2):
                for r in self.reads(off, size, disk):
                    if r is None or len(r) != size:
                        continue
                    f = self.valid(r)
                    if f is not None:
                        packed.setdefault(e, {})[disk] = r
                        files.setdefault(e, {})[disk] = f
                        break
        return packed, files

    def reads(self, off, size, disk):
        if not self.pal:
            yield self.virtual(off, size, disk)
            return
        d = self.images[disk]
        for s in PAL_OFFSETS[disk]:
            p = off + s
            if p >= 0 and p + size <= len(d):
                yield d[p:p + size]

    def signature(self, disk):
        """File $38708: the 4 bytes that identify the disk."""
        p = 0x190C if disk == 2 else LOADER_PAL if self.pal else LOADER_NTSC
        return self.images[disk][p:p + 4]

    def to_ntsc(self, mem):
        """Its memory in the layout of the NTSC release (Edition.ntsc, cv_ntsc: the addresses of our tools)."""
        if not self.zones:
            return mem
        out = bytearray(mem)
        for begin, end, shift in self.zones:
            if shift:
                out[begin:end] = mem[begin + shift:end + shift]
        return bytes(out)

    def unpack_state(self, m, a0, a1):
        """Unpacker of the original in place (sub_28960). The same file comes back in many states: result kept (it
        only depends on the packed data and on the gap between them and the output)."""
        n = int.from_bytes(m[a0:a0 + 4], "big")
        key = (bytes(m[a0:a0 + n]), a0 - a1)
        res = self._cache.get(key)
        size = int.from_bytes(m[a0 + n - 4:a0 + n], "big")
        if res is None:
            _in_place(m, a0, m, a1)
            self._cache[key] = bytes(m[a1:a1 + size])
        else:
            m[a1:a1 + size] = res

    def file(self, e):
        """Like cv_unpfile: disk 2, otherwise disk 1."""
        f = self.files[e]
        return f.get(2) or f[1]

    def state(self, nme, events):
        """A state (cv_state, static_states.py): memory of the start, loads and unpackings of its recipe, playfields
        of the plain, NTSC layout, colours of zone 10."""
        m = bytearray(self.mem)
        loaded = set()
        for ev in events:
            if ev[0] == "load":
                e = (ev[1] - TABLE_NTSC) // 8
                dest, disk = ev[2], ev[3]
                loaded.add(e)
                if e == SIGNATURE:
                    d = self.signature(disk)
                else:
                    b = self.packed.get(e)
                    if not b:
                        raise BadDisks("a file is on neither disk: not the expected disks")
                    d = b.get(disk) or b[min(b)]
                m[dest:dest + len(d)] = d
            else:
                self.unpack_state(m, ev[1], ev[2])
        if PF2_FILE in loaded:                  # playfield 2 (sub_325b0): each row of the file twice at $74480
            f = self.file(PF2_FILE)
            for k in range(3 * 200):
                row = f[40 * k:40 * k + 40]
                m[0x74480 + 80 * k:0x74480 + 80 * k + 80] = row + row
        if PF1_FILE in loaded:                  # wall and fence (sub_3265a): rows 179-199 of playfield 1
            f = self.file(PF1_FILE)
            for p in range(3):
                for y in range(21):
                    row = f[(p * 21 + y) * 40:(p * 21 + y) * 40 + 40]
                    o = 0x5BAC0 + p * 0x41A0 + (179 + y) * 84
                    m[o:o + 80] = row + row
        m = self.to_ntsc(bytes(m))
        if nme in Z10_STATES:
            m = zone10_colours(nme, m)
        return m

    def table_file(self, e):
        """Entry e of the table as the recipes read it (extract_game.py: disk 2 when the two differ)."""
        if e == SIGNATURE:
            return self.signature(2)
        f = self.files.get(e)
        if not f:
            raise BadDisks("a file is on neither disk: not the expected disks")
        return f[2] if len(f) == 2 and f[1] != f[2] else f[min(f)]

    def states(self):
        """-> {name: memory of the state (STATE_SIZE bytes)}, the 28 states of state_loads.json."""
        num = lambda x: int(x[1:], 16) if isinstance(x, str) and x.startswith("$") else x  # noqa: E731
        recipes = json.load(open(os.path.join(HERE, "state_loads.json")))
        return {n: self.state(n, [[e[0]] + [num(x) for x in e[1:]] for e in recipes[n]])[:STATE_SIZE]
                for n in sorted(recipes)}


def zone10_colours(nme, mem):
    """static_states.zone10_colours: the colour words make_assets.py reads of the entry segment of zone 10."""
    m = bytearray(mem)
    src = Z10_TABLE
    for d1, d2, n, step in Z10_COPIES:
        for k in range(n):
            for d in (d1, d2):
                m[d + k * step:d + k * step + 2] = mem[src:src + 2]
            src += 2
    for a, v in Z10_CONST:
        m[a:a + 2] = v.to_bytes(2, "big")
    for a in range(0x1EE66, 0x1FF66, 4):
        if m[a:a + 4] == b"\x01\x80\x06\x78":
            m[a + 2:a + 4] = b"\x01\x00"
    t = PF_PP_START
    for base, right in PF_PASSAGES:
        if Z10_STATES[nme] >= base:
            t = right
    for k in range(7):
        for d in Z10_PP:
            m[d + 4 * k:d + 4 * k + 2] = mem[t + 2 * k:t + 2 * k + 2]
    return bytes(m)


def read_folder(folder):
    """The player's files in this folder (names in any case) -> Disks."""
    names = {n.lower(): os.path.join(folder, n) for n in os.listdir(folder)}
    ipfs = sorted(n for n in names if n.endswith(".ipf"))
    one = names.get("disk1.ipf") or next((names[n] for n in ipfs if "disk 1" in n or "disk1" in n), None)
    two = names.get("disk2.ipf") or next((names[n] for n in ipfs if "disk 2" in n or "disk2" in n), None)
    if one and two:
        b1, b2 = open(one, "rb").read(), open(two, "rb").read()
        d1, r1, _, _ = ipf.whdload_image(b1)
        d2, r2, _, _ = ipf.whdload_image(b2)
        if r1 != r2:
            raise BadDisks("the two IPF images are not of the same release")
        return Disks(ipf.bootblock(b1), d1, d2)
    if all(k in names for k in ("init", "disk.1", "disk.2")):
        return Disks(*(open(names[k], "rb").read() for k in ("init", "disk.1", "disk.2")))
    raise BadDisks("the game's disks are not there: put either two IPF images (DISK1.IPF, DISK2.IPF) or the files of "
                   "a WHDLoad install (Init, Disk.1, Disk.2) in the folder")


def fingerprint(mem_ntsc, files):
    h = hashlib.sha256(mem_ntsc)
    for e in sorted(files):                     # (distinct contents: a PAL disk in IPF keeps more tracks, cut by
        for c in sorted(set(files[e].values())):   # WHDLoad, holding a copy of 2 files)
            h.update(c)
    return h.hexdigest()


def check(d):
    """Refuses damaged disks or another version (they would not give the game)."""
    if fingerprint(d.to_ntsc(d.mem), d.files) != FINGERPRINTS[d.name]:
        raise BadDisks("these disks are not the expected ones (damaged, or another release of the game)")


def sources(d, picture=None):
    """-> the sources of the recipes ({(space, index): bytes}, recipe_engine): memory, loader and its 8 files, the
    28 states, the 44 files of the table; picture: the player's painting (24-bit BMP of 640 x 400), optional."""
    import recipe_engine as re_
    s = {(re_.SP_MEM, 0): d.to_ntsc(d.mem)}
    for i, (fn, _) in enumerate(re_.LOADER):
        s[(re_.SP_LOADER, i)] = d.pieces[fn]
    for i, (n, m) in enumerate(d.states().items()):
        s[(re_.SP_STATE, i)] = m
    for e in range(ENTRIES):
        s[(re_.SP_FILE, e)] = d.table_file(e)
    if picture is not None:
        s[(re_.SP_PLAYER, 0)] = picture
    return s


if __name__ == "__main__":
    try:
        dk = read_folder(sys.argv[1])
        check(dk)
        print(dk.name, fingerprint(dk.to_ntsc(dk.mem), dk.files))
    except BadDisks as ex:
        sys.exit(f"Stopped: {ex}")
