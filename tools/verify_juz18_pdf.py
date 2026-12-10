#!/usr/bin/env python3
"""Verify the high-res corrected Juz' 18 PDF (v2 — fixed measurements).

Checks:
 1. Layout (pp. 342, 350, 352): verse gaps L/R, header top, legend box
    centred+complete, credit gap, frame band uniformity. Expected = 2x the
    approved 1x values (gaps 80/80, header y=56, credit gap 46, bands 43-45).
    Frame bands measured via the hole edges (white-fraction method), text
    gaps via the black-text mask with the green frame excluded.
 2. Text integrity (ALL 20 pages): ink-mask Dice per strip. Verses/header/
    credit vs the ORIGINAL source render (1:1 strips). Legend vs the
    APPROVED 1x Dart output strip (same 0.84x squeeze in both, so the
    round-trip-to-source comparison is meaningless there). Pass >= 0.97.
 3. Sharpness: mean edge gradient on the same verse-text region, rendered
    from the NEW pdf vs the OLD pdf (same display size, 2330px-wide renders).
"""
import glob
import os
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

SRC = Path('/tmp/hi-res')
NEW = Path('/home/hatch/workspace/mushaf-app/test/testdata/out-hires')
OLD = Path('/home/hatch/workspace/mushaf-app/test/testdata/out')
NEW_PDF = '/tmp/جزء18-new.pdf'
OLD_PDF = '/tmp/جزء18-old.pdf'

HDR = (0.620, 0.084, 0.930, 0.114)
VER = (0.138, 0.114, 0.859, 0.831)
LEG = (0.068, 0.831, 0.926, 0.921)
CRED = (0.138, 0.921, 0.859, 0.948)


def rect_frac(box, W, H):
    x0, y0, x1, y1 = box
    return (int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H))


def ink_mask(arr):
    return arr.max(axis=2) < 128


def dice(a, b):
    a = a.astype(bool)
    b = b.astype(bool)
    inter = np.logical_and(a, b).sum()
    denom = a.sum() + b.sum()
    return 2 * inter / denom if denom else 1.0


def strip_geometry(sW, sH, scale):
    pad_side = int(round(64 * scale))
    pad_top = int(round(48 * scale))
    gap_hv = int(round(12 * scale))
    gap_vl = int(round(26 * scale))
    gap_lc = int(round(24 * scale))
    h = rect_frac(HDR, sW, sH)
    v = rect_frac(VER, sW, sH)
    l = rect_frac(LEG, sW, sH)
    c = rect_frac(CRED, sW, sH)
    hdr_h = h[3] - h[1]
    ver_h = v[3] - v[1]
    leg_h = int(round((l[3] - l[1]) * (v[2] - v[0]) / (l[2] - l[0])))
    cred_h = c[3] - c[1]
    ver_top = pad_top + hdr_h + gap_hv
    leg_top = ver_top + ver_h + gap_vl
    cred_top = leg_top + leg_h + gap_lc
    return dict(pad_side=pad_side, pad_top=pad_top, hdr=h, ver=v, leg=l,
                cred=c, hdr_h=hdr_h, ver_h=ver_h, leg_h=leg_h,
                cred_h=cred_h, ver_top=ver_top, leg_top=leg_top,
                cred_top=cred_top)


def layout_measure(png_path):
    a = np.asarray(Image.open(png_path).convert('RGB')).astype(int)
    H, W = a.shape[:2]
    R, G, B = a[:, :, 0], a[:, :, 1], a[:, :, 2]
    green = (G > 70) & (G > R + 25) & (G > B + 25) & (R < 140)
    dark = (R < 110) & (G < 110) & (B < 110) & (~green)
    white = (R > 240) & (G > 240) & (B > 240)
    out = {}
    # hole edges: first/last row/col where the central 60% is >98% white
    cx0, cx1 = int(W * 0.2), int(W * 0.8)
    cy0, cy1 = int(H * 0.2), int(H * 0.8)
    row_white = white[:, cx0:cx1].mean(axis=1)
    col_white = white[cy0:cy1, :].mean(axis=0)
    hole_top = int(np.where(row_white > 0.98)[0].min())
    hole_bot = int(np.where(row_white > 0.98)[0].max())
    hole_left = int(np.where(col_white > 0.98)[0].min())
    hole_right = int(np.where(col_white > 0.98)[0].max())
    out['frame_bands_TBLR'] = (hole_top, H - 1 - hole_bot, hole_left, W - 1 - hole_right)
    # 1. verse gaps (from image edge, like the previous agent)
    vy0, vy1 = int(0.13 * H), int(0.82 * H)
    sub = dark[vy0:vy1, hole_left:hole_right + 1]
    ys, xs = np.where(sub)
    out['verse_gap_L'] = int(xs.min() + hole_left)
    out['verse_gap_R'] = int(W - 1 - (xs.max() + hole_left))
    # 2. header top: first dark row in the header band, within the hole
    top = dark[:int(0.12 * H), hole_left:hole_right + 1]
    ys2, _ = np.where(top)
    out['header_top'] = int(ys2.min())
    # 3. legend box: grey border pixels in the legend band
    gray = (np.abs(R - G) < 12) & (np.abs(G - B) < 12) & (R > 170) & (R < 215)
    band = gray[int(0.83 * H):int(0.93 * H), :]
    ys3, xs3 = np.where(band)
    if len(xs3):
        out['legend_box_x'] = (int(xs3.min()), int(xs3.max()))
        out['legend_box_centre_off'] = int((xs3.min() + xs3.max()) / 2 - W / 2)
        out['legend_box_rows'] = (int(ys3.min() + 0.83 * H), int(ys3.max() + 0.83 * H))
    # 4. credit gap: last dark row of credit -> top edge of bottom band
    cred = dark[int(0.90 * H):int(0.96 * H), hole_left:hole_right + 1]
    ys4, _ = np.where(cred)
    credit_last = int(ys4.max() + 0.90 * H) if len(ys4) else -1
    out['credit_last_row'] = credit_last
    out['credit_gap'] = int(hole_bot - credit_last)
    return out


