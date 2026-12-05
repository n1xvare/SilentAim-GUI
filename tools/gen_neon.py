"""Generate NOVA's soft neon rim texture (white RGBA, tinted in-game via ImageColor3).

UIStroke can only draw a hard hairline, so the soft glow is baked into a 9-slice PNG.
The texture is rendered at 4x and drawn in-game with SliceScale <= 0.25, so Roblox always
*downsamples* it (smooth) instead of stretching a tiny image (pixelated).
Only the outline and the glow OUTSIDE it are drawn; the inside stays empty so the element's
own fill is not hazed over.  Pure stdlib (zlib + struct), no Pillow needed.

  python -I tools/gen_neon.py assets/neon.png

Layout at 4x (256x256): margin 48, corner radius 40 (= 10 at 1x), core 4.6 (= 1.15px at 1x).
SliceCenter = Rect(96, 96, 160, 160); in-game SliceScale = 0.25 * radius / 10.
"""
import math
import struct
import sys
import zlib

K = 4                 # supersampling factor of the texture itself
SIZE = 64 * K
MARGIN = 12 * K       # room for the outer glow
RADIUS = 10 * K
CORE = 1.15 * K       # core line width
SIGMA = 2.0 * K       # glow softness
GLOW_ALPHA = 0.5


def sd_rrect(x, y):
    """Signed distance to the rounded rect (negative inside)."""
    x0 = y0 = MARGIN + 0.5
    x1 = y1 = SIZE - MARGIN - 0.5
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - RADIUS, (y1 - y0) / 2 - RADIUS
    qx, qy = abs(x - cx) - hx, abs(y - cy) - hy
    outside = math.hypot(max(qx, 0), max(qy, 0))
    inside = min(max(qx, qy), 0)
    return outside + inside - RADIUS


def write_png(path, alpha):
    """alpha: list of rows of floats 0..1 -> white RGBA png."""
    h, w = len(alpha), len(alpha[0])
    raw = b"".join(b"\x00" + b"".join(bytes((255, 255, 255, int(round(min(a, 1.0) * 255)))) for a in row)
                   for row in alpha)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, len(png), "bytes", w, "x", h)


def pieces(prefix):
    """Manual 9-slice pieces (Roblox ignores SliceCenter for getcustomasset images in some executors):
    <prefix>_c.png  top-left corner, 88x88  (other corners = same image rotated 90/180/270)
    <prefix>_h.png  top edge strip,   8x88  (bottom edge = rotated 180)
    <prefix>_v.png  left edge strip, 88x8   (right edge  = rotated 180)"""
    alpha = render_ring()
    c = 88
    write_png(prefix + "_c.png", [row[0:c] for row in alpha[0:c]])
    write_png(prefix + "_h.png", [row[124:132] for row in alpha[0:c]])
    write_png(prefix + "_v.png", [row[0:c] for row in alpha[124:132]])


def render_ring():
    core = [[0.0] * SIZE for _ in range(SIZE)]
    dist = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            dist[y][x] = sd_rrect(x + 0.5, y + 0.5)
            acc = 0
            for sy in (0.17, 0.5, 0.83):
                for sx in (0.17, 0.5, 0.83):
                    acc += 1 if abs(sd_rrect(x + sx, y + sy)) <= CORE / 2 else 0
            core[y][x] = acc / 9
    out = []
    for y in range(SIZE):
        row = []
        for x in range(SIZE):
            d = dist[y][x]
            glow = GLOW_ALPHA * math.exp(-(max(d - CORE / 2, 0) ** 2) / (2 * SIGMA * SIGMA)) if d > 0 else 0.0
            row.append(max(core[y][x], glow))
        out.append(row)
    return out


def main(path):
    # core line, anti-aliased with 3x3 subsamples
    core = [[0.0] * SIZE for _ in range(SIZE)]
    dist = [[0.0] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            dist[y][x] = sd_rrect(x + 0.5, y + 0.5)
            acc = 0
            for sy in (0.17, 0.5, 0.83):
                for sx in (0.17, 0.5, 0.83):
                    acc += 1 if abs(sd_rrect(x + sx, y + sy)) <= CORE / 2 else 0
            core[y][x] = acc / 9
    rows = []
    for y in range(SIZE):
        row = bytearray([0])
        for x in range(SIZE):
            d = dist[y][x]
            # analytic gaussian falloff outside the outline only (no inner haze)
            glow = GLOW_ALPHA * math.exp(-(max(d - CORE / 2, 0) ** 2) / (2 * SIGMA * SIGMA)) if d > 0 else 0.0
            a = max(core[y][x], glow)
            row += bytes((255, 255, 255, int(round(min(a, 1.0) * 255))))
        rows.append(bytes(row))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, len(png), "bytes", SIZE, "px")


def dot(path):
    """Round glow for small circles (toggle knob, slider thumb): 128x128, circle r=24 at the centre,
    glow wider relative to the radius than the 9-slice ring, so an 8px dot still gets ~2px of glow.
    Drawn in-game with ScaleType Stretch at 128/48 of the host size, centred on it."""
    size, r, sigma = 128, 24, 9.0
    c = size / 2
    rows = []
    for y in range(size):
        row = bytearray([0])
        for x in range(size):
            d = math.hypot(x + 0.5 - c, y + 0.5 - c) - r
            a = 0.0 if d <= 0 else 0.6 * math.exp(-(d * d) / (2 * sigma * sigma))
            row += bytes((255, 255, 255, int(round(a * 255))))
        rows.append(bytes(row))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, len(png), "bytes", size, "px")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "neon.png")
    if len(sys.argv) > 2:
        dot(sys.argv[2])
    if len(sys.argv) > 3:
        pieces(sys.argv[3])
