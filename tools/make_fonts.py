#!/usr/bin/env python3
"""Repack PenStation_100 into two Connect IQ bitmap fonts.

Input : PenStation_100.fnt + PenStation_100_0.png (BMFont, size 80, digits + '.')
Output: PenStation_64.fnt / _0.png   -> 0.8 scale, digits only (SS mode)
        PenStation_50.fnt / _0.png   -> 0.625 scale, digits + ':' (MM:SS mode)

Both cuts get symmetric side bearings. The source font leaves xoffset=-1 on a
55 px glyph inside a 65 px advance, so a lone digit renders 6 px left of where
TEXT_JUSTIFY_CENTER puts the cell. Centring the ink in its own advance fixes
single-digit strings without changing the width of multi-digit ones.

The source font has no colon, so one is synthesised from the '.' wedge:
two copies stacked, the upper one mirrored vertically, which keeps the
hatched engineering-drawing look of the typeface.
"""

import os
import sys
from PIL import Image

SRC_DIR = sys.argv[1] if len(sys.argv) > 1 else "/mnt/user-data/uploads"
OUT_DIR = sys.argv[2] if len(sys.argv) > 2 else "."

SRC_FNT = os.path.join(SRC_DIR, "PenStation_100.fnt")
SRC_PNG = os.path.join(SRC_DIR, "PenStation_100_0.png")

COLON_ADVANCE = 32      # at native size
COLON_YOFFSET = 20      # dots sit symmetric about the digit mid-line
COLON_GAP = 12          # vertical gap between the two dots


def parse_fnt(path):
    common, chars = {}, {}
    for line in open(path, encoding="utf-8"):
        parts = line.replace("\r", "").strip().split()
        if not parts:
            continue
        tag = parts[0]
        kv = {}
        for p in parts[1:]:
            if "=" in p:
                k, v = p.split("=", 1)
                kv[k] = v.strip('"')
        if tag == "common":
            common = {k: int(v) for k, v in kv.items() if v.lstrip("-").isdigit()}
        elif tag == "char":
            cid = int(kv["id"])
            chars[cid] = {k: int(v) for k, v in kv.items()}
    return common, chars


def build_colon(atlas, period):
    """Return a grayscale image of a colon glyph at native size."""
    dot = atlas.crop((period["x"], period["y"],
                      period["x"] + period["width"],
                      period["y"] + period["height"]))
    w, h = dot.size
    img = Image.new("L", (w, h * 2 + COLON_GAP), 0)
    img.paste(dot.transpose(Image.FLIP_TOP_BOTTOM), (0, 0))
    img.paste(dot, (0, h + COLON_GAP))
    return img


def collect(atlas, chars, colon_img):
    """[(codepoint, PIL image, xoffset, yoffset, xadvance)] at native size."""
    out = []
    for cid in range(48, 58):
        c = chars[cid]
        img = atlas.crop((c["x"], c["y"], c["x"] + c["width"], c["y"] + c["height"]))
        out.append((cid, img, c["xoffset"], c["yoffset"], c["xadvance"]))
    out.append((58, colon_img, 0, COLON_YOFFSET, COLON_ADVANCE))
    return out


def scale_glyphs(glyphs, s):
    """Scale, then re-centre each glyph's ink inside its own advance."""
    out = []
    for cid, img, xo, yo, xa in glyphs:
        if s == 1.0:
            img2, nyo, nxa = img.copy(), yo, xa
        else:
            nw = max(1, int(round(img.width * s)))
            nh = max(1, int(round(img.height * s)))
            img2 = img.resize((nw, nh), Image.LANCZOS)
            nyo = int(round(yo * s))
            nxa = int(round(xa * s))
        centred = int(round((nxa - img2.width) / 2.0))
        out.append((cid, img2, centred, nyo, nxa))
    return out


def pack(glyphs, atlas_w=256):
    """Shelf-pack into an atlas; returns (image, {cid: (x, y)})."""
    pad = 1
    x = y = row_h = 0
    pos = {}
    for cid, img, *_ in sorted(glyphs, key=lambda g: -g[1].height):
        if x + img.width > atlas_w:
            x, y, row_h = 0, y + row_h + pad, 0
        pos[cid] = (x, y)
        x += img.width + pad
        row_h = max(row_h, img.height)
    atlas_h = 1
    while atlas_h < y + row_h:
        atlas_h *= 2
    out = Image.new("L", (atlas_w, atlas_h), 0)
    for cid, img, *_ in glyphs:
        out.paste(img, pos[cid])
    return out, pos


def write_font(name, glyphs, line_height, base, out_dir):
    atlas, pos = pack(glyphs)
    png = "%s_0.png" % name
    atlas.save(os.path.join(out_dir, png), optimize=True)
    lines = [
        'info face="Penn Station" size=%d bold=0 italic=0 charset="" unicode=1 '
        'stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1 outline=0' % base,
        'common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 '
        'alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0'
        % (line_height, base, atlas.width, atlas.height),
        'page id=0 file="%s"' % png,
        'chars count=%d' % len(glyphs),
    ]
    for cid, img, xo, yo, xa in sorted(glyphs, key=lambda g: g[0]):
        gx, gy = pos[cid]
        lines.append(
            'char id=%-4d x=%-5d y=%-5d width=%-5d height=%-5d xoffset=%-5d '
            'yoffset=%-5d xadvance=%-5d page=0  chnl=15'
            % (cid, gx, gy, img.width, img.height, xo, yo, xa))
    with open(os.path.join(out_dir, "%s.fnt" % name), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    return atlas.size


def main():
    common, chars = parse_fnt(SRC_FNT)
    atlas = Image.open(SRC_PNG).convert("L")
    base = common["base"]
    glyphs = collect(atlas, chars, build_colon(atlas, chars[46]))

    for label, scale in (("PenStation_64", 0.8), ("PenStation_50", 0.625)):
        g = scale_glyphs(glyphs, scale)
        lh = int(round(common["lineHeight"] * scale))
        size = write_font(label, g, lh, int(round(base * scale)), OUT_DIR)
        adv = {c: xa for c, _, _, _, xa in g}
        mmss = 4 * adv[48] + adv[58]
        bear = {c: xo for c, _, xo, _, _ in g}
        print("%-14s atlas=%dx%d  digit adv=%d  bearing=%d  MM:SS=%dpx  SS=%dpx"
              % (label, size[0], size[1], adv[48], bear[48], mmss, 2 * adv[48]))


if __name__ == "__main__":
    main()
