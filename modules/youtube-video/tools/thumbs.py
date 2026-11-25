"""The YouTube thumbnails (1280x720): a racing frame of the game, its title over it, the version's badge."""
import io, sys, avi
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageChops
F = "/Users/laurent/Projets/dangerous-falcon/assets/DangerousDeco.ttf"
W, H = 1280, 720
SRC = [int(y * 5 / 6 + 0.58) for y in range(480)]; ROWS = [SRC.index(i) for i in range(400)]
RED = (220, 50, 30)

def falcon(path, vbl, zoom=4, ox=0.5, oy=0.5):
    for k, (png, pcm) in enumerate(avi.frames(path)):
        if k == vbl:
            a = np.asarray(Image.open(io.BytesIO(png)).convert("RGB"))[ROWS][24:376:2, ::2]
            im = Image.fromarray(a).resize((320 * zoom, 176 * zoom), Image.NEAREST)
            if zoom == 4:
                out = Image.new("RGB", (W, H)); out.paste(im.crop((0, 0, W, 1)).resize((W, 16)), (0, 0)); out.paste(im, (0, 16)); return out
            x, y = int((im.width - W) * ox), int((im.height - H) * oy)
            return im.crop((x, y, x + W, y + H))

def mac(path, z=1.0, fx=0.5, fy=0.5, down=0):
    im = Image.open(path).convert("RGB"); w, h = int(im.width / z), int(im.height / z)
    x, y = int((im.width - w) * fx), int((im.height - h) * fy)
    im = im.crop((x, y, x + w, y + h)).resize((W, H), Image.LANCZOS)
    if down:
        o = Image.new("RGB", (W, H)); top = im.crop((0, 0, W, 40)).resize((W, down + 40), Image.BICUBIC); o.paste(top, (0, 0)); o.paste(im.crop((0, 40, W, H - down)), (0, down + 40)); im = o
    acc = np.zeros((H, W, 3), float); n = 14
    for i in range(n):
        s = 1 + 0.07 * i / n; w, h = int(W * s), int(H * s); cx, cy = int((w - W) * 0.5), int((h - H) * 0.45)
        acc += np.asarray(im.resize((w, h), Image.BILINEAR).crop((cx, cy, cx + W, cy + H)), float)
    yy, xx = np.mgrid[0:H, 0:W]; d = np.hypot((xx - W * .5) / (W * .5), (yy - H * .52) / (H * .5))
    m = (np.clip((d - 0.7) / 0.5, 0, 1) * np.clip((yy - 330) / 120, 0.12, 1))[..., None]
    return Image.fromarray((np.asarray(im, float) * (1 - m) + acc / n * m).astype("uint8"))

def grade(im, sat=1.2, con=1.08):
    im = ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(sat)).enhance(con)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    top = np.clip(1 - yy / 300, 0, 1) ** 1.2 * 0.62
    bot = np.clip((yy - 500) / 220, 0, 1) ** 1.3 * 0.55
    vig = np.clip(np.hypot((xx - W / 2) / (W / 2), (yy - H / 2) / (H / 2)) - 0.85, 0, 1) * 0.5
    k = 1 - np.clip(top + bot + vig, 0, 0.85)
    return Image.fromarray((np.asarray(im, float) * k[..., None]).astype("uint8"))

LOGO = "/Users/laurent/Projets/dangerous-pc/data/menu/logo.png"

def put_title(im, width=1050, y=10):
    logo = Image.open(LOGO).convert("RGBA")
    s = width / logo.width
    logo = logo.resize((int(logo.width * s), int(logo.height * s)), Image.LANCZOS)
    x = (W - logo.width) // 2
    shadow = Image.new("RGBA", logo.size, (0, 0, 0, 0))
    shadow.paste(Image.new("RGBA", logo.size, (0, 0, 0, 160)), mask=logo.split()[3])
    shadow = shadow.filter(ImageFilter.GaussianBlur(6))
    im.paste(shadow, (x + 4, y + 4), shadow)
    im.paste(logo, (x, y), logo)
    return im

def badge(im, big, small):
    d = ImageDraw.Draw(im, "RGBA"); f1 = ImageFont.truetype(F, 56); f2 = ImageFont.truetype(F, 30)
    w = max(d.textlength(big, font=f1), d.textlength(small, font=f2)); hh = 118; y0 = H - hh; x1 = 36 + w + 26; s = 34
    d.polygon([(0, y0), (x1 + s, y0), (x1, H), (0, H)], fill=(12, 16, 28, 215))
    d.polygon([(x1 + s + 8, y0), (x1 + s + 26, y0), (x1 + 26, H), (x1 + 8, H)], fill=RED + (255,))
    d.text((34, y0 + 8), big, font=f1, fill=(255, 255, 255, 255))
    d.text((36, y0 + 72), small, font=f2, fill=(255, 140, 80, 255))
    return im

def make(name, bg, big, small, sat=1.2):
    im = badge(put_title(grade(bg, sat)), big, small)
    im.save(f"thumbs/{name}.png"); im.convert("RGB").save(f"thumbs/{name}.jpg", quality=93); print(name)

if __name__ == "__main__":
    make("mac_a", mac("thumbs/mac_src.png", 1.0, down=80), "MAC AND PC", "1440P 60 FPS", 1.25)
    make("f32_a", falcon("out/a32r2.avi", 1700, zoom=5, oy=0), "ATARI FALCON030", "32 MHZ AND FAST RAM")
    make("f16_a", falcon("out/a16r2.avi", 1700, zoom=5, oy=0), "ATARI FALCON030", "STANDARD 16 MHZ")
