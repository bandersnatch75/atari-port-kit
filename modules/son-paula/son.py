#!/usr/bin/env python3
"""Sons de l'original : fait tourner le pilote son du jeu ($500, code 68000 en chip RAM) dans un
emulateur 68000 (machine68k), journalise ses ecritures dans les registres Paula a chaque tick
(50 Hz) et rend le resultat en WAV (Paula simulee) pour l'ecouter.

Pilote (voir docs/analyse-chargement.md, "Sons") : $500 lance un morceau (d0), $50e = un tick
(appele par l'interruption VBL), $538 = bruitage (d0 : octet haut = voie, octet bas = numero),
$51c = tout arreter.

Usage :
  son.py musique N [secondes]   -> shots/son_musique_N.wav (+ bouclage detecte)
  son.py bruitage CODE          -> shots/son_bruitage_CODE.wav (CODE en hexa, ex. 385)
"""
import os
import struct
import sys
import wave

import numpy as np
import machine68k as m68k

ROOT = os.path.join(os.path.dirname(__file__), "..")
ETAT = os.path.join(ROOT, "assets", "etat", "statue.bin")  # pilote deja initialise
HORLOGE = 3546895            # Paula PAL (FS-UAE A1200 par defaut)
TAUX = 44100                 # WAV de controle
RETOUR = 0xFF0               # adresse de retour sentinelle (bra *)
PILE = 0xFFF00


class Paula:
    """Registres AUDx (LC, LEN, PER, VOL) et DMACON, comme les ecrit le pilote."""

    def __init__(self):
        self.lc = [0] * 4
        self.len = [0] * 4
        self.per = [0] * 4
        self.vol = [0] * 4
        self.dma = 0
        self.ecritures = []  # (voie ou -1, registre, valeur) du tick courant

    def w16(self, adr, val):
        r = adr & 0xFFF
        if 0xA0 <= r < 0xE0:
            v, o = (r - 0xA0) >> 4, (r - 0xA0) & 15
            if o == 0:
                self.lc[v] = (self.lc[v] & 0xFFFF) | (val << 16)
            elif o == 2:
                self.lc[v] = (self.lc[v] & 0xFFFF0000) | val
            elif o == 4:
                self.len[v] = val
            elif o == 6:
                self.per[v] = val
            elif o == 8:
                self.vol[v] = val & 0x7F
            else:
                return
            self.ecritures.append((v, o, val))
        elif r == 0x96:  # DMACON
            if val & 0x8000:
                self.dma |= val & 0x7FFF
            else:
                self.dma &= ~val
            self.ecritures.append((-1, 0x96, val))

    def w32(self, adr, val):
        self.w16(adr, val >> 16)
        self.w16(adr + 2, val & 0xFFFF)


class Pilote:
    def __init__(self):
        self.mc = m68k.Machine(m68k.CPUType.M68000, 2048)
        self.mem = self.mc.mem
        chip = open(ETAT, "rb").read()
        self.mem.w_block(0, chip)
        self.mem.w16(RETOUR, 0x60FE)
        self.paula = Paula()
        p = self.paula
        self.mem.reserve_special_range(0xDF)
        self.mem.set_special_range_write_funcs(0xDF0000, 1, lambda a, v: None, p.w16, p.w32)
        self.mem.set_special_range_read_funcs(0xDF0000, 1, lambda a: 0, lambda a: 0, lambda a: 0)
        self.mem.set_special_range_write_funcs(0xBF0000, 1, lambda a, v: None, lambda a, v: None,
                                               lambda a, v: None)
        self.mem.set_special_range_read_funcs(0xBF0000, 1, lambda a: 0, lambda a: 0, lambda a: 0)

    def appel(self, adr, d0=0):
        cpu = self.mc.cpu
        cpu.w_reg(m68k.Register.D0, d0)
        cpu.w_sp(PILE)
        self.mem.w32(PILE, RETOUR)
        cpu.w_pc(adr)
        for _ in range(1000):
            self.mc.execute(20000)
            if cpu.r_pc() == RETOUR:
                return
        raise RuntimeError(f"pas de retour de ${adr:x}")

    def tick(self):
        self.paula.ecritures = []
        self.appel(0x50E)
        return list(self.paula.ecritures)

    def etat(self):
        return bytes(self.mem.r_block(0x500, 0x18E0 - 0x500))


def rendre(journal, secondes=None, mem=None):
    """Journal (liste par tick des ecritures) -> echantillons stereo (Paula simplifiee : un
    octet par periode, rechargement de LC/LEN en fin d'echantillon)."""
    mem = mem or open(ETAT, "rb").read()
    reg = Paula()
    pos = [0.0] * 4       # position (octets) dans l'echantillon courant
    deb = [0] * 4
    lon = [0] * 4         # longueur courante (octets)
    actif = [False] * 4
    par_tick = TAUX / 50
    sortie = np.zeros((int(len(journal) * par_tick) + 1, 2), np.float32)
    n = 0
    for t, ecr in enumerate(journal):
        for v, o, val in ecr:
            if v < 0:
                avant = reg.dma
                reg.w16(0xDFF096, val)
                for k in range(4):
                    on = bool(reg.dma & 0x200) and bool(reg.dma & (1 << k))
                    if on and not actif[k]:
                        deb[k], lon[k], pos[k] = reg.lc[k], reg.len[k] * 2, 0.0
                    actif[k] = on
            else:
                reg.w16(0xDFF0A0 + 16 * v + o, val)
        fin = int((t + 1) * par_tick)
        for k in range(4):
            if not actif[k] or reg.per[k] < 64:
                continue
            pas = HORLOGE / reg.per[k] / TAUX
            vol = min(reg.vol[k], 64) / 64
            for i in range(n, fin):
                if pos[k] >= lon[k]:
                    deb[k], lon[k], pos[k] = reg.lc[k], max(reg.len[k] * 2, 2), 0.0
                o = mem[deb[k] + int(pos[k])]
                s = (o - 256 if o > 127 else o) / 128 * vol
                sortie[i, 0 if k in (0, 3) else 1] += s
                pos[k] += pas
        n = fin
    return sortie[:n] / 2


def ecrire_wav(nom, s):
    d = (np.clip(s, -1, 1) * 32767).astype("<i2")
    with wave.open(nom, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(TAUX)
        w.writeframes(d.tobytes())


if __name__ == "__main__":
    p = Pilote()
    if sys.argv[1] == "musique":
        num = int(sys.argv[2])
        maxi = int(float(sys.argv[3]) * 50) if len(sys.argv) > 3 else 15000
        p.appel(0x500, num)
        vus, journal = {}, []
        for t in range(maxi):
            e = p.etat()
            if e in vus:
                print(f"bouclage : le tick {t} repete le tick {vus[e]} "
                      f"({(t - vus[e]) / 50:.1f} s de boucle)")
                break
            vus[e] = t
            journal.append(p.tick())
        print(f"{len(journal)} ticks, {sum(len(x) for x in journal)} ecritures")
        nom = os.path.join(ROOT, "shots", f"son_musique_{num}.wav")
    else:
        code = int(sys.argv[2], 16)
        p.appel(0x51C)
        p.appel(0x538, code)
        journal = [p.tick() for _ in range(250)]
        nom = os.path.join(ROOT, "shots", f"son_bruitage_{code:x}.wav")
    ecrire_wav(nom, rendre(journal))
    print(nom)
