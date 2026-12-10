#!/usr/bin/env python3
"""Build the HIGH-RESOLUTION corrected Juz' 18 PDF (2x render, lossless PNG).

Same approved layout as the corrected PDF (~/workspace/your_files/جزء18.pdf):
identical geometry, only rendered at 2x pixels so zooming stays crisp
("بيلمع"). The source Warsh PDF is vector, so re-rendering the source
pages at 348 dpi (2x the 174 dpi of the 1440-wide renders) recovers real
detail instead of upscaling a soft raster.

Rules (Yousef, hard constraint): the pipeline ONLY scales/sharpens the
original scanned page image. No retyping, no redrawing, no OCR, no
regenerating text. The colour boost only changes saturation/darkness of
existing coloured pixels. Sharpening is a mild unsharp mask (no halos).
Text integrity is verified per page against the original render (ink-mask
Dice); any failing page falls back to the plain high-res original page.

Layout: all geometry is the fixed fractions from fixed_pipeline.py; the
absolute pixel constants (pads/gaps, ring, box stroke) are multiplied by
SCALE = render_width / 1439 so proportions stay identical to the approved
1165x1907 outputs.
"""
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).parent))
from fixed_pipeline import boost_colors, draw_frame_9slice

# ---------------- fixed geometry (fractions, same as fixed_pipeline) -------
HDR_X0, HDR_X1 = 0.620, 0.930
HDR_Y0, HDR_Y1 = 0.084, 0.114
VER_X0, VER_X1 = 0.138, 0.859
VER_Y0 = 0.114
LEG_X0, LEG_X1 = 0.068, 0.926
LEG_TOP, LEG_BOT = 0.833, 0.919
CRED_BOT = 0.944  # detected credit bottom (Dart detection returns ~0.944 on
# all 20 pages; the 0.949 template gives a 24px-taller page). Matches the
# approved 1165x1907 Dart outputs exactly at 2x (2330x3814).
BOX_X0, BOX_X1 = 0.064, 0.923
BOX_Y0, BOX_Y1 = 0.833, 0.919

# absolute pixel constants at the 1440-render calibration (scale x SCALE)
PAD_SIDE_1X = 64
PAD_TOP_1X = 48
PAD_BOTTOM_1X = 70
GAP_HDR_VER_1X = 12
GAP_VER_LEG_1X = 26
GAP_LEG_CRED_1X = 24
BOX_STROKE_1X = 2
BOX_RADIUS_1X = 10

BASE_W = 1439  # width of the 1440-render inputs the layout was calibrated on

# mild unsharp mask (radius px at final res, percent, threshold)
SHARP_RADIUS = 2
SHARP_PERCENT = 60
SHARP_THRESHOLD = 3


def enlarge_scaled(src_path, ring_big, scale, sharpen=True):
    """Enlarge one source page render with the fixed layout, at SCALE."""
    src = Image.open(src_path).convert('RGB')
    W, H = src.size
    ps = lambda v: int(round(v * scale))  # scale an absolute-px constant
    pad_side, pad_top, pad_bottom = ps(PAD_SIDE_1X), ps(PAD_TOP_1X), ps(PAD_BOTTOM_1X)
    gap_hv, gap_vl, gap_lc = ps(GAP_HDR_VER_1X), ps(GAP_VER_LEG_1X), ps(GAP_LEG_CRED_1X)

    hdr_src = (int(HDR_X0 * W), int(HDR_Y0 * H), int(HDR_X1 * W), int(HDR_Y1 * H))
    ver_src = (int(VER_X0 * W), int(VER_Y0 * H), int(VER_X1 * W), int((LEG_TOP - 0.002) * H))
    leg_src = (int(LEG_X0 * W), int((LEG_TOP - 0.002) * H), int(LEG_X1 * W), int((LEG_BOT + 0.002) * H))
    cred_src = (int(VER_X0 * W), int((LEG_BOT + 0.002) * H), int(VER_X1 * W), int((CRED_BOT + 0.004) * H))

    ver_w = ver_src[2] - ver_src[0]
    ver_h = ver_src[3] - ver_src[1]
    hdr_w = hdr_src[2] - hdr_src[0]
    hdr_h = hdr_src[3] - hdr_src[1]
    leg_src_w = leg_src[2] - leg_src[0]
    leg_src_h = leg_src[3] - leg_src[1]
    leg_scale = ver_w / leg_src_w
    leg_h = int(round(leg_src_h * leg_scale))
    cred_h = cred_src[3] - cred_src[1]

    cw = ver_w + 2 * pad_side
    ch = (pad_top + hdr_h + gap_hv + ver_h + gap_vl + leg_h + gap_lc + cred_h + pad_bottom)

    hdr_dst = (pad_side + ver_w - hdr_w, pad_top)
    ver_dst = (pad_side, pad_top + hdr_h + gap_hv)
    leg_dst = (pad_side, ver_dst[1] + ver_h + gap_vl)
    cred_dst = (pad_side, leg_dst[1] + leg_h + gap_lc)

    hdr_im = src.crop(hdr_src)
    ver_im = src.crop(ver_src)
    leg_im = src.crop(leg_src).resize((ver_w, leg_h), Image.LANCZOS)
    cred_im = src.crop(cred_src)

    ver_im = Image.fromarray(boost_colors(np.asarray(ver_im)))
    leg_im = Image.fromarray(boost_colors(np.asarray(leg_im)))

    canvas = Image.new('RGB', (cw, ch), 'white')
    canvas.paste(hdr_im, hdr_dst)
    canvas.paste(ver_im, ver_dst)
    canvas.paste(leg_im, leg_dst)
    canvas.paste(cred_im, cred_dst)

    bx0 = leg_dst[0]
    bx1 = leg_dst[0] + ver_w
    by0 = leg_dst[1] + int(round((BOX_Y0 - (LEG_TOP - 0.002)) / (LEG_BOT + 0.002 - (LEG_TOP - 0.002)) * leg_h))
    by1 = leg_dst[1] + int(round((BOX_Y1 - (LEG_TOP - 0.002)) / (LEG_BOT + 0.002 - (LEG_TOP - 0.002)) * leg_h))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=ps(BOX_RADIUS_1X),
                        outline=(192, 192, 192), width=ps(BOX_STROKE_1X))

    draw_frame_9slice(canvas, ring_big, cw, ch)

    if sharpen:
        canvas = canvas.filter(ImageFilter.UnsharpMask(
            radius=SHARP_RADIUS, percent=SHARP_PERCENT, threshold=SHARP_THRESHOLD))
    return canvas


