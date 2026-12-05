"""Generate the Exora pinwheel mark (white on transparent) for the menu logo.

Geometry traced from the Exora avatar: four 45-degree bars, each with one flat end (cut parallel to
the outer edge of the mark) and one rounded end near the centre, rotated 0/90/180/270 degrees.
Pure stdlib (zlib + struct).

  python -I tools/gen_logo.py assets/exora.png
"""
import math
import struct
import sys
import zlib

SIZE = 256
SS = 4          # supersampling per axis
SCALE = 0.98    # source units (avatar px around the mark centre, ~+-125) -> texture px

# blade 0 (the top one) in avatar pixels relative to the mark centre
U = (math.sqrt(0.5), math.sqrt(0.5))            # bar direction: down-right
FLAT_MID = (-51.0, -115.0)                      # middle of the flat top edge
A = (FLAT_MID[0] - U[0] * 40, FLAT_MID[1] - U[1] * 40)   # start beyond the cut
B = (FLAT_MID[0] + U[0] * 100, FLAT_MID[1] + U[1] * 100)  # rounded inner end
R = 25.5                                        # half bar width
CUT_Y = -115.0                                  # flat edge: y >= CUT_Y


def seg_dist(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy)))
    return math.hypot(px - ax - vx * t, py - ay - vy * t)


def blade0(px, py):
    return max(seg_dist(px, py, *A, *B) - R, CUT_Y - py)


def inside(px, py):
    # rotate the sample point back into blade-0 space for each of the 4 blades (clockwise 90 deg steps)
    x, y = px, py
    for _ in range(4):
        if blade0(x, y) <= 0:
            return True
        x, y = y, -x
    return False


def main(path):
    rows = []
    c = SIZE / 2
    for j in range(SIZE):
        row = bytearray([0])
        for i in range(SIZE):
            hit = 0
            for sy in range(SS):
                for sx in range(SS):
                    px = (i + (sx + 0.5) / SS - c) / SCALE
                    py = (j + (sy + 0.5) / SS - c) / SCALE
                    hit += inside(px, py)
            a = hit / (SS * SS)
            row += bytes((255, 255, 255, int(round(a * 255))))
        rows.append(bytes(row))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)) \
        + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)
    print("wrote", path, len(png), "bytes")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "exora.png")
