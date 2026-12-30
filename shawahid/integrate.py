#!/usr/bin/env python3
"""Build compact shawahid assets from audited source JSONs.

Source files in shawahid/ carry full bayt text + sharh excerpts for
audit. Copying those into the app would add ~150MB of duplicated
sharh (the same sila/imam dalil repeated thousands of times), and
Yousef already objected to large update downloads. The app already
bundles al-Wafi (assets/sharh/shatibiyyah.json), so compact assets
store only [page, verse, word, color_meaning, [bayt numbers]] and
the app resolves bayt text + full sharh blocks from al-Wafi itself.
Uncertain positions are included with an empty bayt list so the
sheet marks them honestly instead of hiding them.
Regenerates registry in lib/data/shawahid.dart + pubspec assets.
"""
import json, pathlib, re
root = pathlib.Path(__file__).resolve().parent.parent
src = root/'shawahid'; dst = root/'assets/shawahid'; dst.mkdir(parents=True, exist_ok=True)
sources = {}; total = verified = uncertain = 0
for f in sorted(src.glob('juz*-*.json')):
    m = re.match(r'juz(\d+)-(.+)\.json', f.name)
    if not m: continue
    book = m.group(2)
    d = json.load(open(f))
    rows = []
    for e in d.get('entries', []):
        rows.append([e['page'], e.get('verse',''), e['word'],
                     e.get('color_meaning',''),
                     [b['n'] for b in e.get('bayt', [])]])
    unc = d.get('uncertain') or []
    seen = {(r[0], r[2]) for r in rows}
    for e in unc:
        if isinstance(e, dict) and 'page' in e and 'word' in e and (e['page'], e['word']) not in seen:
            rows.append([e['page'], e.get('verse',''), e['word'],
                         e.get('color_meaning',''), []])
    if not rows: continue  # e.g. uncolored Hafs: no button
    rows.sort(key=lambda r: r[0])  # stable: keeps in-page order
    out = {'mushaf': d.get('mushaf'), 'juz': d.get('juz'),
           'pages': d.get('pages'), 'entries': rows}
    (dst/f.name).write_text(json.dumps(out, ensure_ascii=False, separators=(',',':')))
    lo, hi = (int(x) for x in str(d['pages']).split('-'))
    sources.setdefault(book, []).append((f'assets/shawahid/{f.name}', lo, hi))
    total += len(rows); verified += sum(1 for e in d.get('entries', []) if e.get('sharh_verified')); uncertain += len(rows)-sum(1 for e in d.get('entries', []) if e.get('sharh_verified'))
lines = []
for book in sorted(sources):
    items = ', '.join(f"('{a}', {lo}, {hi})" for a, lo, hi in sorted(sources[book], key=lambda x: x[1]))
    lines.append(f"  '{book}': [{items}],")
registry = "const Map<String, List<(String, int, int)>> shawahidSources = {\n" + "\n".join(lines) + "\n};"
p = root/'lib/data/shawahid.dart'; s = p.read_text()
s = re.sub(r'const Map<String, List<\(String, int, int\)>> shawahidSources = \{.*?\};',
           registry, s, flags=re.S)
p.write_text(s)
p = root/'pubspec.yaml'; s = p.read_text()
# drop stale shawahid asset lines, then add current set after sharh line
s = re.sub(r' *\- assets/shawahid/[^\n]*\n', '', s)
assets = ''.join(f'    - {a}\n' for book in sorted(sources) for a,_,_ in sorted(sources[book], key=lambda x:x[1]))
s = s.replace('    - assets/sharh/shatibiyyah.json\n',
              '    - assets/sharh/shatibiyyah.json\n' + assets, 1)
p.write_text(s)
size = sum((dst/pathlib.Path(a).name).stat().st_size for v in sources.values() for a,_,_ in v)
print('books:', {b: len(v) for b, v in sorted(sources.items())})
print(f'entries {total} verified {verified} uncertain {uncertain} compact_bytes {size}')
