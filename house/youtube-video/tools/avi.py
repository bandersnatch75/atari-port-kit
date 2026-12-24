"""frames(path): yields (png bytes, pcm bytes) per VBL of a Hatari AVI (pictures may change size)."""
import mmap, struct
def frames(path):
    f = open(path, "rb"); d = mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ)
    i = d.find(b"movi") + 4; n = len(d); png = None
    while i + 8 <= n:
        cid = d[i:i + 4]
        if cid == b"RIFF":       # (OpenDML: the next RIFF's movi)
            i = d.find(b"movi", i) + 4; continue
        if cid == b"LIST": i += 12; continue
        size = struct.unpack("<I", d[i + 4:i + 8])[0]
        if cid == b"00dc": png = d[i + 8:i + 8 + size]
        elif cid == b"01wb":
            yield png, d[i + 8:i + 8 + size]
        elif cid not in (b"idx1", b"JUNK", b"ix00", b"ix01", b"indx"):
            if not cid.isalnum(): i += 1; continue
        i += 8 + size
        if size & 1 and d[i:i + 1] == b"\0": i += 1
