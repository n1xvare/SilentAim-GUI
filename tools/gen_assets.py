"""Generates all PNG assets for the NOVA Roblox GUI (white glyphs on transparent bg)."""
import math, os, random
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

OUT = os.path.join(os.path.dirname(__file__), "..", "assets")
os.makedirs(OUT, exist_ok=True)
S = 512  # supersample canvas
W = (255, 255, 255, 255)

def canvas():
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)

def save(im, name, size=128):
    im.resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name))

def rrect(d, box, r, **kw):
    d.rounded_rectangle(box, r, **kw)

# --- sparkle logo (4-point star) ---
im, d = canvas(); c = S // 2
pts = []
for i in range(64):
    a = i / 64 * 2 * math.pi
    k = abs(math.cos(2 * a)) ** 1.0
    r = 40 + (225 - 40) * (abs(math.cos(a)) ** 3 + abs(math.sin(a)) ** 3) ** 1.0
    # astroid-like 4-point star
    x = c + 225 * math.copysign(abs(math.cos(a)) ** 3, math.cos(a))
    y = c + 225 * math.copysign(abs(math.sin(a)) ** 3, math.sin(a))
    pts.append((x, y))
d.polygon(pts, fill=W)
# add little accent star
pts2 = []
for i in range(48):
    a = i / 48 * 2 * math.pi
    pts2.append((400 + 52 * math.copysign(abs(math.cos(a)) ** 3, math.cos(a)),
                 112 + 52 * math.copysign(abs(math.sin(a)) ** 3, math.sin(a))))
d.polygon(pts2, fill=W)
save(im, "logo.png")

# --- gamepad ---
im, d = canvas()
rrect(d, (70, 160, 442, 350), 95, fill=W)
d.ellipse((60, 230, 180, 440), fill=W); d.ellipse((332, 230, 452, 440), fill=W)
cut = (0, 0, 0, 0)
d.rectangle((140, 235, 210, 255), fill=cut); d.rectangle((165, 210, 185, 280), fill=cut)
d.ellipse((310, 215, 345, 250), fill=cut); d.ellipse((350, 245, 385, 280), fill=cut)
save(im, "gamepad.png")

# --- crosshair / target ---
im, d = canvas()
d.ellipse((90, 90, 422, 422), outline=W, width=34)
d.ellipse((215, 215, 297, 297), fill=W)
for box in [(240, 20, 272, 150), (240, 362, 272, 492), (20, 240, 150, 272), (362, 240, 492, 272)]:
    d.rectangle(box, fill=W)
save(im, "crosshair.png")

# --- scan (corner brackets + bar) ---
im, d = canvas()
L, T, B, w = 70, 150, 90, 36
for (x0, y0, sx, sy) in [(70, 70, 1, 1), (442, 70, -1, 1), (70, 442, 1, -1), (442, 442, -1, -1)]:
    d.rectangle((min(x0, x0 + sx * 140), min(y0, y0 + sy * w), max(x0, x0 + sx * 140), max(y0, y0 + sy * w)), fill=W)
    d.rectangle((min(x0, x0 + sx * w), min(y0, y0 + sy * 140), max(x0, x0 + sx * w), max(y0, y0 + sy * 140)), fill=W)
d.rectangle((150, 236, 362, 276), fill=W)
save(im, "scan.png")

# --- satellite dish / radar ---
im, d = canvas()
d.pieslice((60, 60, 400, 400), 100, 280, fill=W)
d.pieslice((105, 105, 355, 355), 100, 280, fill=(0, 0, 0, 0))
d.pieslice((60, 60, 400, 400), 100, 280, fill=None, outline=W, width=6)
d.polygon([(150, 150), (190, 110), (400, 320), (360, 360)], fill=W)
d.line((270, 270, 420, 420), fill=W, width=34)
d.ellipse((380, 380, 470, 470), fill=W)
for r in (70, 120):
    d.arc((440 - r * 2, 72 - r * 2 + 90 - 90 + 0, 440, 72 + r * 2), 90, 180, fill=W, width=22)
save(im, "radar.png")

# --- rocket ---
im, d = canvas()
d.polygon([(256, 40), (350, 130), (350, 330), (162, 330), (162, 130)], fill=W)
d.polygon([(162, 250), (90, 360), (162, 340)], fill=W)
d.polygon([(350, 250), (422, 360), (350, 340)], fill=W)
d.polygon([(200, 350), (256, 470), (312, 350)], fill=W)
d.ellipse((216, 150, 296, 230), fill=(0, 0, 0, 0))
save(im, "rocket.png")

