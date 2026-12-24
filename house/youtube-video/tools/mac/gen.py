"""Generate the Mac/PC recording scripts."""
import os
os.makedirs("scr", exist_ok=True)
def w(n, s): open("scr/%s.txt" % n, "w").write(s)
k = lambda key, t: "key %s\nwait %s\n" % (key, t)

# Tracks: 0 Viper Ridge  1 Devil Pass  2 Skyline  3 Broken Bridge  4 Town Square
#         5 Iron Canyon  6 Storm Ridge  7 Big Ramp  8 Frostbite  9 Glacier Run
#        10 Avalanche  11 Leap of Faith
# Racers: 0 Luca  1 Isabelle  2 Marcus  3 Meiling  4 Evelyn  5 Walter  6 Vittorio  7 Celine

def race(n, racer, track, secs, v=None, intro=2.5):
    s = "key space\nstate 2\n"
    s += "set racer1 %d\nset mode 0\nset track %d\nset state 6\nkey space\n" % (racer, track)
    s += "intro\nwait %.1f\nin m%s\nwait %.1f\nkey space\n" % (intro, n, intro)
    left = secs
    if v:
        s += "wait %s\nkey v\nwait %s\nkey v\nwait %s\n" % (v[0], v[1], left - v[0] - v[1])
    else:
        s += "wait %s\n" % left
    w(n, s + "out\n")

# s1: opening + title + racer select + circuit select + first race (Viper Ridge)
def s1():
    s = "set racer1 2\nin m01\nstate 2\nwait 3.5\n"       # the opening, then the title
    # browse modes briefly
    s += k("down", 1.2) + k("up", 1.2) + "key space\nwait 1.5\n"   # single race
    # racer selection: browse a couple
    s += k("right", 1.0) + k("right", 1.0) + k("right", 1.0) + "key space\nwait 1.0\n"   # lock on Meiling (3)
    # circuit selection: browse a couple
    s += k("right", 1.0) + k("right", 1.0) + "wait 0.5\n" + k("space", 1.5)   # Skyline (track 2)
    # duel screen
    s += "wait 2.0\nkey space\n"
    # race: wait for intro, then record
    s += "intro\nwait 0.5\nin m01b\nwait 2.5\nkey space\nwait 25\nout\n"
    w("01", s)

# races: each race is set up directly via game_set, skipping menus
# r2: Storm Ridge (track 6, dusk, loops)
race("02", 4, 6, 24)

# r3: Avalanche (track 10, snow, outside view)
race("03", 6, 10, 24, v=(8, 10))

# r4: Big Ramp (track 7, dusk, the jump)
race("04", 0, 7, 24)

# two: 2 players, Frostbite (track 8)
def two():
    s = "key space\nstate 2\n"
    s += "set racer1 1\nset racer2 5\nset players 2\nset mode 2\nset track 8\nset state 6\nkey space\n"
    s += "state 6\nwait 0.1\nintro\nin m05\nwait 24\nout\n"
    w("05", s)
two()

# ch: championship, first race
def ch():
    s = "key space\nstate 2\n"
    s += "set racer1 5\nset mode 1\nset state 3\nwait 0.5\nin m06\nwait 1.0\nkey space\nwait 4\nout\n"   # select screen
    s += "key space\nintro\nwait 0.1\nkey space\nwait 12\nrank\nwait 3\nin m06b\nwait 5\nout\n"   # race + result
    w("06", s)
ch()

# fin: Broken Bridge (track 3, day, gaps) to the finish
def fin():
    s = "key space\nstate 2\n"
    s += "set racer1 7\nset mode 0\nset track 3\nset state 6\nkey space\n"
    s += "intro\nwait 0.1\nkey space\nwait 0.1\nin m07\nrank\nwait 4\nout\n"   # race to finish
    s += "state 5\nin m07b\nwait 5\nout\n"   # result screen
    w("07", s)
fin()

s1()
print("Generated Mac scripts in scr/")
