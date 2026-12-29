#!/usr/bin/env python3
"""Copy audited shawahid JSONs into assets and regenerate the
registry in lib/data/shawahid.dart + pubspec asset list.
Run on the full-app branch (based on main) before building."""
import json, pathlib, re, shutil
root = pathlib.Path(__file__).resolve().parent.parent
src = root/'shawahid'; dst = root/'assets/shawahid'; dst.mkdir(parents=True, exist_ok=True)
sources = {}
for f in sorted(src.glob('juz*-*.json')):
    m = re.match(r'juz(\d+)-(.+)\.json', f.name)
    if not m: continue
    juz, book = int(m.group(1)), m.group(2)
    d = json.load(open(f))
    if not d.get('entries'): continue  # e.g. uncolored Hafs: no button
    shutil.copy(f, dst/f.name)
    pages = [e['page'] for e in d['entries']]
    sources.setdefault(book, []).append((f'assets/shawahid/{f.name}', min(pages), max(pages)))
lines = []
for book in sorted(sources):
    items = ', '.join(f"('{a}', {lo}, {hi})" for a, lo, hi in sorted(sources[book]))
    lines.append(f"  '{book}': [{items}],")
registry = "const Map<String, List<(String, int, int)>> shawahidSources = {\n" + "\n".join(lines) + "\n};"
p = root/'lib/data/shawahid.dart'; s = p.read_text()
s = re.sub(r'const Map<String, List<\(String, int, int\)>> shawahidSources = \{.*?\};',
           registry, s, flags=re.S)
p.write_text(s)
# pubspec: ensure each asset listed once
p = root/'pubspec.yaml'; s = p.read_text()
for book in sources:
    for a, _, _ in sources[book]:
        if a not in s:
            s = s.replace('    - assets/sharh/shatibiyyah.json\n',
                          f'    - assets/sharh/shatibiyyah.json\n    - {a}\n', 1) \
                if 'assets/sharh/shatibiyyah.json' in s else s + f'    - {a}\n'
p.write_text(s)
total = sum(len(json.load(open(src/f'juz{j}-{b}.json'))['entries'])
            for b, v in sources.items() for _, lo, hi in v
            for j in [int(re.search(r'juz(\d+)', v[0][0]).group(1))] ) if False else None
print('books:', {b: len(v) for b, v in sorted(sources.items())})
