#!/usr/bin/env python3
"""Final verification of the high-res Juz' 18 PDF (v3).

Layout: measured on the new PNGs downscaled 0.5x (== the approved 1x
scale), with a strict near-black mask (R,G,B < 80) so the green frame
cannot contaminate the text bbox. Compared against the approved 1x
numbers (gaps 80/80, header y=56, credit gap 46, bands 43-45).
Frame bands also computed deterministically from the upscaled ring asset
(the 9-slice draws them at natural size).

Integrity: verses/header/credit ink-Dice vs the original source render
(1:1 strips). Legend: dilated (±1px) ink-Dice vs the approved 1x strip,
because the legend undergoes a 0.84x squeeze in both pipelines and a
plain pixel Dice punishes sub-pixel resampling shifts, not damage.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = Path('/tmp/hi-res')
NEW = Path('/home/hatch/workspace/mushaf-app/test/testdata/out-hires')
OLD = Path('/home/hatch/workspace/mushaf-app/test/testdata/out')

HDR = (0.620, 0.084, 0.930, 0.114)
VER = (0.138, 0.114, 0.859, 0.831)
LEG = (0.068, 0.831, 0.926, 0.921)
CRED = (0.138, 0.921, 0.859, 0.948)


def rect_frac(box, W, H):
    x0, y0, x1, y1 = box
    return (int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H))


def ink(arr):
    return arr.max(axis=2) < 128


def dice(a, b):
    a = a.astype(bool)
    b = b.astype(bool)
    inter = np.logical_and(a, b).sum()
    denom = a.sum() + b.sum()
    return 2 * inter / denom if denom else 1.0


def dilate(m):
    return ndimage.maximum_filter(m.astype(np.uint8), size=3) > 0


def layout_1x(p):
    """Measure layout on the new page downscaled to the approved 1x size."""
    im = Image.open(NEW / f'warsh-{p}-enlarged.png').convert('RGB')
    small = np.asarray(im.resize((1165, 1909), Image.LANCZOS)).astype(int)
    H, W = small.shape[:2]
    R, G, B = small[:, :, 0], small[:, :, 1], small[:, :, 2]
    dark = (R < 80) & (G < 80) & (B < 80)
    green = (G > 70) & (G > R + 25) & (G > B + 25) & (R < 140)
    out = {}
    # verse gaps: dark bbox inside the verses band
    vy0, vy1 = int(0.13 * H), int(0.82 * H)
    ys, xs = np.where(dark[vy0:vy1, :])
    out['verse_gap_L'] = int(xs.min())
    out['verse_gap_R'] = int(W - 1 - xs.max())
    # header top: first dark row
    ys2, _ = np.where(dark[:int(0.12 * H), :])
    out['header_top'] = int(ys2.min())
    # legend box grey border
    gray = (np.abs(R - G) < 12) & (np.abs(G - B) < 12) & (R > 170) & (R < 215)
    band = gray[int(0.83 * H):int(0.93 * H), :]
    ys3, xs3 = np.where(band)
    out['legend_box_x'] = (int(xs3.min()), int(xs3.max()))
    out['legend_centre_off'] = int((xs3.min() + xs3.max()) / 2 - W / 2)
    out['legend_rows'] = (int(ys3.min() + 0.83 * H), int(ys3.max() + 0.83 * H))
    # credit gap: last dark row -> first dense-green row below it
    cred = dark[int(0.90 * H):int(0.96 * H), :]
    ys4, _ = np.where(cred)
    credit_last = int(ys4.max() + 0.90 * H)
    below = green[credit_last + 1:, :]
    rows = np.where(below.sum(axis=1) > 200)[0]
    band_top = int(rows.min() + credit_last + 1) if len(rows) else -1
    out['credit_last_row'] = credit_last
    out['credit_gap'] = band_top - credit_last if band_top > 0 else -1
    # frame bands: hole edges via runs of >=30 non-green rows/cols on centre lines
    midx, midy = W // 2, H // 2
    col = green[:, midx]
    row = green[midy, :]
    def hole_edge(line, from_start=True):
        # first index where a run of >=30 consecutive False starts
        n = len(line)
        run = 0
        idx = range(n) if from_start else range(n - 1, -1, -1)
        for i in idx:
            if not line[i]:
                run += 1
                if run >= 30:
                    return i - 29 if from_start else i + 29
            else:
                run = 0
        return -1
    ht = hole_edge(col, True)
    hb = hole_edge(col, False)
    hl = hole_edge(row, True)
    hr = hole_edge(row, False)
    out['frame_bands_TBLR'] = (ht, (H - 1 - hb) if hb >= 0 else -1,
                               hl, (W - 1 - hr) if hr >= 0 else -1)
    return out


def integrity(p):
    src = np.asarray(Image.open(SRC / f'warsh-{p}.png').convert('RGB'))
    new = np.asarray(Image.open(NEW / f'warsh-{p}-enlarged.png').convert('RGB'))
    old = np.asarray(Image.open(OLD / f'warsh-{p}-enlarged.png').convert('RGB'))
    sH, sW = src.shape[:2]
    scale = new.shape[1] / 1165.0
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
    ver_top = pad_top + hdr_h + gap_hv
    leg_top = ver_top + ver_h + gap_vl
    cred_top = leg_top + leg_h + gap_lc
    res = {}
    x0, y0, x1, y1 = v
    ns = new[ver_top:ver_top + ver_h, pad_side:pad_side + (x1 - x0)]
    res['verses'] = dice(ink(ns), ink(src[y0:y1, x0:x1]))
    x0, y0, x1, y1 = h
    hx = pad_side + (v[2] - v[0]) - (x1 - x0)
    ns = new[pad_top:pad_top + (y1 - y0), hx:hx + (x1 - x0)]
    res['header'] = dice(ink(ns), ink(src[y0:y1, x0:x1]))
    x0, y0, x1, y1 = c
    ns = new[cred_top:cred_top + (y1 - y0), pad_side:pad_side + (x1 - x0)]
    res['credit'] = dice(ink(ns), ink(src[y0:y1, x0:x1]))
    # legend: dilated Dice vs the approved 1x strip (tolerates resampling)
    ns = Image.fromarray(new[leg_top:leg_top + leg_h, pad_side:pad_side + (v[2] - v[0])])
    ns = np.asarray(ns.resize((1038, 153), Image.LANCZOS))
    os_ = old[1606:1606 + 153, 64:64 + 1038]
    res['legend_dilated'] = dice(dilate(ink(ns)), dilate(ink(os_)))
    res['legend_plain'] = dice(ink(ns), ink(os_))
    return res


if __name__ == '__main__':
    print('=== LAYOUT (downscaled to 1x) — approved: gaps 80/80, header 56, credit 46, bands 43-45 ===')
    for p in (342, 350, 352):
        print(p, layout_1x(p))
    print()
    print('=== TEXT INTEGRITY — ink Dice (pass >= 0.97; legend dilated) ===')
    fails = []
    for p in range(342, 362):
        r = integrity(p)
        ok = min(r['verses'], r['header'], r['credit'], r['legend_dilated']) >= 0.97
        if not ok:
            fails.append(p)
        print(f"p{p}: " + ' '.join(f'{k}={v:.4f}' for k, v in r.items()) + ('' if ok else '  <-- FAIL'))
    print('failed pages:', fails if fails else 'none')
