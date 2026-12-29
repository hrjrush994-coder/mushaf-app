#!/usr/bin/env python3
"""Mechanical audit: every entry's bayt text must match الوافي matn,
its sharh excerpt must come from that bayt's sharh block, uncertain
entries must claim no bayt. Semantic governing check is manual per
Yousef's rule (sharh must govern the word + linked abyat context)."""
import json, sys, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
sharh = json.load(open(root/'assets/sharh/shatibiyyah.json'))
bayts = {b['n']: b for b in sharh['bayts']}
blocks = sharh['blocks']
def norm(s): return ' '.join(s.split())
bad = []
for path in sorted((root/'shawahid').glob('*.json')):
    d = json.load(open(path)); entries = d.get('entries', [])
    for e in entries:
        if not e.get('sharh_verified'):
            if e.get('bayt'): bad.append((path.name, e['word'], 'uncertain claims bayt'))
            continue
        if not e.get('bayt'): bad.append((path.name, e['word'], 'verified no bayt'))
        for b in e.get('bayt', []):
            ref = bayts.get(b['n'])
            if not ref: bad.append((path.name, e['word'], f"bayt {b['n']} missing")); continue
            if norm(b['text']) != norm(ref['t']):
                bad.append((path.name, e['word'], f"bayt {b['n']} text mismatch"))
        # sharh excerpt must appear in one of its bayts' blocks
        ex = norm(e.get('sharh',''))[:120]
        ok = any(ex[:80] in norm(blocks[r]['text']) for b in e.get('bayt',[])
                 for r in bayts.get(b['n'],{}).get('refs',[]) if r in blocks)
        if e.get('sharh') and not ok:
            bad.append((path.name, e['word'], 'sharh excerpt not in bayt block'))
    print(path.name, len(entries), 'entries,',
          sum(1 for e in entries if e.get('sharh_verified')), 'verified,',
          sum(1 for e in entries if not e.get('sharh_verified')), 'uncertain')
for b in bad[:50]: print('BAD', b)
print('problems:', len(bad)); sys.exit(1 if bad else 0)
