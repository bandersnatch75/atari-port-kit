"""mkf.py MACHINE : the Falcon clips (HEVC 4K 50 fps + s16 49170 Hz) from the Hatari recordings."""
import sys, io, subprocess, avi, struct, wave, hashlib
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
import numpy as np
m = sys.argv[1]
SRC = [int(y * 5 / 6 + 0.58) for y in range(480)]
ROWS = [SRC.index(i) for i in range(400)]

def clips(name):
    c = {}
    for l in open(f"out/{name}.cuts"):
        w = l.split()
        if w: c[w[0]] = int(w[1])
    for k, v in c.items():
        if k.startswith("CUT_in_"):
            n = k[7:]
            a = v - 250 if n.endswith("fin") else v
            yield n, a, c["CUT_out_" + n]

def conv(name):
    res = []
    for n, a, b in clips(name):
        ff = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "640x400", "-r", "50", "-i", "-",
            "-vf", "scale=3200:2000:flags=neighbor,pad=3840:2160:320:80:black,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p",
            "-c:v", "hevc_videotoolbox", "-b:v", "200M", "-tag:v", "hvc1", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
            f"clips4k/{n}.mov"], stdin=subprocess.PIPE)
        wv = wave.open(f"clips4k/{n}.wav", "wb"); wv.setnchannels(2); wv.setsampwidth(2); wv.setframerate(49170)
        hs = []; tot = 0
        for k, (png, pcm) in enumerate(avi.frames(f"out/{name}.avi")):
            if k < a: continue
            if k >= b + (225 if n.endswith("twob") else 0): break
            if k >= b: wv.writeframes(pcm); continue
            im = np.asarray(Image.open(io.BytesIO(png)).convert("RGB"))[ROWS]
            h = hashlib.md5(im.tobytes()).digest()
            hs.append(h); ff.stdin.write(im.tobytes()); wv.writeframes(pcm); tot += len(pcm) // 4
        ff.stdin.close(); ff.wait(); wv.close()
        ch = [i for i in range(1, len(hs)) if hs[i] != hs[i - 1]]
        tail = hs[300:]; fps = sum(tail[i] != tail[i - 1] for i in range(1, len(tail))) / max(1, len(tail)) * 50
        res.append(f"{n} {len(hs)/50:.2f} s, audio {tot/49170:.2f} s, distinct pictures/s (after 6 s) {fps:.1f}")
    return res

if __name__ == "__main__":
    names = [f"a{m}{x}" for x in ("s1", "r2", "r3", "r4", "fin", "ch", "two")]
    with ProcessPoolExecutor(7) as ex:
        for r in ex.map(conv, names): print("\n".join(r))
