from PIL import Image, ImageDraw, ImageFont, ImageFilter
F = "/Users/laurent/Projets/dangerous-falcon/assets/DangerousDeco.ttf"
LOGO = "/Users/laurent/Projets/dangerous-pc/data/menu/logo.png"
CW, CH = 2560, 1440

def logo(width=1400):
    im = Image.open(LOGO).convert("RGBA")
    s = width / im.width
    return im.resize((int(im.width * s), int(im.height * s)), Image.LANCZOS)

def card(out, lines, bg=(12, 16, 28)):
    W = Image.new("RGB", (CW, CH), bg)
    d = ImageDraw.Draw(W)
    lg = logo()
    lx = (CW - lg.width) // 2
    ly = 300
    shadow = Image.new("RGBA", lg.size, (0, 0, 0, 0))
    shadow.paste(Image.new("RGBA", lg.size, (0, 0, 0, 180)), mask=lg.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(8))
    W.paste(shadow, (lx + 5, ly + 5), shadow)
    W.paste(lg, (lx, ly), lg)
    y = ly + lg.height + 80
    for t, size, col in lines:
        f = ImageFont.truetype(F, size)
        w = d.textlength(t, font=f)
        d.text(((CW - w) / 2, y), t, font=f, fill=col)
        y += int(size * 1.65)
    W.save(out)
    print(out)

def card_end(out, lines, bg=(12, 16, 28)):
    W = Image.new("RGB", (CW, CH), bg)
    d = ImageDraw.Draw(W)
    lg = logo(1000)
    lx = (CW - lg.width) // 2
    ly = 280
    shadow = Image.new("RGBA", lg.size, (0, 0, 0, 0))
    shadow.paste(Image.new("RGBA", lg.size, (0, 0, 0, 180)), mask=lg.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(8))
    W.paste(shadow, (lx + 5, ly + 5), shadow)
    W.paste(lg, (lx, ly), lg)
    y = ly + lg.height + 100
    for t, size, col in lines:
        f = ImageFont.truetype(F, size)
        w = d.textlength(t, font=f)
        d.text(((CW - w) / 2, y), t, font=f, fill=col)
        y += int(size * 1.65)
    W.save(out)
    print(out)

INK = (230, 230, 220)
RED = (220, 50, 30)
G = (120, 120, 130)

card("card_mac.png", [
    ("MAC AND PC VERSION", 72, INK),
    ("RECORDED FROM THE GAME, 1440P, 60 FPS", 46, G),
])
card("card_32.png", [
    ("ATARI FALCON030", 72, INK),
    ("68030 32 MHZ, FAST RAM, 14 MB", 56, INK),
    ("RECORDED WITH THE HATARI EMULATOR", 46, G),
])
card("card_16.png", [
    ("ATARI FALCON030", 72, INK),
    ("STANDARD MACHINE: 16 MHZ, 14 MB", 56, INK),
    ("RECORDED WITH THE HATARI EMULATOR", 46, G),
])
card_end("card_end.png", [
    ("AN ORIGINAL GAME BY BANDERSNATCH GAMES", 60, INK),
    ("ORIGINAL SCORE BUILT WITH SUNO", 48, RED),
    ("ATARI FALCON030, MAC, PC", 48, G),
])
