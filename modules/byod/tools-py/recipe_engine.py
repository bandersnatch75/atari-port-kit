#!/usr/bin/env python3
"""Engine of the recipes of the converter (tools-py/recipe.py: the bytecode, its operations described there): the
Python reference of the 68030 one (src/convert.i, cv_recipe), and the engine of the conversion on a PC or a Mac
(tools-py/install_pc.py). Holds no value of the original: it runs a recipe on the player's data.

run(r, sources): r.code (words of the bytecode), r.names (names of the outputs); sources: {(space, index): bytes}
-> {name: bytearray}.
"""
import struct

import numpy as np

LOADER = [("loader_68000.bin", 0x68000), ("000500_code_intro.bin", 0x500),
          ("06c780_intro_2.bin", 0x6C780), ("0763c0_intro_image.bin", 0x763C0),
          ("06c780_intro_4.bin", 0x6C780), ("032000_brut_128k.bin", 0x32000),
          ("01e986_jeu_code.bin", 0x1E986), ("027620_jeu_2.bin", 0x27620),
          ("058f00_jeu_3.bin", 0x58F00)]
SP_MEM, SP_LOADER, SP_STATE, SP_FILE, SP_PLAYER = 0, 1, 2, 3, 4
CV_IMG_MAX = 0x80000                # bytes of the picture at most (cv_img of convert.i)
CV_COLS = 2048                      # colours of the colour list at most (cv_cols of convert.i)
SCREEN_W, SCREEN_H, SCREEN_TOP = 320, 200, 0x2C   # the Amiga screen of the sprites (amiga_screen.W, H, TOP)


def planes(idx):
    """Indexes (..., 16) -> plane words (..., 8): plane p = bit p of each pixel."""
    bits = (idx[..., None, :] >> np.arange(8)[:, None]) & 1  # (..., 8, 16)
    return (bits.astype(np.uint16) << np.arange(15, -1, -1).astype(np.uint16)).sum(-1).astype(">u2")


