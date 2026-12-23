#!/usr/bin/env python3
"""Draws Starswarm's sprites into games/starswarm/Media (needs Pillow).

White and grey shapes on transparent: Window.lua gives each its colour.
"""

import math
import os

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "games", "starswarm", "Media")
SIZE, OVER = 64, 8
WHITE, SHADE, DARK = (255, 255, 255, 255), (185, 185, 185, 255), (25, 20, 40, 255)


def points(*xy):
    return [(x * OVER, y * OVER) for x, y in xy]


def mirror(*xy):
    """The left half's outline, closed by its mirror image."""
    return points(*xy, *[(SIZE - x, y) for x, y in reversed(xy)])


def dot(d, x, y, r, fill):
    d.ellipse([(x - r) * OVER, (y - r) * OVER, (x + r) * OVER, (y + r) * OVER], fill=fill)


def star(d):
    def outline(outer, inner):
        return points(*[
            (32 + math.sin(i * math.pi / 5) * (inner if i % 2 else outer),
             34 - math.cos(i * math.pi / 5) * (inner if i % 2 else outer))
            for i in range(10)
        ])
    d.polygon(outline(30, 14), fill=SHADE)
    d.polygon(outline(23, 11), fill=WHITE)


def bat(d):
    d.polygon(mirror((32, 26), (26, 16), (24, 26), (14, 16), (2, 20), (6, 36), (14, 33), (20, 42), (26, 38), (32, 50)), fill=SHADE)
    dot(d, 32, 32, 10, WHITE)
    dot(d, 28, 31, 2.5, DARK)
    dot(d, 36, 31, 2.5, DARK)


def ghoul(d):
    dot(d, 32, 28, 22, WHITE)
    d.polygon(points((10, 28), (54, 28), (54, 58), (46, 50), (39, 58), (32, 50), (25, 58), (18, 50), (10, 58)), fill=WHITE)
    dot(d, 24, 27, 5, DARK)
    dot(d, 40, 27, 5, DARK)


def brute(d):
    d.polygon(mirror((22, 14), (8, 2), (12, 24)), fill=SHADE)
    dot(d, 32, 35, 25, SHADE)
    dot(d, 32, 37, 21, WHITE)
    d.polygon(points((17, 26), (29, 33), (19, 37)), fill=DARK)
    d.polygon(points((47, 26), (35, 33), (45, 37)), fill=DARK)
    d.polygon(points((20, 46), (26, 43), (32, 46), (38, 43), (44, 46), (32, 52)), fill=DARK)


def skull(d):
    d.rectangle([20 * OVER, 40 * OVER, 44 * OVER, 58 * OVER], fill=SHADE)
    dot(d, 32, 28, 24, WHITE)
    dot(d, 22, 29, 6.5, DARK)
    dot(d, 42, 29, 6.5, DARK)
    d.polygon(points((32, 36), (36, 44), (28, 44)), fill=DARK)
    for x in (27, 37):
        d.rectangle([(x - 1) * OVER, 50 * OVER, (x + 1) * OVER, 58 * OVER], fill=DARK)


def eye(d):
    d.polygon(mirror((32, 6), (14, 18), (2, 32), (14, 46), (32, 58)), fill=SHADE)
    dot(d, 32, 32, 19, WHITE)
    dot(d, 32, 32, 11, DARK)
    dot(d, 28, 28, 3.5, WHITE)


def totem(d):
    d.polygon(mirror((26, 6), (20, 10), (22, 24), (4, 18), (8, 32), (23, 36), (22, 60)), fill=SHADE)
    d.polygon(mirror((27, 10), (23, 13), (25, 24), (26, 60)), fill=WHITE)
    dot(d, 28.5, 19, 2.5, DARK)
    dot(d, 35.5, 19, 2.5, DARK)
    for y in (28, 40, 50):
        d.rectangle([25 * OVER, y * OVER, 39 * OVER, (y + 3) * OVER], fill=DARK)


def gem(d):
    d.polygon(points((32, 2), (54, 32), (32, 62), (10, 32)), fill=SHADE)
    d.polygon(points((32, 2), (32, 62), (10, 32)), fill=WHITE)


def bolt(d):
    dot(d, 32, 32, 30, (255, 255, 255, 110))
    dot(d, 32, 32, 20, WHITE)


def ring(d):
    dot(d, 128, 128, 127, (255, 255, 255, 40))
    d.ellipse([OVER, OVER, 255 * OVER, 255 * OVER], outline=WHITE, width=6 * OVER)


def giant(paint):
    """A mob drawn on a canvas four times as wide, so a boss is not a blur."""
    def draw(d):
        small = Image.new("RGBA", (SIZE * OVER, SIZE * OVER), (255, 255, 255, 0))
        paint(ImageDraw.Draw(small))
        d._image.paste(small.resize(d._image.size, Image.LANCZOS))
    return draw


def fan(d):
    """A swing to the right, sixty degrees to each side, about the middle."""
    box = [OVER, OVER, 255 * OVER, 255 * OVER]
    d.pieslice(box, -60, 60, fill=(255, 255, 255, 70))
    d.arc(box, -60, 60, fill=WHITE, width=12 * OVER)


def blade(d):
    """Edge outward, to the right."""
    d.polygon(points((24, 4), (48, 18), (54, 32), (48, 46), (24, 60), (36, 32)), fill=SHADE)
    d.polygon(points((34, 11), (48, 18), (54, 32), (48, 46), (34, 53), (44, 32)), fill=WHITE)


def drop(d):
    d.polygon(points((32, 2), (50, 36), (14, 36)), fill=WHITE)
    dot(d, 32, 42, 19, WHITE)


def shard(d):
    d.polygon(points((44, 2), (40, 34), (20, 62), (24, 30)), fill=WHITE)


BIG = {"ring", "fan", "giantbat", "giantskull", "giantbrute"}
SPRITES = {"star": star, "bat": bat, "ghoul": ghoul, "brute": brute, "gem": gem, "dot": bolt, "ring": ring, "fan": fan, "skull": skull, "eye": eye, "totem": totem,
           "giantbat": giant(bat), "giantskull": giant(skull), "giantbrute": giant(brute),
           "blade": blade, "drop": drop, "shard": shard}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, paint in SPRITES.items():
        size = 256 if name in BIG else SIZE
        # Clear white, not clear black: the edges would darken as the picture is scaled down.
        img = Image.new("RGBA", (size * OVER, size * OVER), (255, 255, 255, 0))
        paint(ImageDraw.Draw(img))
        img.resize((size, size), Image.BOX).save(os.path.join(OUT, name + ".tga"), compression="tga_rle")


if __name__ == "__main__":
    main()