def integrity(p):
    src = np.asarray(Image.open(SRC / f'warsh-{p}.png').convert('RGB'))
    new = np.asarray(Image.open(NEW / f'warsh-{p}-enlarged.png').convert('RGB'))
    old = np.asarray(Image.open(OLD / f'warsh-{p}-enlarged.png').convert('RGB'))
    sH, sW = src.shape[:2]
    nH, nW = new.shape[:2]
    scale = nW / 1165.0
    g = strip_geometry(sW, sH, scale)
    res = {}
    x0, y0, x1, y1 = g['ver']
    ns = new[g['ver_top']:g['ver_top'] + g['ver_h'], g['pad_side']:g['pad_side'] + (x1 - x0)]
    ss = src[y0:y1, x0:x1]
    res['verses'] = dice(ink_mask(ns), ink_mask(ss))
    x0, y0, x1, y1 = g['hdr']
    hdr_dst_x = g['pad_side'] + (g['ver'][2] - g['ver'][0]) - (x1 - x0)
    ns = new[g['pad_top']:g['pad_top'] + (y1 - y0), hdr_dst_x:hdr_dst_x + (x1 - x0)]
    ss = src[y0:y1, x0:x1]
    res['header'] = dice(ink_mask(ns), ink_mask(ss))
    x0, y0, x1, y1 = g['cred']
    ns = new[g['cred_top']:g['cred_top'] + (y1 - y0), g['pad_side']:g['pad_side'] + (x1 - x0)]
    ss = src[y0:y1, x0:x1]
    res['credit'] = dice(ink_mask(ns), ink_mask(ss))
    # legend: new strip downscaled 2x vs the APPROVED 1x Dart strip
    # old 1x geometry: pad_side 64, leg_top 1606, leg_h 153, width 1038
    ns = Image.fromarray(new[g['leg_top']:g['leg_top'] + g['leg_h'],
                             g['pad_side']:g['pad_side'] + (g['ver'][2] - g['ver'][0])])
    ns = np.asarray(ns.resize((1038, 153), Image.LANCZOS))
    os_ = old[1606:1606 + 153, 64:64 + 1038]
    res['legend_vs_approved'] = dice(ink_mask(ns), ink_mask(os_))
    return res


def acutance(path, box):
    im = np.asarray(Image.open(path).convert('L'), dtype=np.float32)
    c = im[box[1]:box[3], box[0]:box[2]]
    gy, gx = np.gradient(c)
    g = np.sqrt(gx ** 2 + gy ** 2)
    e = g[g > 10]
    return e.mean()


if __name__ == '__main__':
    print('=== LAYOUT (pp. 342, 350, 352) — expect 2x approved values ===')
    print('approved 1x: gaps 80/80, header y=56, credit gap 46, bands 43-45')
    for p in (342, 350, 352):
        m = layout_measure(NEW / f'warsh-{p}-enlarged.png')
        print(p, m)
    print()
    print('=== TEXT INTEGRITY — ink-mask Dice (pass >= 0.97) ===')
    fails = []
    for p in range(342, 362):
        r = integrity(p)
        ok = min(r.values()) >= 0.97
        if not ok:
            fails.append(p)
        print(f"p{p}: " + ' '.join(f'{k}={v:.4f}' for k, v in r.items()) + ('' if ok else '  <-- FAIL'))
    print('failed pages:', fails if fails else 'none')
    print()
    print('=== SHARPNESS — mean edge gradient, same words, 2330px-wide renders ===')
    box = (1400, 250, 2250, 600)
    os.makedirs('/tmp/verify', exist_ok=True)
    subprocess.run(['pdftoppm', '-png', '-r', '300', '-f', '1', '-l', '1', NEW_PDF, '/tmp/verify/new'], check=True)
    subprocess.run(['pdftoppm', '-png', '-r', '300', '-f', '1', '-l', '1', OLD_PDF, '/tmp/verify/old'], check=True)
    nf = sorted(glob.glob('/tmp/verify/new*.png'))
    of = sorted(glob.glob('/tmp/verify/old*.png'))
    print('rendered:', nf, of)
    print('new PDF :', round(acutance(nf[0], box), 1))
    print('old PDF :', round(acutance(of[0], box), 1))
    print('(original 348dpi source strip, native scale: ~103.0)')