def reduce_3_4(rgba):
    """Reduction to 3/4 (ATTRACT_LOGO_SCALE) by area: each output pixel covers 4/3 x 4/3 input
    pixels (weights in thirds of a pixel, 16 in all); integers only, so that the 68030 converter
    makes the same (instead of PIL LANCZOS). -> rgb (h, w, 3) of the opaque part (average of the
    covered opaque pixels, rounded), opaque (more than half of the area covered)."""
    h, w = rgba.shape[:2]
    oh, ow = (3 * h + 2) // 4, (3 * w + 2) // 4

    def weights(n_in, n_out):
        out = []
        for j in range(n_out):                     # thirds 4j .. 4j + 3 -> input pixel third // 3
            ws = {}
            for k in range(4 * j, 4 * j + 4):
                if k // 3 < n_in:
                    ws[k // 3] = ws.get(k // 3, 0) + 1
            out.append(sorted(ws.items()))
        return out
    wy, wx = weights(h, oh), weights(w, ow)
    a = (rgba[..., 3] > 0).astype(np.int64)
    c = rgba[..., :3].astype(np.int64)
    rgb = np.zeros((oh, ow, 3), np.int64)
    opaque = np.zeros((oh, ow), bool)
    for j in range(oh):
        for i in range(ow):
            sa, sc = 0, np.zeros(3, np.int64)
            for y, ky in wy[j]:
                for x, kx in wx[i]:
                    k = ky * kx * a[y, x]
                    sa += k
                    sc += k * c[y, x]
            if 2 * sa > 16:
                opaque[j, i] = True
                rgb[j, i] = (2 * sc + sa) // (2 * sa)
    return rgb, opaque


def median_boxes(rgb, opaque, n):
    """make_assets.median_cut, as the engine makes it (op 40): -> picture of the box ranks + 1 (0:
    transparent), the words $0RGB of the boxes (in the order of the list of boxes)."""
    import numpy as np
    ys, xs = np.nonzero(opaque)
    px = rgb[ys, xs].astype(np.int64)
    box = np.zeros(len(px), np.int64)
    order = [0]
    while len(order) < n:
        best = None
        for pos, b in enumerate(order):
            sel = px[box == b]
            if len(sel) < 2:
                continue
            for ch in range(3):
                rg = int(sel[:, ch].max() - sel[:, ch].min())
                if rg > 0 and (best is None or rg > best[0]):
                    best = (rg, pos, ch)
        if best is None:
            break
        _, pos, ch = best
        idx = np.nonzero(box == order[pos])[0]
        srt = idx[np.argsort(px[idx, ch], kind="stable")]
        box[srt[len(srt) // 2:]] = len(order)
        order.insert(pos + 1, len(order))
    rank = {b: k for k, b in enumerate(order)}
    pic = np.zeros(opaque.shape, np.uint8)
    pic[ys, xs] = [rank[b] + 1 for b in box]
    ws = []
    for b in order:
        sel = px[box == b]
        avg = [(2 * int(sel[:, ch].sum()) + len(sel)) // (2 * len(sel)) for ch in range(3)]
        ws.append(sum(((v + 8) // 17) << s for v, s in zip(avg, (8, 4, 0))))
    return pic, ws


def sprite_lines(mem, ent):
    """Lines (2 words) of a sprite -> array (h, 16) of values 0..3."""
    vstart, vstop, _, _, a = ent
    h = vstop - vstart
    raw = np.frombuffer(mem[a:a + h * 4], ">u2").reshape(h, 2)
    bits = lambda w: (w[:, None] >> np.arange(15, -1, -1)) & 1  # noqa: E731
    return (bits(raw[:, 0]) | (bits(raw[:, 1]) << 1)).astype(np.uint8)


def sprite_regs(mem, ents, draw):
    """The sprites -> picture (200, 320) of colour registers (16-31, 0: none): engine op 27."""
    reg = np.zeros((SCREEN_H, SCREEN_W), np.uint8)
    ents = {i: [tuple(e) for e in ents.get(i, [])] for i in range(8)}
    for pair in range(4):
        even, odd = ents[2 * pair], ents[2 * pair + 1]
        attached_odd = {(e[0], e[2]): e for e in odd if e[3]}
        for spr, lst in ((2 * pair, even), (2 * pair + 1, odd)):
            if not draw >> spr & 1:
                continue
            for e in lst:
                if spr % 2 == 1 and e[3]:
                    continue
                px = sprite_lines(mem, e)
                att = attached_odd.get((e[0], e[2])) if spr % 2 == 0 else None
                if att is not None:
                    val, first = px | (sprite_lines(mem, att)[:len(px)] << 2), 16
                else:
                    val, first = px, 16 + 4 * pair
                y0, x0 = e[0] - SCREEN_TOP, e[2] - 0x81
                for dy in range(len(val)):
                    y = y0 + dy
                    if 0 <= y < SCREEN_H:
                        for dx in range(16):
                            x = x0 + dx
                            if 0 <= x < SCREEN_W and val[dy, dx]:
                                reg[y, x] = first + val[dy, dx]
    return reg


def videl(c):
    r, g, b = (((c >> 8) & 15) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17)
    return ((r & 0xFC) << 24) | ((g & 0xFC) << 16) | (b & 0xFC)


def run(r, sources):
    import numpy as np
    import planar
    ma_planes = planes
    code, pc, outs, cur, src, cols, img = r.code + [0], 0, {}, None, None, [], None
    while True:
        assert len(cols) <= CV_COLS, f"colour list: {len(cols)} > {CV_COLS} (cv_cols of convert.i)"
        assert img is None or img.size <= CV_IMG_MAX, f"picture of {img.size} bytes (cv_img of convert.i)"
        op = code[pc]
        if op == 0:
            return outs
        if op == 1:
            cur = bytearray()
            outs[r.names[code[pc + 1]]] = cur
            pc += 2
        elif op == 2:
            src = sources[(code[pc + 1], code[pc + 2])]
            pc += 3
        elif op == 3:
            off, n, step = (code[pc + 1] << 16) | code[pc + 2], code[pc + 3], code[pc + 4]
            cols += [struct.unpack(">H", src[off + step * i:off + step * i + 2])[0] for i in range(n)]
            pc += 5
        elif op in (4, 12):
            k0 = code[pc + 1] if op == 12 else 0
            for k in range(k0, k0 + 16):
                for c in cols:
                    ck = sum(max(((c >> s) & 15) - k, 0) << s for s in (0, 4, 8))
                    cur += struct.pack(">I", videl(ck))
            cols = []
            pc += 1 if op == 4 else 2
        elif op == 5:
            off = (code[pc + 1] << 16) | code[pc + 2]
            np_, rows, groups, nout = code[pc + 3:pc + 7]
            for y in range(rows):
                for g in range(groups):
                    for p in range(nout):
                        if p < np_:
                            o = off + 2 * ((p * rows + y) * groups + g)
                            cur += src[o:o + 2]
                        else:
                            cur += b"\0\0"
            pc += 7
        elif op == 6:
            off = (code[pc + 1] << 16) | code[pc + 2]
            wd, ht, np_, rs = code[pc + 3:pc + 7]
            ps = (code[pc + 7] << 16) | code[pc + 8]
            img = planar.planar_to_indices(src[off:], wd, ht, np_, plane_stride=ps, row_stride=rs)
            pc += 9
        elif op == 7:
            img = img.repeat(2, axis=1)
            pc += 1
        elif op == 8:
            n = code[pc + 1]
            ht, wd = img.shape
            groups = img.reshape(ht, wd // 16, 16)
            bits = (groups[..., None] >> np.arange(n)) & 1
            words = (bits * (1 << np.arange(15, -1, -1))[None, None, :, None]).sum(2)
            cur += words.astype(">u2").tobytes()
            pc += 2
        elif op == 9:
            for c in cols:
                cur += struct.pack(">I", videl(c))
            cols = []
            pc += 1
        elif op == 10:
            fb = src
            minus = np.unpackbits(np.frombuffer(fb[:640], np.uint8)).reshape(16, 320)
            caps = np.unpackbits(np.frombuffer(fb[640:640 + 16 * 52], np.uint8)).reshape(16, 416)
            pc += 1
        elif op == 11:
            off = (code[pc + 1] << 16) | code[pc + 2]
            put, end_after, visible = code[pc + 3:pc + 6]
            letters, t = [], 0
            for c in src[off:]:
                if c == 0xFF:
                    break
                if c >= 0x40:
                    g, d = caps[:, (c - 0x40) * 16:(c - 0x40) * 16 + 16], 8
                else:
                    g, d = minus[:, c * 10:c * 10 + 10], 5
                letters.append((t, g))
                t += d
            end = t + end_after
            wd = (2 * end + 2 + visible + 32 + 15) // 16 * 16
            band = np.zeros((16, wd), np.uint8)
            for tp, g in letters:
                x = put + 2 * tp
                band[:, x:x + g.shape[1]] |= g
            cur += np.packbits(band, axis=1).tobytes()
            pc += 6
        elif op == 21:
            cols += [0] * code[pc + 1]
            pc += 2
        elif op == 23:
            rows, n = code[pc + 1:pc + 3]
            t = np.array(code[pc + 3:pc + 3 + rows * n], np.uint8).reshape(rows, n)
            for y in range(rows):
                img[y] = t[y][img[y]]
            pc += 3 + rows * n
        elif op == 24:
            y0, y1, tile, groups, np_ = code[pc + 1:pc + 6]
            for y in range(y0, y1):
                ln = np.tile(img[y], tile)
                for sh in range(16):
                    g = np.stack([ln[16 * k + sh:16 * k + sh + 16] for k in range(groups)])
                    cur += ma_planes(g)[:, :np_].astype(">u2").tobytes()
            pc += 6
        elif op == 26:
            y0, y1, tile, groups = code[pc + 1:pc + 5]
            t = np.array(code[pc + 5:pc + 5 + 8 * (y1 - y0)], np.uint8).reshape(-1, 8)
            for y in range(y0, y1):
                ln = np.tile(img[y], tile)
                ind = t[y - y0][ln]
                for sh in range(16):
                    gi = np.stack([ind[16 * k + sh:16 * k + sh + 16] for k in range(groups)])
                    gt = np.stack([(ln == 0)[16 * k + sh:16 * k + sh + 16] for k in range(groups)])
                    w = np.concatenate([ma_planes(gt.astype(np.uint8))[:, :1], ma_planes(gi)], axis=1)
                    cur += w.astype(">u2").tobytes()
            pc += 5 + 8 * (y1 - y0)
        elif op == 27:
            draw, n = code[pc + 1:pc + 3]
            ents = {}
            for k in range(n):
                spr, v0, v1, h0, att, hi, lo = code[pc + 3 + 7 * k:pc + 10 + 7 * k]
                ents.setdefault(spr, []).append((v0, v1, h0, bool(att), (hi << 16) | lo))
            img = sprite_regs(src, ents, draw)
            pc += 3 + 7 * n
        elif op == 43:
            if (SP_PLAYER, 0) not in sources:
                pc += code[pc + 1]
            pc += 2
        elif op == 44:
            import painting
            rgb = painting.read_bmp(src)
            ppal, pn = painting.quantise(rgb)
            img = painting.dither(rgb, ppal, pn)
            pc += 1
        elif op == 45:
            for k in range(16):
                pk = np.clip(ppal - (ppal * k) // 15, 0, 255)
                for c in pk:
                    cur += struct.pack(">I", ((int(c[0]) & 0xFC) << 24) | ((int(c[1]) & 0xFC) << 16)
                                       | (int(c[2]) & 0xFC))
            pc += 1
        elif op == 42:
            w, h = code[pc + 1:pc + 3]
            nw = (w * h + 1) // 2
            bs = bytes(b for v in code[pc + 3:pc + 3 + nw] for b in (v >> 8, v & 0xFF))[:w * h]
            img = np.frombuffer(bs, np.uint8).reshape(h, w).copy()
            pc += 3 + nw
        elif op == 38:
            x0, y0, w, h = code[pc + 1:pc + 5]
            img[y0:y0 + h, x0:x0 + w] = 0
            pc += 5
        elif op == 39:
            rows, n = code[pc + 1:pc + 3]
            t = code[pc + 3:pc + 3 + rows * n]
            h, w = img.shape
            rgba = np.zeros((h, w, 4), np.uint8)
            for y in range(h):
                for k in range(1, n):
                    c = cols[t[y * n + k]]
                    rgba[y][img[y] == k] = [((c >> 8) & 15) * 17, ((c >> 4) & 15) * 17, (c & 15) * 17, 255]
            cols = []
            pc += 3 + rows * n
        elif op == 40:
            img, boxw = median_boxes(*reduce_3_4(rgba), code[pc + 1])
            pc += 2
        elif op == 41:
            cols += [boxw[k] for k in code[pc + 2:pc + 2 + code[pc + 1]]]
            pc += 2 + code[pc + 1]
        elif op == 28:
            x0, y0, w, h = code[pc + 1:pc + 5]
            img = img[y0:y0 + h, x0:x0 + w].copy()
            pc += 5
        elif op == 29:
            n = code[pc + 1]
            h, w = img.shape
            t = np.array(code[pc + 2:pc + 2 + h * n], np.uint8).reshape(h, n)
            ind = np.stack([t[y][img[y]] for y in range(h)])
            alpha = img > 0
            ng = (w + 30) // 16
            cur += struct.pack(">HH", h, ng)
            for sh in range(16):
                wide = np.zeros((h, 16 * ng), np.uint8)
                op_ = np.zeros((h, 16 * ng), np.uint8)
                wide[:, sh:sh + w] = ind
                op_[:, sh:sh + w] = alpha
                w8 = np.concatenate([ma_planes(op_.reshape(h, ng, 16))[..., :1],
                                     ma_planes(wide.reshape(h, ng, 16))], axis=-1)
                cur += w8.astype(">u2").tobytes()
            pc += 2 + h * n
        elif op == 31:
            off = (code[pc + 1] << 16) | code[pc + 2]
            nb, bstep, ns, astep, lines, y0, ht = code[pc + 3:pc + 10]
            img = np.zeros((ht, 16 * nb), np.uint8)
            for k in range(ns):
                for b in range(nb):
                    a = off + k * astep + b * bstep
                    raw = np.frombuffer(src[a:a + 4 * lines], ">u2").reshape(lines, 2).astype(np.int64)
                    bits = (raw[:, :, None] >> np.arange(15, -1, -1)) & 1
                    img[y0:y0 + lines, 16 * b:16 * b + 16] |= ((bits[:, 0] | (bits[:, 1] << 1))
                                                               << (2 * k)).astype(np.uint8)
            pc += 10
        elif op == 32:
            img = np.fliplr(img).copy()
            pc += 1
        elif op == 33:
            x0 = code[pc + 1]
            t = np.array(code[pc + 2:pc + 18], np.uint8)
            ht, wd = img.shape
            wide = np.zeros((ht, 48), np.uint8)
            trans = np.ones((ht, 48), np.uint8)
            wide[:, x0:x0 + wd] = t[img]
            trans[:, x0:x0 + wd] = img == 0
            for y in range(ht):
                for g in range(3):
                    cur += ma_planes(trans[y, 16 * g:16 * g + 16])[:1].tobytes()
                    cur += ma_planes(wide[y, 16 * g:16 * g + 16]).tobytes()
            pc += 18
        elif op == 34:
            x0 = code[pc + 1]
            ht, wd = img.shape
            t = np.array(code[pc + 2:pc + 2 + 16 * ht], np.uint8).reshape(ht, 16)
            wide = np.zeros((ht, 48), np.uint8)
            trans = np.ones((ht, 48), np.uint8)
            wide[:, x0:x0 + wd] = np.stack([t[y][img[y]] for y in range(ht)])
            trans[:, x0:x0 + wd] = img == 0
            for y in range(ht):
                for g in range(3):
                    cur += ma_planes(trans[y, 16 * g:16 * g + 16])[:1].tobytes()
                    cur += ma_planes(wide[y, 16 * g:16 * g + 16]).tobytes()
            pc += 2 + 16 * ht
        elif op == 35:
            off, n = (code[pc + 1] << 16) | code[pc + 2], code[pc + 3]
            acc = 0
            for k in range(n):
                kd, so, arg = code[pc + 4 + 3 * k:pc + 7 + 3 * k]
                a = off + so
                if kd == 0:
                    cur += struct.pack(">H", arg)
                elif kd == 1:
                    cur += src[a:a + 1]
                elif kd == 2:
                    cur += struct.pack(">H", src[a])
                elif kd == 3:
                    cur += struct.pack(">h", struct.unpack("b", src[a:a + 1])[0])
                elif kd == 4:
                    cur += src[a:a + 2]
                elif kd == 6:
                    cur += struct.pack(">H", 1 if src[a] else 0)
                elif kd == 7:
                    cur += struct.pack(">h", struct.unpack(">h", src[a:a + 2])[0] // arg)
                elif kd == 8:
                    if struct.unpack(">H", src[a:a + 2])[0] == arg & 0xFFF:
                        acc |= arg >> 12
                elif kd == 9:
                    cur += struct.pack(">H", acc | arg)
                    acc = 0
                elif kd == 10:
                    cur += struct.pack(">H", (struct.unpack(">H", src[a:a + 2])[0] - arg) & 0xFFFF)
                elif kd == 11:
                    cur += struct.pack(">H", 1 if src[a:a + 2] != b"\0\0" else 0)
            pc += 4 + 3 * n
        elif op == 36:
            n = code[pc + 1]
            h, w = img.shape
            t = np.array(code[pc + 2:pc + 2 + h * n], np.uint8).reshape(h, n)
            ind = np.stack([t[y][img[y]] for y in range(h)])
            alpha = img > 0
            ng = (w + 30) // 16
            cur += struct.pack(">HH", h, ng | 0x8000)
            for sh in range(0, 16, 2):
                wide = np.zeros((h, 16 * ng), np.uint8)
                op_ = np.zeros((h, 16 * ng), np.uint8)
                wide[:, sh:sh + w] = ind
                op_[:, sh:sh + w] = alpha
                w8 = np.concatenate([ma_planes(op_.reshape(h, ng, 16))[..., :1],
                                     ma_planes(wide.reshape(h, ng, 16))], axis=-1)
                cur += w8.astype(">u2").tobytes()
            pc += 2 + h * n
        elif op == 37:
            groups, np_ = code[pc + 1:pc + 3]
            h, w = img.shape
            for sh in range(16):
                wide = np.zeros((h, 16 * groups), np.uint8)
                wide[:, sh:sh + w] = img
                cur += ma_planes(wide.reshape(h, groups, 16))[..., :np_].tobytes()
            pc += 3
        elif op == 30:
            off = (code[pc + 1] << 16) | code[pc + 2]
            n, size, out, sg = code[pc + 3:pc + 7]
            fi = {1: "b", 2: "h"}[size] if sg else {1: "B", 2: "H"}[size]
            fo = {1: "b", 2: "h"}[out] if sg else {1: "B", 2: "H"}[out]
            vals = struct.unpack(f">{n}{fi}", src[off:off + size * n])
            cur += struct.pack(f">{n}{fo}", *vals)
            pc += 7
        elif op == 25:
            n = (code[pc + 1] << 16) | code[pc + 2]
            ws = code[pc + 3:pc + 3 + (n + 1) // 2]
            cur += bytes(b for w in ws for b in (w >> 8, w & 0xFF))[:n]
            pc += 3 + (n + 1) // 2
        elif op == 13:
            n, fmt = code[pc + 1] & 0x7FFF, ">HI" if code[pc + 1] & 0x8000 else ">II"
            for k in range(n):
                cur += struct.pack(fmt, code[pc + 2 + k], videl(cols[k]))
            cols = []
            pc += 2 + n
        elif op == 22:
            groups, x0, right = code[pc + 1:pc + 4]
            ht, wd = img.shape
            for sh in range(16):
                wide = np.zeros((ht, 16 * groups), np.uint8)
                inside = np.zeros((ht, 16 * groups), np.uint8)
                x = sh + x0 - wd if right else sh + x0
                wide[:, x:x + wd] = img << 5
                inside[:, x:x + wd] = 1
                g = np.concatenate([ma_planes(inside.reshape(ht, groups, 16))[..., :1],
                                    ma_planes(wide.reshape(ht, groups, 16))[..., 5:]], axis=-1)
                cur += g.astype(">u2").tobytes()
            pc += 4
        elif op == 14:
            n = code[pc + 1]
            img = np.array(code[pc + 2:pc + 2 + n], np.uint8)[img]
            pc += 2 + n
        elif op == 15:
            img = np.concatenate([img] * code[pc + 1], axis=1)
            pc += 2
        elif op == 16:
            groups, np_ = code[pc + 1:pc + 3]
            for sh in range(16):
                g = np.stack([img[:, 16 * k + sh:16 * k + sh + 16] for k in range(groups)], 1)
                cur += ma_planes(g)[..., :np_].astype(">u2").tobytes()
            pc += 3
        elif op == 17:
            cur += bytes((code[pc + 1] << 16) | code[pc + 2])
            pc += 3
        elif op == 18:
            off, n = (code[pc + 1] << 16) | code[pc + 2], (code[pc + 3] << 16) | code[pc + 4]
            cur += src[off:off + n]
            pc += 5
        elif op == 19:
            off = (code[pc + 1] << 16) | code[pc + 2]
            n, ln, step, pad = code[pc + 3:pc + 7]
            for k in range(n):
                cur += src[off + k * step:off + k * step + ln] + bytes(pad)
            pc += 7
        elif op == 20:
            off, n, mask = (code[pc + 1] << 16) | code[pc + 2], code[pc + 3], code[pc + 4]
            for sh in [s for s in range(16) if mask >> s & 1]:
                for t in range(n):
                    wide = np.zeros((25, 48), np.uint8)
                    wide[:, sh:sh + 32] = planar.planar_to_indices(src[off + 300 * t:], 32, 25, 3) << 5
                    cur += ma_planes(wide.reshape(25, 3, 16))[..., 5:].astype(">u2").tobytes()
            pc += 5
        else:
            raise ValueError(f"op {op} at {pc}")
