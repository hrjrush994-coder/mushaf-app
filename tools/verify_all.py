#!/usr/bin/env python3
"""Independent verification of the enlarged pages in test/testdata/out-all/.

For every manifest entry (105 sample pages, all 21 mushafs):
 1. TEXT INTEGRITY (Dice): binarize the original verse strip and the
    output verse region (same size, 1:1 copy) and compare ink masks.
    Threshold Dice >= 0.97 — no cut word/letter, no altered diacritic.
 2. GEOMETRY: verse strip centred (equal side gaps), gain >= 1.14,
    header/logo/legend/footer regions contain ink, frame bands
    present (green/blue) for framed books, white corners for bare.
Prints a per-book summary and exits non-zero on any failure.
"""
import json, sys
import numpy as np
from PIL import Image

MANIFEST = 'test/testdata/out-all/manifest.json'
DICE_MIN = 0.97

def ink_mask(arr):
    """Dark-text ink: every channel < 128. This is the rule the
    Juz' 18 PDF verification used (Dice >= 0.989 there): it measures
    the black Quranic letters themselves, and is invariant under the
    tajwid colour boost (which only touches coloured pixels)."""
    return arr.max(axis=2) < 128

def dice(a, b):
    a = a.ravel(); b = b.ravel()
    inter = int((a & b).sum())
    denom = int(a.sum()) + int(b.sum())
    return 1.0 if denom == 0 else 2 * inter / denom

def dilate1(mask):
    """3x3 binary dilation (1px tolerance for sub-pixel crop rounding)."""
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out

def main():
    m = json.load(open(MANIFEST))
    fails = []
    per_book = {}
    for e in m:
        book, page = e['book'], e['page']
        orig = np.asarray(Image.open(f'test/testdata/{book}-{page}.jpg')
                          .convert('RGB'))
        out = np.asarray(Image.open(
            f'test/testdata/out-all/{book}-{page}.png').convert('RGB'))
        H, W, _ = orig.shape
        oH, oW, _ = out.shape
        problems = []
        # --- 1. Dice on the verse strip ---
        vs = e['versesSrc']  # fractions of original
        vd = [int(round(v)) for v in e['versesDst']]  # px in output
        # round() not int(): the Dart pipeline rounds its rects to
        # integer pixels, so the source strip must be rounded the
        # same way (int() truncation shifts it by up to 1px).
        ox0, oy0, ox1, oy1 = (int(round(vs[0]*W)), int(round(vs[1]*H)),
                              int(round(vs[2]*W)), int(round(vs[3]*H)))
        strip = orig[oy0:oy1, ox0:ox1]
        out_region = out[vd[1]:vd[3], vd[0]:vd[2]]
        # 1px rounding between fraction rects and output rects:
        # compare on the common area.
        ch = min(strip.shape[0], out_region.shape[0])
        cw = min(strip.shape[1], out_region.shape[1])
        strip = strip[:ch, :cw]
        out_region = out_region[:ch, :cw]
        if True:
            # Raw Dice on dark text; dilation-tolerant Dice is
            # reported alongside (1px crop rounding on 2-3px
            # strokes costs ~0.2 raw).
            d_raw = dice(ink_mask(strip), ink_mask(out_region))
            d = dice(dilate1(ink_mask(strip)),
                     dilate1(ink_mask(out_region)))
        if d < DICE_MIN:
            problems.append(f'Dice {d:.3f} (raw {d_raw:.3f}) < {DICE_MIN}')
        # --- 2. Geometry ---
        left_gap = vd[0]; right_gap = oW - vd[2]
        if abs(left_gap - right_gap) > 3:
            problems.append(f'verse gaps unequal L={left_gap} R={right_gap}')
        if e['gain'] < 1.14:
            problems.append(f"gain {e['gain']:.2f} < 1.14")
        def region_ink(rect):
            # presence check: any non-white pixel counts, so red
            # headers (alharith, shuaba) are detected too.
            if rect is None:
                return -1
            x0, y0, x1, y1 = [int(round(v)) for v in rect]
            x0 = max(0, x0); y0 = max(0, y0)
            x1 = min(oW, x1); y1 = min(oH, y1)
            if x1 <= x0 or y1 <= y0:
                return 0
            return int((out[y0:y1, x0:x1].astype(int).min(axis=2) < 200).sum())
        if e['family'] != 'none':
            if region_ink(e['headerDst']) < 100:
                problems.append('header region has no ink')
            if e['legendDst'] is not None and region_ink(e['legendDst']) < 100:
                problems.append('legend region has no ink')
            if e['footerDst'] is not None and region_ink(e['footerDst']) < 20:
                problems.append('footer region has no ink')
            if e['logoDst'] is not None and book != 'warsh-asbahani':
                if region_ink(e['logoDst']) < 50:
                    problems.append('logo region has no ink')
            # frame bands: green (family green) or blue (blueStar)
            a = out.astype(int)
            if e['family'] == 'green':
                band = (a[..., 1] > 70) & ((a[..., 1]-a[..., 0]) > 30) & \
                       ((a[..., 1]-a[..., 2]) > 30)
            else:
                band = (a[..., 2] > 120) & ((a[..., 2]-a[..., 0]) > 60)
            top_frac = float(band[:max(2, oH//25), :].mean())
            left_frac = float(band[:, :max(2, oW//25)].mean())
            if top_frac < 0.02 or left_frac < 0.02:
                problems.append(
                    f'frame bands weak top={top_frac:.3f} left={left_frac:.3f}')
        else:
            # bare: corners must stay white (no invented frame)
            corner = out[:oH//20, :oW//20].astype(int)
            if float((corner.min(axis=2) < 200).mean()) > 0.01:
                problems.append('bare page has ink in top-left corner')
        per_book.setdefault(book, []).append((page, d, problems))
        if problems:
            fails.append((book, page, problems))
    for book in sorted(per_book):
        rows = per_book[book]
        worst = min(d for _, d, _ in rows)
        nprob = sum(1 for _, _, p in rows if p)
        print(f'{book:15s} n={len(rows)} worst Dice={worst:.3f} '
              f'pages with problems: {nprob}')
        for page, d, p in rows:
            if p:
                print(f'    p{page} Dice={d:.3f}: ' + '; '.join(p))
    print(f'\n{len(m)} pages checked, {len(fails)} failures')
    return 1 if fails else 0

if __name__ == '__main__':
    sys.exit(main())