# --- gear ---
im, d = canvas(); c = 256
d.ellipse((120, 120, 392, 392), fill=W)
for i in range(8):
    a = i * math.pi / 4
    cx, cy = c + 190 * math.cos(a), c + 190 * math.sin(a)
    pts = []
    for sx, sy in [(-45, -60), (45, -60), (45, 60), (-45, 60)]:
        pts.append((cx + sx * math.cos(a + math.pi/2) * -1 + sy * math.cos(a) * 0.0 + 0,
                    cy))
    rect = Image.new("RGBA", (S, S), (0, 0, 0, 0)); rd = ImageDraw.Draw(rect)
    rd.rounded_rectangle((c - 50, c - 235, c + 50, c - 120), 20, fill=W)
    rect = rect.rotate(-math.degrees(a) - 90, center=(c, c), resample=Image.BICUBIC)
    im.alpha_composite(rect)
d = ImageDraw.Draw(im)
# hole: punch via alpha
hole = Image.new("L", (S, S), 255); hd = ImageDraw.Draw(hole); hd.ellipse((186, 186, 326, 326), fill=0)
a = np.array(im); a[..., 3] = (a[..., 3].astype(int) * np.array(hole) // 255).astype("uint8")
save(Image.fromarray(a), "gear.png")

# --- search ---
im, d = canvas()
d.ellipse((60, 60, 340, 340), outline=W, width=50)
d.line((300, 300, 450, 450), fill=W, width=58)
d.ellipse((421, 421, 479, 479), fill=W); d.ellipse((277, 277, 335, 335), fill=None)
save(im, "search.png")

# --- moon ---
im, d = canvas()
d.ellipse((60, 60, 452, 452), fill=W)
d.ellipse((150, 20, 520, 390), fill=(0, 0, 0, 0))
save(im, "moon.png")

# --- sun ---
im, d = canvas()
d.ellipse((156, 156, 356, 356), fill=W)
for i in range(8):
    a = i * math.pi / 4
    d.line((256 + 170 * math.cos(a), 256 + 170 * math.sin(a), 256 + 225 * math.cos(a), 256 + 225 * math.sin(a)), fill=W, width=32)
save(im, "sun.png")

# --- chevron ---
im, d = canvas()
d.line((110, 180, 256, 330, 402, 180), fill=W, width=60, joint="curve")
save(im, "chevron.png")

# --- check ---
im, d = canvas()
d.line((100, 270, 220, 380, 420, 140), fill=W, width=64, joint="curve")
save(im, "check.png")

# --- drag-grip dots ---
im, d = canvas()
for x in (170, 342):
    for y in (110, 256, 402):
        d.ellipse((x - 36, y - 36, x + 36, y + 36), fill=W)
save(im, "grip.png")

# --- resize corner ---
im, d = canvas()
for k in (0, 1, 2):
    off = 120 * k
    d.line((470, 200 + off, 200 + off, 470), fill=W, width=36)
save(im, "resize.png")

# --- grain tile (frosted glass) ---
rng = np.random.default_rng(7)
g = rng.normal(0.5, 0.25, (256, 256)).clip(0, 1)
a = (g * 255).astype("uint8")
rgba = np.dstack([np.full_like(a, 255), np.full_like(a, 255), np.full_like(a, 255), (a * 0.18).astype("uint8")])
Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "grain.png"))

# --- diagonal sheen (hover glare) 256x64, white alpha stripes soft ---
w, h = 512, 128
yy, xx = np.mgrid[0:h, 0:w]
t = (xx + yy * 1.6) / (w + h * 1.6)
band = np.exp(-((t - 0.5) / 0.14) ** 2) * 0.9 + np.exp(-((t - 0.74) / 0.05) ** 2) * 0.45
alpha = (band.clip(0, 1) * 255).astype("uint8")
sh = np.dstack([np.full_like(alpha, 255)] * 3 + [alpha])
Image.fromarray(sh, "RGBA").save(os.path.join(OUT, "sheen.png"))

# --- soft shadow 9-slice (128x128, corner radius ~ 40) ---
sz = 256
base = Image.new("L", (sz, sz), 0)
ImageDraw.Draw(base).rounded_rectangle((64, 64, sz - 64, sz - 64), 40, fill=255)
base = base.filter(ImageFilter.GaussianBlur(26))
sh = Image.new("RGBA", (sz, sz), (0, 0, 0, 0)); sh.putalpha(base)
sh.save(os.path.join(OUT, "shadow.png"))

# --- glass top-light radial glow 256x128 ---
w, h = 512, 256
yy, xx = np.mgrid[0:h, 0:w]
r = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy) / h) ** 2)
glow = (1 - r).clip(0, 1) ** 2.2
gl = np.dstack([np.full((h, w), 255, "uint8")] * 3 + [(glow * 255).astype("uint8")])
Image.fromarray(gl, "RGBA").save(os.path.join(OUT, "glow.png"))

# --- foggy-forest-ish preview backdrop for README (not used in-game) ---
print("assets:", sorted(os.listdir(OUT)))
