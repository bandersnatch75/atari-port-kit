"""edit.py mac|16|32 OUT.mp4 [GAIN_DB] : the final video: card, clips (short fades), end card."""
import subprocess, sys
which, out = sys.argv[1:3]
fps = 60 if which == "mac" else 50
SIZE = "2560:1440" if fps == 60 else "3840:2160"
def dur(f): return float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f]))

if which == "mac":
    T = "out/"
    L = [(T + n + ".mov", T + n + ".f32", s) for n, s in
         (("m01", None), ("m01b", None), ("m02", None), ("m03", None),
          ("m04", None), ("m05", None), ("m06", None), ("m06b", None),
          ("m07", 30.0), ("m07b", None))]
    aopt = ["-f", "f32le", "-ar", "48000", "-ac", "2"]
else:
    n = "a" + which
    L = [(f"clips4k/{n}{x}.mov", f"clips4k/{n}{x}.wav", t) for x, t in
         [("s1", None), ("r2", None), ("r3", None), ("r4", None), ("two", None), ("ch", None), ("chb", None), ("fin", 30.0), ("finb", None)]]
    aopt = []

inp_list, flt, cat, t, chap = [], [], "", 0.0, []

def add_card(png, secs):
    global t, cat
    k = len(inp_list)
    inp_list.append(["-loop", "1", "-framerate", str(fps), "-t", str(secs), "-i", png])
    flt.append(f"[{k}:v]scale={SIZE}:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p,setsar=1,fade=t=in:d=0.4,fade=t=out:st={secs-0.4}:d=0.4[v{k}];"
               f"anullsrc=r=48000:cl=stereo,atrim=0:{secs}[a{k}]")
    cat += f"[v{k}][a{k}]"; t += secs

add_card("card_%s.png" % which, 3.2)
G = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
for i, (v, a, tail) in enumerate(L):
    d = dur(v); ss = max(0, d - tail) if tail else 0; d -= ss
    chap.append((t, v)); k = len(inp_list); last = i == len(L) - 1; END = 4.5 if last else 0
    inp_list.append((["-ss", f"{ss:.3f}"] if ss else []) + ["-i", v])
    inp_list.append((["-ss", f"{ss:.3f}"] if ss else []) + aopt + ["-i", a])
    fi, fo = 0.2, 0.3; fa = max(0.5, fo)
    flt.append(f"[{k}:v]setpts=PTS-STARTPTS,setsar=1,format=yuv420p,fade=t=in:d={fi},fade=t=out:st={d-fo:.3f}:d={fo}[v{k}];"
               f"[{k+1}:a]asetpts=PTS-STARTPTS,aresample=48000,apad,atrim=0:{d:.4f},afade=t=in:d=0.15,afade=t=out:st={d-fa:.3f}:d={fa}[a{k}]")
    if END:
        c = len(inp_list); inp_list.append(["-loop", "1", "-framerate", str(fps), "-t", str(END), "-i", "card_end.png"])
        flt[-1] = (f"[{k}:v]trim=0:{d:.4f},setpts=PTS-STARTPTS,setsar=1,format=yuv420p,fade=t=in:d={fi},fade=t=out:st={d-fo:.3f}:d={fo}[vx];"
            f"[{c}:v]scale={SIZE}:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p,setsar=1,fade=t=in:d=0.4,fade=t=out:st={END-0.8}:d=0.8[vy];[vx][vy]concat=n=2:v=1:a=0[v{k}];"
            f"[{k+1}:a]asetpts=PTS-STARTPTS,aresample=48000,apad,atrim=0:{d+END:.4f},afade=t=in:d=0.15,afade=t=out:st={d+END-3:.3f}:d=3[a{k}]")
        d += END
    cat += f"[v{k}][a{k}]"; t += d

n = cat.count("[v")
flt.append(f"{cat}concat=n={n}:v=1:a=1[v][a0x];[a0x]volume={G}dB,alimiter=limit=0.87:level=disabled:attack=3:release=60[a]")
cmd = ["ffmpeg", "-v", "error", "-y"] + sum(inp_list, []) + ["-filter_complex", ";".join(flt), "-map", "[v]", "-map", "[a]", "-r", str(fps),
    "-c:v", "libx264", "-preset", "medium", "-crf", "15", "-profile:v", "high", "-pix_fmt", "yuv420p", "-g", str(fps // 2), "-bf", "2",
    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-movflags", "+faststart", out]
for c in chap: print(f"{int(c[0])//60}:{int(c[0])%60:02d} {c[1]}")
print("total", t)
if out != "none":
    r = subprocess.run(cmd, capture_output=True, text=True); print(r.stderr[-1500:])
