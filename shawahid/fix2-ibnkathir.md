# Shawahid Fix2 — Ibn Kathir: al-Buzi (البزي) & Qunbol (قنبل)

Date: 2026-12-31. Applied from `shawahid/audit2-ibnkathir.md` to
`assets/shawahid/juz*-{albuzi,qunbol}.json` only (60 files). Format preserved
(compact JSON, entries `[page, ref, word, label, abyat]`). Every deletion/form
change below was re-checked against al-Wafi sharh (`assets/sharh/shatibiyyah.json`)
before applying; where the audit contradicted the sharh, the sharh governed and
the item is listed under "Audit items NOT applied" — nothing was guessed.
Mim/ha occurrences were NOT bulk-deleted (one-per-page convention undecided).

## Totals

| riwaya | before | deleted | added | after |
|---|---|---|---|---|
| albuzi | 8,546 | 160 | 14 | 8,400 |
| qunbol | 8,574 | 44 | 19 | 8,549 |
| **combined** | **17,120** | **204** | **33** | **16,949** |

## Applied

### Reader-wrong extra abyat removed (entries affected)
- Bayt 112 (Warsh sila before hamza) from mim entries: albuzi 6,137, qunbol 6,280 → `[111]`.
- Bayt 158 (general/agreed ha cases) from ha entries: albuzi 977, qunbol 979 → core 159 remains.
- Bayt 196 (idkhal, not Ibn Kathir): albuzi 61; **qunbol 7 also found and removed**
  (الرعد 5 ×2, الإسراء 49 ×2, 61, 98 ×2 — audit/task named albuzi only, same ruling).
- Bayt 198 (Hisham) albuzi 1, bayt 200 (idkhal) albuzi 1, bayt 1076 (Qunbol-only ibdal) albuzi 2.
- Bayt 207 (Warsh-only) qunbol: 23 removed here + 5 entries reclassified to
  mukhtalifatayn (below) = all 28.
- Bayt 109 (Khalaf/Khallad ishmam) qunbol sirat: 45 removed → `[108]`
  (46th sirat entry already `[108]`).
- Qunbol Hud muttafiqatayn `[202,203,204,206]` ×7 (هود 40/58/66/76/82/94/101):
  202–204 do not govern Qunbol → `[206]`, truncated word completed (جَا أَمْرُنَا etc.).
- فألقه النمل 28 qunbol `[160,161,162,163]` → `[160,161,162]`; تأمروني الزمر 64
  both → `[397]`; أتمدونني النمل 36 albuzi `[937]` → `[421,426]`;
  ينجيكم الأنعام 64 albuzi `[644,645]` → `[645]`; نرتع/بشرى qunbol
  `[773–776]` → `[774,775]`/`[775]`; الذين فصلت 29 qunbol `[485,486,593]` → `[593]`.

### Deletions (204)
- Sakin-mim (no sila for anyone, bayt 113): albuzi 127, qunbol 3.
- Mim+pronoun agreed sila (موه, sharh 111): albuzi 14, qunbol 20.
- Non-mim word labelled sila, albuzi 3: يس 50 يرجعون, يس 53 جميع, القلم 20 ليصرمنها.
- Ha agreed/wrong, 13: albuzi يوسف 50 جاءه, الذاريات 40 وجنوده, النساء 115 نؤتيه
  (wrong word; position agreed, see below), يس 35 عملته (987, ithbat = Hafs),
  الفتح 10 فسنؤتيه ha-twin; qunbol الذاريات 40 وجنوده, النور 15 به, 17 لمثله,
  39 يحسبه ha-twin, الزخرف 54 قومه, الجن 27 خلفه, القيامة 17 قرآنه ha-twin,
  الفتح 10 فسيؤتيه ha-twin. (Albuzi القيامة 17 قرآنه ha entry relabelled to
  farsh naql `[502]` instead of deleted.)
- Duplicates, 10 net: ويتّقه النور 52 harf-twin ×2 riwayat, أرجئه الشعراء 36
  harf-twin ×2, أنسانيه الكهف 63 ha-twin ×2, مريم 3 إذ + مريم 7 إنّا truncated
  albuzi (merged into زكرياء entries), النمل 63 نشرا duplicate albuzi 1.
- Wrong-riwaya/agreed farsh, 14: 782 ييأس qunbol ×5; 686 أن لعنة albuzi;
  الكهف 86 حمئة qunbol; سبأ 16 أكل qunbol; 1025 يصدّون albuzi; 1035 ليوفيهم
  albuzi; 1089 نصفه/ثلثه qunbol ×2; 949 ساحران albuzi + سحران qunbol
  (Ibn Kathir ساحران = Hafs, no entry either riwaya).

