#!/usr/bin/env python3
"""Extract the blue-star frame ring from mushaf 15 (wardan) p100.

Renders the page at 200 dpi, crops the frame outer rect, and makes the
interior (frame hole, inset 2px so no star tip is cut) transparent.
Writes assets/star-frame-ring.png and prints its hole fractions
(measured from the alpha channel) for lib/data/enlarged_page.dart.
"""
import subprocess, sys
from PIL import Image
import numpy as np

SRC = 'assets/mushaf-15-wardan.pdf'
OUT = 'assets/star-frame-ring.png'
# measured on book 15 (tools/measure/15.json), fractions of page
OUTER = (0.0427, 0.0302, 0.9557, 0.9687)
HOLE = (0.0637, 0.0462, 0.9347, 0.9556)

subprocess.run(['pdftoppm', '-f', '100', '-l', '100', '-r', '200', '-png',
                SRC, '/tmp/star-page'], check=True)
im = Image.open('/tmp/star-page-100.png').convert('RGB')
W, H = im.size
print('render', im.size)
x0, y0, x1, y1 = (int(OUTER[0]*W), int(OUTER[1]*H),
                  int(OUTER[2]*W), int(OUTER[3]*H))
ring = im.crop((x0, y0, x1, y1)).convert('RGBA')
rw, rh = ring.size
hx0, hy0, hx1, hy1 = (int((HOLE[0]-OUTER[0])/(OUTER[2]-OUTER[0])*rw),
                      int((HOLE[1]-OUTER[1])/(OUTER[3]-OUTER[1])*rh),
                      int((HOLE[2]-OUTER[0])/(OUTER[2]-OUTER[0])*rw),
                      int((HOLE[3]-OUTER[1])/(OUTER[3]-OUTER[1])*rh))
# inset the transparent hole by 2px so star tips/antialiasing survive
arr = np.array(ring)
arr[hy0+2:hy1-2, hx0+2:hx1-2, 3] = 0
Image.fromarray(arr).save(OUT)
print('ring', ring.size, 'hole px', (hx0+2, hy0+2, hx1-2, hy1-2))
# measure hole fractions from alpha, as the Dart code will use them
al = arr[..., 3]
h, w = al.shape
midy, midx = h//2, w//2
xs = np.where(al[midy] < 10)[0]
ys = np.where(al[:, midx] < 10)[0]
print('hole fractions x0=%.5f y0=%.5f x1=%.5f y1=%.5f' % (
    xs.min()/w, ys.min()/h, xs.max()/w, ys.max()/h))
print('native render width: %.0f' % (rw/(OUTER[2]-OUTER[0])))
