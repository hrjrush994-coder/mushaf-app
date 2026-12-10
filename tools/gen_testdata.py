#!/usr/bin/env python3
"""Render sample pages (2, 100, 342, 500, 604) of every mushaf at 150 dpi
into test/testdata/<bookId>-<page>.jpg for the enlarged-pipeline tests.
Also renders one Warsh page at 2480px wide for the sharpness/perf check.
"""
import subprocess, os
BOOKS = [
    ('01', 'qaloon'), ('02', 'warsh'), ('03', 'albuzi'), ('04', 'qunbol'),
    ('05', 'dori-abi-amr'), ('06', 'alsosi'), ('07', 'hesham'),
    ('08', 'thakwaan'), ('09', 'shuaba'), ('10', 'hafs'), ('11', 'khalaf'),
    ('12', 'khallad'), ('13', 'alhareth'), ('14', 'dori-kisai'),
    ('15', 'wardan'), ('16', 'jammaz'), ('17', 'ruwis'), ('18', 'rawh'),
    ('19', 'edris'), ('20', 'eshaq'), ('21', 'warsh-asbahani'),
]
os.makedirs('test/testdata', exist_ok=True)
for num, book in BOOKS:
    for p in (2, 100, 342, 500, 604):
        out = f'test/testdata/{book}-{p}.jpg'
        if os.path.exists(out):
            continue
        subprocess.run(['pdftoppm', '-f', str(p), '-l', str(p), '-r', '150',
                        '-jpeg', '-jpegopt', 'quality=92',
                        f'assets/mushaf-{num}-{book}.pdf', '/tmp/tp'],
                       check=True, capture_output=True)
        import shutil
        src = '/tmp/tp-%03d.jpg' % p
        shutil.move(src, out)
    print(book, 'done')
# one 2480px-wide Warsh page for sharpness/perf benchmark
subprocess.run(['pdftoppm', '-f', '342', '-l', '342', '-r', '300', '-jpeg',
                '-jpegopt', 'quality=95', 'assets/mushaf-02-warsh.pdf',
                '/tmp/w2480'], check=True, capture_output=True)
import shutil; shutil.move('/tmp/w2480-342.jpg', 'test/testdata/warsh-342-2480.jpg')
print('2480 render done')