### Additions (33, page from same ref in the other riwaya / elsewhere)
- Albuzi 14: الأحزاب 4 اللَّايِ [965,966] p418; يونس 16 لَأَدْرَاكُمُ [744] p210;
  محمد 18 جَاءَ أَشْرَاطُهَا [204] p508; يوسف 12 نَرْتَعِ [774,775] p236;
  يوسف 19 يَا بُشْرَايَ [775] p237; الصافات 126 الله/ربكم/ورب [998,999] p450 ×3;
  الأحقاف 25 مساكنهم [1036] p505; البقرة 133 شهداء إذ, يوسف 100 / الشورى 27 /
  الشورى 51 يشاء إنه (mukhtalifatayn, missing in albuzi); النمل 63 نشرا re-added
  1 (duplicate-removal had taken both copies, restored exactly one).
- Qunbol 19: يونس 16 لَأَدْرَاكُمُو [744]; البقرة 142/213 يشاء إلى;
  الأنعام 64 ينجيكمو [645]; سبأ 9 كسفا [827]; الشعراء 176 + ص 13 ليكة;
  النمل 36 أتمدونني [421,426]; تذكّرون النمل 62/الصافات 155/الجاثية 23;
  سبأ 17 الكفور; الأحزاب 68 كثيرا; المرسلات 33 جمالات; الرحمن 35 شواظ/نحاس;
  فصلت 47 شركائي; الزخرف 51 تحتي; آل عمران 146 قُتِلَ.

### Word-form fixes (~190 entries)
- §B3 one-riwaya-carries-Hafs-form list applied in the sharh-verified direction
  (copying the correct riwaya's written form), incl. 800, 820, 843 (both
  riwayat لِمُهْلَكِهِمْ), 851 ×2, 854 (qunbol مَكَّنَنِي), 863, 878 (qunbol
  تَلَقَّفْ), 881, 895, 901, 915, 932, 943 (+ha twin), 952, 954, 957, 961, 971,
  1004, 1005, 1008 فتحت tashdid both riwayat + تأمروني, 1012, 1015, 1016,
  1021, 1023, 1024, 1028, 1029, 1030 (+ha twin), 1041 فسنؤتيه qunbol,
  1043, 1047 (+mim twin), 1063, 1066, 1083, 1090 both, 1092, 1096,
  1101 تزكّى qunbol, 1102, 1103, 1104, 1106, 1112 فكّ رقبةً/أطعم both,
  1114 موصدة albuzi, 1120 حمالةُ albuzi, 465/967 تظّاهرا qunbol,
  570 كائن forms, 593 الذينّ qunbol, 595 مبينة fath الطلاق both,
  783 يوحى يوسف 109 both, 795 صدّ غافر qunbol, 924 يُضَعَّفْ qunbol [516,517],
  941 بل أدرك albuzi, 953 مودةُ bila tanwin both, 958 عاقبةُ albuzi,
  973 تكونَ qunbol, 979/987 forms, 995 بزينةِ albuzi, 997 ينزفون qunbol.
- Qunbol صراط sad→sin ×11; albuzi اللائي→اللَّايِ ×3; qunbol ـنَهُۥ alif restored
  ×9 (أنجيناه type); albuzi ألقنه→ألقاه; ويتّقه albuzi form → وَيَتَّقِهِۦ.
- Ta'at written tashdid ×6: ولا تّيمموا, ولا تّفرقوا, ولا تّعاونوا,
  الأعراف 117 تّلقّف, عبس تّلّهى, الليل تّلظّى.
- Truncated hamzatayn words completed: qunbol muttafiqatayn ×18 and
  mukhtalifatayn ×25 from albuzi pair; albuzi mukhtalifatayn ×9
  (أولياء إنّا, يشاء إلى ×2, النساء أو, البغضاء إلى ×2, تشاء أنت, السوء إن,
  السماء أو) with qunbol twins where still truncated.
- Misclassified hamzatayn type fixed: الحج 65 السماء أن → muttafiqatayn
  [204]/[206]; هود 71 وراء إسحاق → [204]/[206]; qunbol الفرقان 17 هؤلاء أم,
  الفرقان 40 السوء أفلم, فاطر 28 العلماء إن, الحجرات 9 تفيء إلى,
  فاطر 43 السيئ إلا → mukhtalifatayn/muttafiqatayn word + abyat.

### Abyat/ref fixes (specific)
- يرضه الزمر 7 both → `[164]`; عليه الفتح 10 albuzi → harf `[844]`;
  849/850 split per word both riwayat; أئمة `[199]` → `[183,199]` (albuzi 1,
  qunbol 4 — السجدة 24 qunbol entry absent, see unresolved);
  الأحقاف 20 qunbol أأذهبتم `[183,186]`; آل عمران 73 qunbol `[183,188]`.
- Refs: qunbol الأعراف 56→57 نشرا, الفجر 20→18 تحضّون, النبأ 36→37 ×2,
  الأعراف 33→34 جاء أجلهم, الطلاق 12→11 مبينات, الطلاق 7→8 كائن,
  القيامة 19→20/20→21/36→37; albuzi الحاقة 42→41 يؤمنون, المعارج 15→16 نزاعة.