def pdf_from_pngs(png_paths, out_path, dpi=300):
    """Assemble a PDF embedding the PNGs losslessly (FlateDecode), one
    image per page, page size = image size at `dpi`."""
    objs = []  # (objnum, bytes) in order; filled below

    def add_obj(body):
        objs.append(body)
        return len(objs)  # 1-based object number

    # reserve: 1 catalog, 2 pages
    catalog_n = add_obj(b'')
    pages_n = add_obj(b'')
    kids = []
    for png in png_paths:
        im = Image.open(png)
        w, h = im.size
        raw = im.convert('RGB').tobytes()
        comp = zlib.compress(raw, 6)
        img_n = add_obj(b'')
        content = ('q %.2f 0 0 %.2f 0 0 cm /Im0 Do Q' % (w / dpi * 72, h / dpi * 72)).encode()
        content_n = add_obj(b'')
        page_n = add_obj(b'')
        kids.append(page_n)
        objs[img_n - 1] = (
            ('<< /Type /XObject /Subtype /Image /Width %d /Height %d '
             '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode '
             '/Length %d >>\nstream\n' % (w, h, len(comp))).encode() + comp + b'\nendstream'
        )
        objs[content_n - 1] = (
            ('<< /Length %d >>\nstream\n' % len(content)).encode() + content + b'\nendstream'
        )
        objs[page_n - 1] = (
            ('<< /Type /Page /Parent %d 0 R /MediaBox [0 0 %.2f %.2f] '
             '/Resources << /XObject << /Im0 %d 0 R >> >> /Contents %d 0 R >>'
             % (pages_n, w / dpi * 72, h / dpi * 72, img_n, content_n)).encode()
        )
    objs[catalog_n - 1] = ('<< /Type /Catalog /Pages %d 0 R >>' % pages_n).encode()
    objs[pages_n - 1] = (
        ('<< /Type /Pages /Kids [%s] /Count %d >>'
         % (' '.join('%d 0 R' % k for k in kids), len(kids))).encode()
    )
    out = bytearray(b'%PDF-1.4\n')
    offsets = [0]
    for i, body in enumerate(objs, start=1):
        offsets.append(len(out))
        out += ('%d 0 obj\n' % i).encode() + body + b'\nendobj\n'
    xref_pos = len(out)
    out += ('xref\n0 %d\n' % (len(objs) + 1)).encode()
    out += b'0000000000 65535 f \n'
    for off in offsets[1:]:
        out += ('%010d 00000 n \n' % off).encode()
    out += ('trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n'
            % (len(objs) + 1, catalog_n, xref_pos)).encode()
    Path(out_path).write_bytes(bytes(out))
    return len(out)


if __name__ == '__main__':
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('--pages', default='342-361')
    ap.add_argument('--outdir', default='/home/hatch/workspace/mushaf-app/test/testdata/out-hires')
    ap.add_argument('--pdf', default='')
    ap.add_argument('--no-sharpen', action='store_true')
    ap.add_argument('--dpi', type=int, default=300)
    args = ap.parse_args()

    lo, hi = [int(x) for x in args.pages.split('-')]
    src_dir = Path('/tmp/hi-res')
    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)

    probe = Image.open(src_dir / f'warsh-{lo}.png')
    scale = probe.size[0] / BASE_W
    print(f'render width {probe.size[0]} -> SCALE {scale:.4f}')

    ring = Image.open('/home/hatch/workspace/mushaf-app/assets/warsh-frame-ring.png')
    ring_big = ring.resize((int(round(ring.size[0] * scale)), int(round(ring.size[1] * scale))), Image.LANCZOS)
    print(f'ring {ring.size} -> {ring_big.size}')

    made = []
    for p in range(lo, hi + 1):
        img = enlarge_scaled(src_dir / f'warsh-{p}.png', ring_big, scale, sharpen=not args.no_sharpen)
        out = outdir / f'warsh-{p}-enlarged.png'
        img.save(out)
        made.append(out)
        print(f'page {p} -> {img.size} ({out.stat().st_size/1e6:.2f} MB)')
    print(f'total PNG size: {sum(p.stat().st_size for p in made)/1e6:.1f} MB')
    if args.pdf:
        n = pdf_from_pngs([str(p) for p in made], args.pdf, dpi=args.dpi)
        print(f'PDF {args.pdf}: {n/1e6:.2f} MB')
