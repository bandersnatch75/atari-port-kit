"""The scripts of the Falcon videos: the game driven through its menus and races by breakpoints."""
import os
os.makedirs("scr", exist_ok=True)
def w(name, s): open("scr/%s.txt" % name, "w").write(s)

# Tracks (make_track.py TRACKS order = championship order):
#  0 Viper Ridge (day, loops)      4 Town Square (dusk)        8 Frostbite (snow, ice)
#  1 Devil Pass (day)              5 Iron Canyon (dusk, loops)  9 Glacier Run (snow, ice)
#  2 Skyline (day, loops)          6 Storm Ridge (dusk, loops) 10 Avalanche (snow, ice, loops)
#  3 Broken Bridge (day, gaps)     7 Big Ramp (dusk, gaps)     11 Leap of Faith (snow, ice, gaps)
# Racers: 0 Luca  1 Isabelle  2 Marcus  3 Meiling  4 Evelyn  5 Walter  6 Vittorio  7 Celine

# The opening: logo (200 ticks) then picture (fire at any time); in AUTOTEST the car is driven by the AI.
# Title screen: up/down = mode, fire = on
# Racer selection: left/right = move cursor, fire = lock
# Circuit selection: left/right = browse, fire = choose
# Duel: fire = start the race
# Race: AUTOTEST drives; V = outside camera; the race ends when race_done > 0

def opening(skip_pic=False):
    s = "at 450\n"       # the logo shown at VBL ~220, give it a moment
    if skip_pic:
        s += "space\n+40\nspace\n+40\n"      # skip picture
    else:
        s += "+300\nspace\n+40\n"             # watch the picture
    return s

def title(mode=0, wait=100):
    """mode: 0=single race, 1=championship, 2=two players"""
    s = "+%d\n" % wait    # let the title settle
    if mode == 1:
        s += "down\n+50\n"       # single -> championship
    elif mode == 2:
        s += "up\n+50\n"         # single -> 2 players
    s += "space\n+60\n"          # fire: on to racer selection
    return s

def select_racer(racer, wait=50):
    """Navigate to racer (0..7) from default (0=Luca), then lock"""
    s = "+%d\n" % wait     # let the selection settle
    for _ in range(racer):
        s += "right\n+40\n"
    s += "space\n+40\n"    # lock
    return s

def select_circuit(track, wait=50):
    """Navigate to track (0..11) from first, then choose"""
    s = "+%d\n" % wait     # let the selection settle
    for _ in range(track):
        s += "right\n+40\n"
    s += "space\n+50\n"    # choose
    return s

def duel(wait=120):
    """Wait on the duel screen, then fire to start the race"""
    return "+%d\nspace\n+30\n" % wait

def race(name, secs, v=None, out_early=0):
    """Record a race. v=(t1, t2) toggles outside camera at t1 s, back at t1+t2 s."""
    s = "until ( race_count ).w = 0\n+5\nin %s\n" % name    # wait for GO, then start recording
    left = secs * 50
    if v:
        s += "+%d\nv\n+%d\nv\n" % (v[0] * 50, v[1] * 50)
        left -= (v[0] + v[1]) * 50
    s += "+%d\nout %s\n" % (left, name)
    return s

def race_to_finish(name, secs, out_early=0):
    """Record a race until it ends (someone finishes or wrecks)."""
    s = "until ( race_count ).w = 0\n+5\nin %s\n" % name
    s += "+%d\n" % (secs * 50)
    s += "until ( race_done ).w > 0\nin %sb\n+180\nout %sb\n" % (name, name)
    s += "out %s\n" % name
    return s

# --- Falcon 32 MHz: the accelerated machine (CT60) ---
# s1: opening + title + racer + circuit + race on Skyline (track 2, day, loops)
def s1_32():
    s = opening()
    s += title(0, 150)                    # single race, let the title show a moment
    s += select_racer(2, 60)              # Marcus
    s += select_circuit(2, 60)            # Skyline (3rd circuit)
    s += duel(100)
    s += race("a32s1", 26)
    w("a32s1", s)

# r2: Iron Canyon (track 5, dusk, loops)
def r2_32():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(4, 40)              # Evelyn
    s += select_circuit(5, 40)            # Iron Canyon
    s += duel(80)
    s += race("a32r2", 24)
    w("a32r2", s)

# r3: Glacier Run (track 9, snow, ice) with outside camera
def r3_32():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(6, 40)              # Vittorio
    s += select_circuit(9, 40)            # Glacier Run
    s += duel(80)
    s += race("a32r3", 24, v=(7, 10))     # outside camera from 7s for 10s
    w("a32r3", s)

