#!/usr/bin/env python3
import json, pathlib, re
root=pathlib.Path(__file__).resolve().parent.parent
wafi=json.load(open(root/'assets/sharh/shatibiyyah.json'))
B={b['n']:b for b in wafi['bayts']}; BL=wafi['blocks']
def entry(page,verse,word,color,ns):
    refs=[]
    for n in ns:
        for r in B[n]['refs']:
            if r not in refs: refs.append(r)
    return {'page':page,'verse':verse,'word':word,'color_meaning':color,
      'bab':B[ns[0]]['c'],'bayt':[{'n':n,'text':B[n]['t']} for n in ns],
      'sharh':'\n'.join(BL[r]['text'][:900] for r in refs if r in BL),
      'sharh_verified':True,'sharh_source':'الوافي — شرح الأبيات '+'، '.join(map(str,ns))+' (تصحيح 2.12.1)'}
def add(fname,e):
    p=root/'shawahid'/fname; d=json.load(open(p))
    if any(x['page']==e['page'] and x['word']==e['word'] for x in d['entries']): return
    d['entries'].append(e); d['entries'].sort(key=lambda x:x['page'])
    d['total_colored']=len(d['entries']); d['mapped_verified']=sum(x.get('sharh_verified',False) for x in d['entries']); d['uncertain_count']=d['total_colored']-d['mapped_verified']
    p.write_text(json.dumps(d,ensure_ascii=False,indent=1)); print('added',fname,e['word'])
add('juz16-warsh.json',entry(310,'مريم 68','لَنُحْضِرَنَّهُمْ','الراءات المرققة',[343]))
add('juz10-khalaf.json',entry(196,'التوبة 57','مَلْجَأً','السكت',[227,228]))
# Alsosi: taqlil words mislabeled imala (hollow red), per legend audit
TAQLIL=re.compile(r'مُوسَىٰ|عِيسَىٰ|الدُّنْيَا|السَّلْوَىٰ|الْمَوْتَىٰ|الْقُرْبَىٰ|يَحْيَىٰ|هُدَىٰ|الْهُدَىٰ')
n=0
for p in sorted((root/'shawahid').glob('juz*-alsosi.json')):
    d=json.load(open(p)); changed=False
    for e in d['entries']:
        if e.get('color_meaning')=='الإمالة' and TAQLIL.search(e.get('word','')):
            e['color_meaning']='التقليل'; n+=1; changed=True
    if changed: p.write_text(json.dumps(d,ensure_ascii=False,indent=1))
print('alsosi taqlil relabeled',n)
