#!/usr/bin/env python3
"""Prototype of the FIXED enlarged Warsh pipeline (v2).

Fixes vs the trial (v2.5.0):
 1. Verses strip cropped to the verse text (x 0.138-0.859) and the header
    split into its own strip, right-aligned to the verses strip -> the
    verse text is centred with EQUAL small gaps left/right.
 2. Frame drawn 9-slice from the ring (corners natural, edges stretched
    along their own axis only) -> uniform band thickness, undistorted
    zigzag diamonds.
 3. Credit sits close above the frame's bottom band (padBottom ~70) so
    the band's top rule no longer floats alone as a stray line.
 4. Legend strip widened to the full box; the box outline is redrawn
    explicitly (its left border is cut off by any rectangular crop
    because it overlaps the frame) -> complete, centred box.
 5. Header strip starts just above the header text with a small padTop
    -> header sits stuck to the top, right under the green line.
 6. Tajwid colour boost: coloured pixels in the verses + legend strips
    get a saturation boost and a slight darkening (black/white/grey and
    the green frame are untouched).
The page stays tall: the 1:1 verses copy plus the stacked gaps keep it
~16% taller than the original at the same width.
"""
import sys
import numpy as np
from PIL import Image

# ---------------- fixed geometry (fractions of page W/H) ----------------
HDR_X0, HDR_X1 = 0.620, 0.930   # header strip (text 0.632-0.919)
HDR_Y0, HDR_Y1 = 0.084, 0.114   # header strip (text 0.088-0.111)
VER_X0, VER_X1 = 0.138, 0.859   # verses strip (text 0.149-0.849)
VER_Y0 = 0.114                  # verses strip top (below header)
LEG_X0, LEG_X1 = 0.068, 0.926   # legend strip (box 0.064-0.923)
LEG_TOP, LEG_BOT = 0.833, 0.919  # legend box top/bottom (fixed all pages)
CRED_BOT = 0.949                # credit text bottom (fixed all pages)
BOX_X0, BOX_X1 = 0.064, 0.923   # legend box left/right borders (source)
BOX_Y0, BOX_Y1 = 0.833, 0.919   # legend box top/bottom borders (source)

PAD_SIDE = 64
PAD_TOP = 48
PAD_BOTTOM = 70
GAP_HDR_VER = 12
GAP_VER_LEG = 26
GAP_LEG_CRED = 24

# colour boost: saturation factor and darken factor for coloured pixels
BOOST_SAT = 1.45
BOOST_DARK = 0.93
BOOST_MIN_CHROMA = 36


def boost_colors(arr):
    """Boost saturation + slightly darken coloured pixels only.
    arr: uint8 RGB array. Black/white/grey (low chroma) untouched."""
    a = arr.astype(np.float32)
    mx = a.max(axis=2, keepdims=True)
    mn = a.min(axis=2, keepdims=True)
    chroma = mx - mn
    mask = chroma[..., 0] > BOOST_MIN_CHROMA
    if not mask.any():
        return arr
    mean = a.mean(axis=2, keepdims=True)
    boosted = mean + (a - mean) * BOOST_SAT
    boosted = boosted * BOOST_DARK
    out = np.where(mask[..., None], np.clip(boosted, 0, 255), a)
    return out.astype(np.uint8)


def ring_hole(ring):
    """Transparent interior bbox of the ring (alpha channel)."""
    al = np.asarray(ring)[..., 3]
    h, w = al.shape
    midy, midx = h // 2, w // 2
    row = al[midy]
    xs = np.where(row < 10)[0]
    x0, x1 = xs.min(), xs.max()
    col = al[:, midx]
    ys = np.where(col < 10)[0]
    y0, y1 = ys.min(), ys.max()
    return x0, y0, x1, y1


def draw_frame_9slice(canvas, ring, cw, ch):
    """Draw the ring as a 9-slice: corners natural size, edges stretched
    along their own axis only, centre skipped (transparent)."""
    rw, rh = ring.size
    hx0, hy0, hx1, hy1 = ring_hole(ring)
    # band thicknesses (natural size)
    left_w, right_w = hx0, rw - 1 - hx1
    top_h, bot_h = hy0, rh - 1 - hy1
    # source 9 regions
    # corners
    tl = ring.crop((0, 0, left_w, top_h))
    tr = ring.crop((hx1 + 1, 0, rw, top_h))
    bl = ring.crop((0, hy1 + 1, left_w, rh))
    br = ring.crop((hx1 + 1, hy1 + 1, rw, rh))
    # edges
    top = ring.crop((left_w, 0, hx1 + 1, top_h))
    bot = ring.crop((left_w, hy1 + 1, hx1 + 1, rh))
    left = ring.crop((0, top_h, left_w, hy1 + 1))
    right = ring.crop((hx1 + 1, top_h, rw, hy1 + 1))
    # draw
    canvas.paste(tl, (0, 0), tl)
    canvas.paste(tr, (cw - right_w, 0), tr)
    canvas.paste(bl, (0, ch - bot_h), bl)
    canvas.paste(br, (cw - right_w, ch - bot_h), br)
    canvas.paste(top.resize((cw - left_w - right_w, top_h)),
                 (left_w, 0), top.resize((cw - left_w - right_w, top_h)))
    canvas.paste(bot.resize((cw - left_w - right_w, bot_h)),
                 (left_w, ch - bot_h),
                 bot.resize((cw - left_w - right_w, bot_h)))
    canvas.paste(left.resize((left_w, ch - top_h - bot_h)),
                 (0, top_h), left.resize((left_w, ch - top_h - bot_h)))
    canvas.paste(right.resize((right_w, ch - top_h - bot_h)),
                 (cw - right_w, top_h),
                 right.resize((right_w, ch - top_h - bot_h)))
    return left_w, top_h, right_w, bot_h