## Audit items NOT applied (audit contradicted by al-Wafi sharh / data)
- **Missing ha specials نؤته آل عمران 145 ×2 + الشورى 20, يأته طه 75,
  نوله/نصله النساء 115: NOT added.** Sharh 160–163: Hafs is among the
  ishba' readers for يؤدّه/نولّه/نصلّه/نؤتّه/يأته — sila is agreed with Hafs,
  so a "مخالفة لحفص" entry would be wrong. (Albuzi النساء 115 نؤتيه deleted
  as wrong word, not replaced.) تأمنه آل عمران 75 entries kept — valid sila
  position, not a يؤدّه substitute.
- 686 Qunbol أن لعنة: NOT added — sharh: Qunbol and 'Asim/Hafs both
  takhfif+raf', agreed. 992 Qunbol لينذر الأحقاف: NOT added — ya' = Hafs.
  890 ليحصنكم and 1080 يؤمنون/يذكّرون: present in both riwayat already
  (albuzi الحاقة ref fixed 42→41 only).
- 965 اللائي Qunbol: NOT deleted — Qunbol hamz + hadhf ya' differs from
  Hafs hamz+ya' (sharh 965–966); albuzi form fixed + الأحزاب 4 added instead.
- 917 سحاب: no change — qunbol has only ظلمات entry (correct), albuzi
  سحابِ idafa correct; audit's qunbol سحابِ form is not in the data.
- 465/967 تظاهرون البقرة 85: form تَظَّاهَرُونَ is correct for Ibn Kathir
  (sharh 465); only التحريم 4 qunbol fixed. الصافات 47 ينزفون: no entries
  exist in either riwaya. 849 فاتّبع albuzi form is correct as written.
- 878 تلقّف: raf' is Ibn Dhakwan only (sharh 878); Ibn Kathir jazm +
  tashdid qaf — qunbol form fixed, albuzi kept. Similar direction reversals
  in audit vs data/sharh corrected the other way: 854, 1012, 1043, 1112,
  1114, 1120, 1008 (albuzi فتحت also takhfif in data).
- Ta'at khilaf كنتم تمنون / فظلتم تفكهون: NOT added — sharh 535: tashdid
  there is not from tariq al-Hirz/al-Taysir, اقتصار على التخفيف.
- 782/744 خلاف notes: no annotation field/convention in these files
  (0 entries carry خلاف/بخلف in word) — entries kept, khilaf not written in.

## Unresolved (not guessed)
- **§A presentation normalization beyond the task-listed extras**: albuzi
  muttafiqatayn `[202,203,204]`/`[202,204]` (202–203 Abu 'Amr context, core
  204), mukhtalifatayn abyat subsets inconsistent by harakat type, generic
  `[390,391]`/`[413,417]` ya'-idafa context on non-390 positions, zawa'id
  420 definition bayt and `[421,423]` vs `[422,423]`, multi-ruling sets
  attached whole per word (912–914, 973/974, 995/996, 998–1000, 1053–1055,
  1084/1085, 1096/1098, 1108/1109…), هأنتم qunbol set variants, ينزل/زكرياء/
  كائن/يحسبن/عيون-جيوب/تذكّرون set variants (§E). Needs the linked-abyat
  convention decision; core bayt is present in these.
- **Basmala (100–107) and al-Buzi takbir (1121–1133) missing entirely**:
  no page/ref/word/label convention exists in the data to add them safely.
- 1048 المسيطرون albuzi sad (Hafs khilaf sin/sad) and 1115 رأه qunbol qasr
  (sharḥ: both ways sahih maqru' bih) — kept, suspect only.
- السجدة 24 أئمة qunbol entry absent (albuzi present) — page/ref derivable
  (p417) but not in audit's missing list; left for confirmation.
- Unaudited truncated hamzatayn single-word entries remaining: albuzi
  الأعراف 100 أصبناهم; qunbol التوبة 37, النمل 38 أيكم, الأحزاب 55 ×2,
  سبأ 40, الشورى 49 إناثا (+6 more) — outside audit list, not completed.
- Qunbol ayah-number offsets vs albuzi elsewhere (e.g. نوح 5/6, 8/9, 28/30;
  يس 33/34; المجادلة 21/22) — may follow the qunbol mushaf's own counting;
  only audit-named refs were changed. بيتي نوح 28 qunbol iskan vs albuzi fath
  also left.
- قواريرا الإنسان 15 form differs albuzi قَوَارِيرَا / qunbol قَوَارِيرًا
  (waqf khilaf, sharh 1093–1095) — kept as written.
- One-per-page mim/ha convention: untouched, per task.

## Verification
- All 60 files valid JSON, compact format byte-style preserved, page order
  non-decreasing in every file, every entry 5 fields with non-empty abyat.
- Bayts 112/158/196/207/109 now occur 0 times in both riwayat; sakin-mim 0;
  mim+pronoun (موه) 0. Totals above reconcile: 17,120 − 204 + 33 = 16,949.
- No other riwaya files edited by this task (other modified files in the
  tree are parallel work).
