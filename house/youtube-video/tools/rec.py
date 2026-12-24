"""rec.py SCRIPT OUT.avi MACHINE(16|32) PROG VBLS : the game under Hatari, driven by a script, recorded.
Script lines (comments #):  at VBL | +N  (wait N VBLs) | KEY name [vbls held] | until EXPR (a breakpoint
condition on the program's symbols) | shot NAME | mark NAME (VBL printed in the log)"""
import os, re, subprocess, sys, tempfile, json
script, out, mach, prog, vbls = sys.argv[1:6]
S = os.path.dirname(os.path.abspath(__file__))
KEYS = dict(esc=1, space=0x39, left=0x4b, right=0x4d, up=0x48, down=0x50, v=0x2f, m=0x32, tab=0x0f, p=0x19, c=0x2e, a=0x1e, d=0x20, g=0x22)
T = tempfile.mkdtemp()
AF = "%s/addr%s_%s.json" % (S, mach, prog)
if not os.path.exists(AF) and "probe" not in script:
    open(S + "/probe.txt", "w").write("at 900\nsym keys\n")
    subprocess.run([sys.executable, __file__, S + "/probe.txt", "none", mach, prog, "950"], env=dict(os.environ, LOG=S + "/probe%s.log" % mach))
    t = open(S + "/probe%s.log" % mach).read()
    json.dump({n: int(re.search("SYM_" + n + r"\s*\n= .*?#(\d+)", t).group(1)) for n in ("keys",)}, open(AF, "w"))
ADDR = json.load(open(AF)) if os.path.exists(AF) else {"keys": 0}
steps = [("VBL = 10", [])]
def add(cond): steps.append((cond, []))
def wait(n): steps.append((n, []))
for ln in open(script):
    w = ln.split("#")[0].split()
    if not w: continue
    if w[0] == "at": add("VBL = " + w[1])
    elif w[0].startswith("+"): wait(int(w[0][1:]))
    elif w[0] == "until": add(" ".join(w[1:]))
    elif w[0] == "shot": steps[-1][1].append("screenshot %s/%s.png" % (os.path.dirname(os.path.abspath(out)), w[1]))
    elif w[0] == "mark": steps[-1][1].extend(["echo MARK_%s\\n" % w[1], "e VBL"])
    elif w[0] == "poke": steps[-1][1].append('w "%s" %d %d' % (w[1], int(w[2]) >> 8, int(w[2]) & 255))
    elif w[0] in ("in", "out"): steps[-1][1].extend(["echo CUT_%s_%s\\n" % (w[0], w[1]), "e VBL"])
    elif w[0] == "sym": steps[-1][1].extend(["echo SYM_%s\\n" % w[1], "e " + w[1]])
    elif w[0] in KEYS:
        k = KEYS[w[0]]; n = int(w[1]) if len(w) > 1 else 5
        steps[-1][1].append('w %d $ff' % (ADDR["keys"] + k))
        wait(n)
        steps[-1][1].append('w %d 0' % (ADDR["keys"] + k))
    else: sys.exit("? " + ln)
for k, (cond, cmds) in enumerate(steps):
    txt = list(cmds)
    if k + 1 < len(steps):
        c = steps[k + 1][0]
        if isinstance(c, int):
            txt.append("b VBL ! VBL :%d :trace :once :quiet :file %s/s%d.ini" % (c, T, k + 1))
        else:
            txt.append("b %s :trace :once :quiet :file %s/s%d.ini" % (c, T, k + 1))
    open("%s/s%d.ini" % (T, k), "w").write("\n".join(txt) + "\n")
open(T + "/i.ini", "w").write("b VBL = 10 :trace :once :quiet :file %s/s0.ini\n" % T)
R = "/Users/laurent/Projets/dangerous-falcon"
opts = ["--machine", "falcon", "--dsp", "emu", "--cpulevel", "3", "--cpuclock", mach, "--memsize", "14", "--monitor", "rgb",
        "--tos", R + "/emu/rom/emutos.img", "--harddrive", "%s/../hd%s" % (S, mach), "--gemdos-drive", "C", "--confirm-quit", "off",
        "--aspect", "off", "--statusbar", "off", "--drive-led", "off", "--crop", "on", "--borders", "off", "--symload", "exec", "--mmu", os.environ.get("MMU", "on"), "--log-level", os.environ.get("LL","info")]
if mach == "32": opts += ["--addr24", "off", "--ttram", "64"]
env = dict(os.environ, SDL_VIDEODRIVER="dummy", HOME=S+"/home")
if not os.environ.get("AUDIO"): env["SDL_AUDIODRIVER"] = "dummy"
rec = ["--avirecord", "on", "--avi-file", out, "--png-level", "1"] if out != "none" else ["--sound", "off", "--fast-forward", "on"]
snd = ["--sound", "49170", "--frameskips", "0", "--fast-forward", os.environ.get("FF", "off")] if out != "none" else []
log = open(os.environ.get("LOG", (out if out != "none" else script) + ".log"), "w")
subprocess.run(["/Applications/Hatari.app/Contents/MacOS/Hatari"] + opts + snd + rec + ["--parse", T + "/i.ini", "--run-vbls", vbls,
                "--auto", "C:\\" + prog], env=env, stdout=log, stderr=subprocess.STDOUT)
