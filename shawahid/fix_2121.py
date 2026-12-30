#!/usr/bin/env python3
"""2.12.1 fixes per Yousef 2026-12-30 06:04 (idempotent-ish, run once)."""
import json, re, pathlib, collections
root = pathlib.Path(__file__).resolve().parent.parent
wafi = json.load(open(root/'assets/sharh/shatibiyyah.json'))
BAYTS = {b['n']: b for b in wafi['bayts']}
BLOCKS = wafi['blocks']
MARKER = re.compile(r'﴿|علامة|رأس الآية|عدد آيات|في رأس السورة|\(عدد|ترقيم|عدّ آي|عنوان السورة')
def is_marker(e):
    return bool(MARKER.search((e.get('word') or '') + ' ' + (e.get('verse') or '')))

def verify(e, bayt_ns, color=None, word=None, verse=None):
    if color: e['color_meaning'] = color
    if word: e['word'] = word
    if verse: e['verse'] = verse
    e['bayt'] = [{'n': n, 'text': BAYTS[n]['t']} for n in bayt_ns]
    e['bab'] = BAYTS[bayt_ns[0]]['c']
    refs = []
    for n in bayt_ns:
        for r in BAYTS[n]['refs']:
            if r not in refs: refs.append(r)
    e['sharh'] = '\n'.join(BLOCKS[r]['text'][:900] for r in refs if r in BLOCKS)
    e['sharh_verified'] = True
    e['sharh_source'] = 'الوافي في شرح الشاطبية — شرح الأبيات ' + '، '.join(map(str, bayt_ns)) + ' (تصحيح 2.12.1)'
    return e

stats = collections.Counter()
# (file, page, verse-substr, word-substr) -> action
def specific(fname, e):
    v, w = e.get('verse',''), e.get('word','')
    if fname=='juz1-khalaf.json' and v=='البقرة 87' and 'وَلَقَدْ' in w:
        verify(e,[227,228],color='السكت'); stats['khalaf-baqara87-sakt']+=1; return e
    if fname=='juz10-khalaf.json' and 'قَوْمٌ' in w and 'التوبة' in v:
        verify(e,[287],color='الإدغام',word='قَوْمٌ يَفْرَقُونَ',verse='التوبة 56'); stats['khalaf-qawm-idgham']+=1; return e
    if fname=='juz1-warsh.json' and v=='البقرة 58' and 'خَطِيئَ' in w:
        verify(e,[171,172],color='مد البدل',word='خَطِيئَاتُكُمْ'); stats['warsh-khatiat-badal']+=1; return e
    if fname=='juz11-warsh.json' and v=='التوبة 106' and 'خَرُونَ' in w:
        verify(e,[171,172],color='مد البدل'); stats['warsh-akhirun-badal']+=1; return e
    if fname=='juz12-warsh.json' and v=='يوسف 30' and 'فَتَاهَا' in w and e.get('color_meaning')=='مد البدل':
        stats['warsh-fataha-badal-removed']+=1; return None
    if fname=='juz16-warsh.json' and v=='مريم 68' and e.get('color_meaning')=='صلة ميم الجمع':
        if 'لَنُحْضِرَنَّهُمْ' in w:
            verify(e,[343],color='الراءات المرققة'); stats['warsh-nuhdir-ra']+=1; return e
        stats['warsh-nahshur-removed']+=1; return None
    if fname=='juz11-qunbol.json' and v=='التوبة 124' and 'هَٰذِهِ' in w:
        verify(e,[158,159],word='زَادَتْهُ'); stats['qunbul-zadathu']+=1; return e
    return e

classified = {}
for x in json.load(open(root/'shawahid/classified-2121.json.txt')):
    classified[(x['file'].split('/')[-1], x['page'], x['verse'], x['word'])] = x

for path in sorted((root/'shawahid').glob('juz*.json')):
    d = json.load(open(path)); out=[]
    for e in d['entries']:
        if is_marker(e) and not e.get('sharh_verified'):
            stats['markers_removed']+=1; continue
        if not e.get('sharh_verified'):
            x = classified.get((path.name, e['page'], e.get('verse'), e.get('word')))
            # specific dispositions override classification
            before = json.dumps(e, ensure_ascii=False)
            e2 = specific(path.name, e)
            if e2 is None:
                continue
            if json.dumps(e2, ensure_ascii=False) != before:
                out.append(e2); continue
            if x is None:
                stats['unclassified_kept']+=1; out.append(e); continue
            if x['cat'] in ('D','F'):
                stats['deleted_'+x['cat']]+=1; continue
            if x['cat']=='P':
                stats['print_conflict_kept']+=1; out.append(e); continue
            if x['cat']=='R':
                color = e.get('color_meaning')
                if x['bayt']==[227,228]: color='السكت'
                elif x['bayt']==[286,287]: color='الإدغام'
                verify(e, x['bayt'], color=color)
                stats['resolved_R']+=1; out.append(e); continue
        out.append(e)
    d['entries']=out
    if d.get('uncertain'):
        d['uncertain']=[e for e in d['uncertain'] if not is_marker(e)]
    d['total_colored']=len(out)
    d['mapped_verified']=sum(1 for e in out if e.get('sharh_verified'))
    d['uncertain_count']=d['total_colored']-d['mapped_verified']
    path.write_text(json.dumps(d,ensure_ascii=False,indent=1))
print(dict(stats))