# r4: Broken Bridge (track 3, day, gaps/jump)
def r4_32():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(0, 40)              # Luca
    s += select_circuit(3, 40)            # Broken Bridge
    s += duel(80)
    s += race("a32r4", 24)
    w("a32r4", s)

# two: 2-player split screen on Frostbite (track 8, snow)
def two_32():
    s = opening(skip_pic=True)
    s += title(2, 60)                     # 2 players
    # 2-player racer selection: player 1 right, then fire; player 2 (d/g) right then a
    s += "+40\nright\n+40\nspace\n+30\n"  # P1 locks on Isabelle (1)
    s += "g\n+40\na\n+30\n"              # P2 locks on Meiling (3, default)
    s += "+60\nspace\n+40\n"             # all locked -> circuit selection
    s += select_circuit(8, 40)            # Frostbite
    s += duel(80)
    s += race("a32two", 22)
    w("a32two", s)

# ch: championship start on Viper Ridge (track 0, div 3)
def ch_32():
    s = opening(skip_pic=True)
    s += title(1, 60)                     # championship
    s += select_racer(5, 40)              # Walter
    s += "+60\n"                          # (championship: straight to duel, no circuit selection)
    s += duel(100)
    s += "until ( race_count ).w = 0\n+5\nin a32ch\n+600\nout a32ch\n"  # 12s of the race
    s += "until ( race_done ).w > 0\nin a32chb\n+200\nout a32chb\n"      # the result
    w("a32ch", s)

# fin: Big Ramp (track 7, dusk, gaps) to the finish, with result
def fin_32():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(7, 40)              # Celine
    s += select_circuit(7, 40)            # Big Ramp
    s += duel(80)
    s += race_to_finish("a32fin", 25)
    w("a32fin", s)


# --- Falcon 16 MHz: the standard machine ---
# s1: opening + title + racer + circuit + race on Viper Ridge (track 0, day, loops)
def s1_16():
    s = opening()
    s += title(0, 150)
    s += select_racer(0, 60)              # Luca
    s += select_circuit(0, 60)            # Viper Ridge
    s += duel(100)
    s += race("a16s1", 28)
    w("a16s1", s)

# r2: Iron Canyon (track 5, dusk, loops)
def r2_16():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(3, 40)              # Meiling
    s += select_circuit(5, 40)            # Iron Canyon
    s += duel(80)
    s += race("a16r2", 24)
    w("a16r2", s)

# r3: Avalanche (track 10, snow, loops) with outside camera
def r3_16():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(1, 40)              # Isabelle
    s += select_circuit(10, 40)           # Avalanche
    s += duel(80)
    s += race("a16r3", 24, v=(7, 10))
    w("a16r3", s)

# r4: Broken Bridge (track 3, day, gaps)
def r4_16():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(5, 40)              # Walter
    s += select_circuit(3, 40)            # Broken Bridge
    s += duel(80)
    s += race("a16r4", 24)
    w("a16r4", s)

# two: 2-player split screen on Town Square (track 4, dusk)
def two_16():
    s = opening(skip_pic=True)
    s += title(2, 60)
    s += "+40\nright\n+40\nright\n+40\nspace\n+30\n"   # P1 locks on Marcus (2)
    s += "g\n+40\ng\n+40\na\n+30\n"                    # P2 locks on Evelyn (4+1=5? no, starts at 3)
    s += "+60\nspace\n+40\n"
    s += select_circuit(4, 40)            # Town Square
    s += duel(80)
    s += race("a16two", 22)
    w("a16two", s)

# ch: championship on Devil Pass (track 1, div 3)
def ch_16():
    s = opening(skip_pic=True)
    s += title(1, 60)
    s += select_racer(7, 40)              # Celine
    s += "+60\n"
    s += duel(100)
    s += "until ( race_count ).w = 0\n+5\nin a16ch\n+600\nout a16ch\n"
    s += "until ( race_done ).w > 0\nin a16chb\n+200\nout a16chb\n"
    w("a16ch", s)

# fin: Leap of Faith (track 11, snow, ice, gaps) to the finish
def fin_16():
    s = opening(skip_pic=True)
    s += title(0, 60)
    s += select_racer(2, 40)              # Marcus
    s += select_circuit(11, 40)           # Leap of Faith
    s += duel(80)
    s += race_to_finish("a16fin", 28)
    w("a16fin", s)


# Generate all scripts
s1_32(); r2_32(); r3_32(); r4_32(); two_32(); ch_32(); fin_32()
s1_16(); r2_16(); r3_16(); r4_16(); two_16(); ch_16(); fin_16()
print("Generated scripts in scr/")
