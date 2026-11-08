#!/usr/bin/env python3
"""Migrate falcon.i: save/restore Videl timing registers (SVGA: Screenblaster/Blowup).

Usage: videl-save.py PROJECT_DIR [--write]
  Without --write: dry run, shows what would change.
  With --write: applies the patches.
"""
import re, sys, os

SAVE_CALL = '\tbsr\tsave_videl\t\t; Videl timing registers (SVGA: Screenblaster/Blowup)\n'

OLD_EXIT = (
    '\ttst.w\tmachine_tt\n'
    '\tbeq.s\t.pr\n'
    '\tbsr\ttt_palette_restore\n'
    '.pr:'
)
NEW_EXIT = (
    '\ttst.w\tmachine_tt\n'
    '\tbne.s\t.tt_pr\n'
    '\tbsr\trestore_videl\t\t; Falcon: Videl timing (SVGA modes)\n'
    '\tbra.s\t.pr\n'
    '.tt_pr:\tbsr\ttt_palette_restore\n'
    '.pr:'
)

ROUTINES = """\
; Save the Videl timing and mode registers (Falcon only, in supervisor mode). Called at startup
; before any mode change: captures SVGA modes (Screenblaster/Blowup with dhedberg adapter) that
; VsetMode(-1) may not report. restore_videl writes them back at exit after VsetScreen.
; Changes a0-a1.
VIDEL_REGS\tequ\t17
save_videl:
\tlea\t$ffff8200.w,a0
\tlea\tvidel_saved,a1
\tmove.w\t$0e(a0),(a1)+\t\t; line offset
\tmove.w\t$10(a0),(a1)+\t\t; VWRAP
\tmove.w\t$66(a0),(a1)+\t\t; SPSHIFT
\tmove.w\t$82(a0),(a1)+\t\t; HHT
\tmove.w\t$84(a0),(a1)+\t\t; HBB
\tmove.w\t$86(a0),(a1)+\t\t; HBE
\tmove.w\t$88(a0),(a1)+\t\t; HDB
\tmove.w\t$8a(a0),(a1)+\t\t; HDE
\tmove.w\t$90(a0),(a1)+\t\t; HSS
\tmove.w\t$a0(a0),(a1)+\t\t; VFT
\tmove.w\t$a2(a0),(a1)+\t\t; VBB
\tmove.w\t$a4(a0),(a1)+\t\t; VBE
\tmove.w\t$a6(a0),(a1)+\t\t; VDB
\tmove.w\t$a8(a0),(a1)+\t\t; VDE
\tmove.w\t$aa(a0),(a1)+\t\t; VSS
\tmove.w\t$ac(a0),(a1)+\t\t; VCO
\tmove.w\t$c0(a0),(a1)+\t\t; VCLK
\trts

; Restore the Videl registers saved by save_videl (Falcon only). Called after VsetScreen, which
; restores screen addresses and TOS bookkeeping; this fixes up the timing registers for SVGA
; modes that VsetScreen does not know about. Changes a0-a1.
restore_videl:
\tlea\t$ffff8200.w,a0
\tlea\tvidel_saved,a1
\tmove.w\t(a1)+,$0e(a0)\t\t; line offset
\tmove.w\t(a1)+,$10(a0)\t\t; VWRAP
\tmove.w\t(a1)+,$66(a0)\t\t; SPSHIFT
\tmove.w\t(a1)+,$82(a0)\t\t; HHT
\tmove.w\t(a1)+,$84(a0)\t\t; HBB
\tmove.w\t(a1)+,$86(a0)\t\t; HBE
\tmove.w\t(a1)+,$88(a0)\t\t; HDB
\tmove.w\t(a1)+,$8a(a0)\t\t; HDE
\tmove.w\t(a1)+,$90(a0)\t\t; HSS
\tmove.w\t(a1)+,$a0(a0)\t\t; VFT
\tmove.w\t(a1)+,$a2(a0)\t\t; VBB
\tmove.w\t(a1)+,$a4(a0)\t\t; VBE
\tmove.w\t(a1)+,$a6(a0)\t\t; VDB
\tmove.w\t(a1)+,$a8(a0)\t\t; VDE
\tmove.w\t(a1)+,$aa(a0)\t\t; VSS
\tmove.w\t(a1)+,$ac(a0)\t\t; VCO
\tmove.w\t(a1)+,$c0(a0)\t\t; VCLK
\trts

"""

BSS_LINE = 'videl_saved:\tds.w\tVIDEL_REGS\t; Videl timing registers saved at startup (save_videl)\n'


def migrate(path, write):
    fi = os.path.join(path, 'src', 'falcon.i')
    if not os.path.isfile(fi):
        print(f'  {fi}: not found')
        return False

    with open(fi) as f:
        text = f.read()

    if 'save_videl' in text:
        print(f'  already patched')
        return True

    patches = 0

    # 1. Insert bsr save_videl after move.w d0,old_mode
    anchor = '\tmove.w\td0,old_mode\n'
    if anchor in text:
        text = text.replace(anchor, anchor + SAVE_CALL, 1)
        patches += 1
        print(f'  [1] save_videl call inserted')
    else:
        print(f'  [1] FAILED: anchor not found (move.w d0,old_mode)')

    # 2. Replace exit restore pattern
    if OLD_EXIT in text:
        text = text.replace(OLD_EXIT, NEW_EXIT, 1)
        patches += 1
        print(f'  [2] exit restore patched')
    else:
        print(f'  [2] FAILED: exit pattern not found')

    # 3. Insert routines before measure_vbl (find the comment block above it)
    # Look for the comment block that ends at measure_vbl:
    m = re.search(r'(^; .*(?:VBL rate|Timer C|measure_vbl|mesure_vbl).*\n(?:; .*\n)*measure_vbl:)',
                  text, re.MULTILINE)
    if m:
        text = text[:m.start()] + ROUTINES + text[m.start():]
        patches += 1
        print(f'  [3] save_videl/restore_videl routines inserted')
    else:
        # fallback: insert right before measure_vbl:
        anchor_mv = 'measure_vbl:\n'
        if anchor_mv in text:
            text = text.replace(anchor_mv, ROUTINES + anchor_mv, 1)
            patches += 1
            print(f'  [3] routines inserted (fallback: before measure_vbl label)')
        else:
            print(f'  [3] FAILED: measure_vbl not found')

    # 4. Insert videl_saved in BSS after old_mode
    bss_anchor = 'old_mode:\tds.w\t1\n'
    if bss_anchor in text:
        text = text.replace(bss_anchor, bss_anchor + BSS_LINE, 1)
        patches += 1
        print(f'  [4] videl_saved added to BSS')
    else:
        print(f'  [4] FAILED: old_mode BSS not found')

    if patches == 4:
        if write:
            with open(fi, 'w') as f:
                f.write(text)
            print(f'  OK (written)')
        else:
            print(f'  OK (dry run, use --write to apply)')
        return True
    else:
        print(f'  INCOMPLETE ({patches}/4 patches)')
        return False


if __name__ == '__main__':
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    project = sys.argv[1]
    write = '--write' in sys.argv
    name = os.path.basename(os.path.abspath(project))
    print(f'{name}:')
    ok = migrate(project, write)
    sys.exit(0 if ok else 1)
