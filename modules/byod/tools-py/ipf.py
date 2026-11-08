#!/usr/bin/env python3
"""IPF reader (SPS / CAPS disk images) for the disks of Beast, without the capsimage library:
reference model of the decoder the Falcon would run ("bring your own disks",
docs/sources-inventory.md, "IPF images").

An IPF is a list of records (type, length, CRC): CAPS, INFO, then per track an IMGE (cylinder,
head, number of blocks, key of its DATA) and a DATA (block descriptors, then streams of elements:
sync, data, gap...). A data element holds the bytes that the drive MFM-encodes, in clear.
A track of the game: sync $4489, then a data element: the header "SOTB" and the track, each long
word stored as its 16 odd bits then its 16 even bits (the game's odd / even encoding); NTSC (US)
release: 4 + $190c bytes; PAL release (SPS 1357): 4 + 6200 + 4 bytes (the last long word is not
kept by WHDLoad). Order of the WHDLoad images (Disk.N, sotb_disk.py): disk 1 = head 0 of the
cylinders 1-79 then head 1 of the cylinders 1-79 (cylinder 0: AmigaDOS boot); disk 2 = head 0 of
the cylinders 0-79 then head 1 of the cylinders 1-79; the PAL WHDLoad images stop earlier (unused
tracks left out: compare their length only).

Usage: ipf.py image.ipf [out [reference]]  -> release, tracks of the game, md5 of the image in the
       WHDLoad layout (written to out; compared with a WHDLoad image on its length); disk 1: md5 of
       the bootblock (= the WHDLoad file Init)
"""
import hashlib
import struct
import sys

TRACK = 0x190C                                  # NTSC
LENGTHS = {4 + TRACK: (TRACK, "NTSC"), 4 + 6200 + 4: (6200, "PAL")}  # data element -> track
SOTB = b"SOTB"


def records(ipf):
    """(type, payload, extra data) of each record."""
    p = 0
    while p + 12 <= len(ipf):
        kind = ipf[p:p + 4].decode("latin-1")
        length = struct.unpack(">I", ipf[p + 4:p + 8])[0]
        body = ipf[p + 12:p + length]
        extra = b""
        if kind == "DATA":
            dlen = struct.unpack(">I", body[:4])[0]
            extra = ipf[p + length:p + length + dlen]
            p += dlen
        yield kind, body, extra
        p += length


def elements(stream, q, size_in_bits):
    """(type, bytes) of the elements of a stream starting at q (type 0 ends it)."""
    while True:
        h = stream[q]
        q += 1
        if h == 0:
            return
        width, kind = h >> 5, h & 0x1F
        size = int.from_bytes(stream[q:q + width], "big")
        q += width
        n = (size + 7) // 8 if size_in_bits else size
        yield kind, stream[q:q + n]
        q += n


def tracks(ipf):
    """{(cylinder, head): list of (element type, bytes) of each block}."""
    imge, data = {}, {}
    for kind, body, extra in records(ipf):
        if kind == "IMGE":
            f = struct.unpack(">17I", body[:68])
            imge[(f[0], f[1])] = (f[10], f[13])        # block count, data key
        elif kind == "DATA":
            data[struct.unpack(">I", body[12:16])[0]] = extra
    out = {}
    for ch, (nblocks, key) in imge.items():
        d = data.get(key, b"")
        blocks = []
        for b in range(nblocks):
            desc = struct.unpack(">8I", d[32 * b:32 * b + 32])
            blocks.append(list(elements(d, desc[7], desc[5] & 4)))
        out[ch] = blocks
    return out


def unsplit(x):
    """4 bytes: 16 odd bits then 16 even bits of a long word -> the long word."""
    o, e = struct.unpack(">HH", x)
    v = 0
    for j in range(16):
        v |= ((o >> (15 - j)) & 1) << (31 - 2 * j) | ((e >> (15 - j)) & 1) << (30 - 2 * j)
    return struct.pack(">I", v)


def game_track(blocks):
    """(bytes of a track of the game, release), or None (other format)."""
    for elems in blocks:
        for kind, b in elems:
            if kind == 2 and len(b) in LENGTHS:        # data element
                dec = b"".join(unsplit(b[k:k + 4]) for k in range(0, len(b), 4))
                if dec[:4] == SOTB:
                    n, release = LENGTHS[len(b)]
                    return dec[4:4 + n], release
    return None


def interleave(o, e):
    """Byte of odd bits and byte of even bits -> the 16-bit word."""
    v = 0
    for j in range(8):
        v |= ((o >> (7 - j)) & 1) << (15 - 2 * j) | ((e >> (7 - j)) & 1) << (14 - 2 * j)
    return struct.pack(">H", v)


def bootblock(ipf):
    """Sectors 0 and 1 of cylinder 0 head 0 (AmigaDOS: data element of 540 bytes, the US release
    adds 2: info, label, 2 checksums, then the 512 data bytes as 256 bytes of odd bits and 256 of
    even bits): the 1024 bytes of the bootblock (the WHDLoad file 'Init')."""
    sectors = {}
    for elems in tracks(ipf).get((0, 0), []):
        for kind, b in elems:
            if kind == 2 and len(b) in (540, 542):
                info = unsplit(b[0:4])                  # format, track, sector, sectors left
                sectors[info[2]] = b"".join(interleave(b[28 + j], b[284 + j]) for j in range(256))
    return sectors.get(0, b"") + sectors.get(1, b"")


def whdload_image(ipf):
    """The disk in the layout of the WHDLoad images (Disk.1 or Disk.2)."""
    game = {ch: t for ch, b in tracks(ipf).items() if (t := game_track(b)) is not None}
    releases = {r for _, r in game.values()}
    release = releases.pop() if len(releases) == 1 else "mixed"
    n = next(iter(game.values()))[0].__len__() if game else TRACK
    c0 = 0 if (0, 0) in game else 1                    # disk 2: cylinder 0 too
    order = [(c, 0) for c in range(c0, 80)] + [(c, 1) for c in range(1, 80)]
    missing = [ch for ch in order if ch not in game]
    img = b"".join(game[ch][0] if ch in game else bytes(n) for ch in order)
    return img, release, len(game), missing


if __name__ == "__main__":
    img, release, n, missing = whdload_image(open(sys.argv[1], "rb").read())
    print(f"{release}: {n} tracks of the game, {len(img)} bytes, md5 {hashlib.md5(img).hexdigest()}"
          + (f", missing {missing}" if missing else ""))
    if len(sys.argv) > 2:
        open(sys.argv[2], "wb").write(img)
    boot = bootblock(open(sys.argv[1], "rb").read())
    if boot:
        print(f"bootblock: {len(boot)} bytes, md5 {hashlib.md5(boot).hexdigest()}")
    if len(sys.argv) > 3:
        ref = open(sys.argv[3], "rb").read()
        same = img[:len(ref)] == ref
        print(f"reference {len(ref)} bytes, md5 {hashlib.md5(ref).hexdigest()}: "
              f"{'identical' if same else 'different'}" + ("" if len(ref) == len(img) else
              f" (on its length; {len(img) - len(ref)} bytes more here)"))