def enlarge_fixed(page_path, ring, out_path):
    src = Image.open(page_path).convert('RGB')
    W, H = src.size
    leg_top = LEG_TOP
    leg_bot = LEG_BOT
    cred_bot = CRED_BOT

    # source rects (pixels)
    hdr_src = (int(HDR_X0 * W), int(HDR_Y0 * H),
               int(HDR_X1 * W), int(HDR_Y1 * H))
    ver_src = (int(VER_X0 * W), int(VER_Y0 * H),
               int(VER_X1 * W), int((leg_top - 0.002) * H))
    leg_src = (int(LEG_X0 * W), int((leg_top - 0.002) * H),
               int(LEG_X1 * W), int((leg_bot + 0.002) * H))
    cred_src = (int(VER_X0 * W), int((leg_bot + 0.002) * H),
                int(VER_X1 * W), int((cred_bot + 0.004) * H))

    ver_w = ver_src[2] - ver_src[0]
    ver_h = ver_src[3] - ver_src[1]
    hdr_w = hdr_src[2] - hdr_src[0]
    hdr_h = hdr_src[3] - hdr_src[1]
    leg_src_w = leg_src[2] - leg_src[0]
    leg_src_h = leg_src[3] - leg_src[1]
    leg_scale = ver_w / leg_src_w
    leg_h = int(round(leg_src_h * leg_scale))
    cred_h = cred_src[3] - cred_src[1]

    cw = ver_w + 2 * PAD_SIDE
    ch = (PAD_TOP + hdr_h + GAP_HDR_VER + ver_h + GAP_VER_LEG + leg_h
          + GAP_LEG_CRED + cred_h + PAD_BOTTOM)

    # destination rects
    hdr_dst = (PAD_SIDE + ver_w - hdr_w, PAD_TOP)
    ver_dst = (PAD_SIDE, PAD_TOP + hdr_h + GAP_HDR_VER)
    leg_dst = (PAD_SIDE, ver_dst[1] + ver_h + GAP_VER_LEG)
    cred_dst = (PAD_SIDE, leg_dst[1] + leg_h + GAP_LEG_CRED)

    # strips
    hdr_im = src.crop(hdr_src)
    ver_im = src.crop(ver_src)
    leg_im = src.crop(leg_src).resize((ver_w, leg_h), Image.LANCZOS)
    cred_im = src.crop(cred_src)

    # colour boost on verses + legend (tajwid colours only)
    ver_im = Image.fromarray(boost_colors(np.asarray(ver_im)))
    leg_im = Image.fromarray(boost_colors(np.asarray(leg_im)))

    canvas = Image.new('RGB', (cw, ch), 'white')
    canvas.paste(hdr_im, hdr_dst)
    canvas.paste(ver_im, ver_dst)
    canvas.paste(leg_im, leg_dst)
    canvas.paste(cred_im, cred_dst)

    # redraw the legend box outline explicitly (its left border is cut
    # off by any rectangular crop: it overlaps the frame). The box is
    # centred on the legend strip (the source box itself sits ~8px left
    # of centre in the PDF; Yousef wants it centred, not shifted left).
    bx0 = leg_dst[0]
    bx1 = leg_dst[0] + ver_w
    by0 = leg_dst[1] + int(round((BOX_Y0 - (leg_top - 0.002))
                                 / (leg_bot + 0.002 - (leg_top - 0.002)) * leg_h))
    by1 = leg_dst[1] + int(round((BOX_Y1 - (leg_top - 0.002))
                                 / (leg_bot + 0.002 - (leg_top - 0.002)) * leg_h))
    from PIL import ImageDraw
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=10,
                        outline=(192, 192, 192), width=2)

    # frame 9-slice on top
    bands = draw_frame_9slice(canvas, ring, cw, ch)

    canvas.save(out_path)
    return dict(cw=cw, ch=ch, hdr_dst=hdr_dst, ver_dst=ver_dst,
                leg_dst=leg_dst, cred_dst=cred_dst, bands=bands,
                box=(bx0, by0, bx1, by1), leg_scale=round(leg_scale, 3),
                gain=round(W / cw, 3))


if __name__ == '__main__':
    ring = Image.open('/home/hatch/workspace/mushaf-app/assets/warsh-frame-ring.png')
    for p in [int(x) for x in sys.argv[1:]]:
        info = enlarge_fixed(
            f'/home/hatch/workspace/mushaf-app/test/testdata/warsh-{p}.jpg',
            ring,
            f'/tmp/fixed-{p}.png')
        print(p, info)
