# Shawahid Audit — Ibn Kathir: al-Buzi (البزي) & Qunbol (قنبل)

Date: 2026-12-31. Data audited only; **no data files edited**.
Sources: `assets/shawahid/juz*-{albuzi,qunbol}.json`, sharh `assets/sharh/shatibiyyah.json`
(الوافي في شرح الشاطبية، عبد الفتاح القاضي). Ramz letters decoded independently;
where sharh omits a reader the ramz includes, the ramz governs (e.g. bayt 900 يعدّون،
دخللا — dal = Ibn Kathir though sharh summary drops him).

## Totals checked

| riwaya | total | صلة ميم الجمع | هاء الضمير | الحرف المخالف | تشديد التاءات |
|---|---|---|---|---|---|
| albuzi | 8,546 | 6,281 | 989 | 1,245 | 31 |
| qunbol | 8,574 | 6,303 | 992 | 1,279 | 0 |
| **combined** | **17,120** | 12,584 | 1,981 | 2,524 | 31 |

Distinct abyat-sets: albuzi 481, qunbol 430; farsh-label sets combined 538 / 2,524 entries.

**Confirmed (core bayt governs the word/rule for that riwaya and the word-form fits):**
the overwhelming majority — all usul patterns below and the farsh sets not listed in
§Wrong/Suspect. Entries carrying extra non-governing abyat (§A) are counted
core-confirmed but presentation-suspect; they are **not** clean. Enumerated
wrong entries (wrong riwaya / agreed-with-Hafs / wrong word-form / missing core)
are listed individually or by exact count below; systematic extra-abyat classes
affect ~13,700 entries in presentation only. A single exact "confirmed" integer
would be false precision until the §A presentation rule (one position per page for
a general ruling; core bayt only) is applied — by Yousef's rule the mim/ha entries
at every occurrence are themselves non-conforming in form.

Method/limitation: every entry grouped by abyat-set + label; each set's sharh block
read and ramz decoded; each word checked against the ruling and against Hafs
(agreed = should not exist). Word-forms checked as written in the data, **not**
against mushaf page images (no zoom verification in this audit) — form errors
below are therefore data-form errors; page colouring still needs image audit.
Sharh JSON has `[تصوير]` gaps (e.g. bayt 885 يأتهم block) — noted where relevant.

## Verified patterns (core dalil correct)

1. **Silat mim al-jam' — bayt 111** «وصل ضمّ ميم الجمع قبل محرّك… دراكا» (dal = Ibn Kathir).
   Sharh: damm + sila bi-waw before mutaharrik in all Quran; before sakin no sila for
   anyone (113); mim + pronoun (أنلزمكموها type) sila for ALL readers.
2. **Ha' al-kinaya — bayt 159** «وما قبله التّسكين لابن كثيرهم… وفيه مهانا معه حفص أخو ولا».
   Ha after sakin + before mutaharrik: Ibn Kathir sila (waw/ya' by haraka); Hafs joins
   only فِيهِ مُهَانًا الفرقان 69 — correctly absent (agreed with Hafs).
   Specials correct in core: ويتّقه النور 52 [160–162], أرجئه الأعراف 111/الشعراء 36
   [166,167], أنسانيه الكهف 63 core 844, لدنه الكهف 2 core 832–833, عليه الفتح 10 core 844.
3. **Hamzatayn fi kalima — bayt 183** «وتسهيل أخرى همزتين بكلمة… سما»
   (sama = Nafi', Ibn Kathir, Abu 'Amr), tashil of 2nd hamza, all harakat types;
   195 = the three types; 199 = أئمة.
4. **Muttafiqatayn:** al-Buzi core **204** «وقالون والبزّيّ في الفتح وافقا… وفي غيره
   كاليا وكالواو سهّلا» (isqat in fath, tashil otherwise); Qunbol core **206**
   «والاخرى كمدّ عند ورش وقنبل… وقد قيل محض المدّ عنها تبدّلا» (tashil + ibdal, two ways).
5. **Mukhtalifatayn — 209–212**, sama tashil of 2nd; five harakat types in sharh
   (fath+kasr, fath+damm [جاء أمة المؤمنون 44 only], damm+fath, kasr+fath, damm+kasr);
   210 types 1–2, 211 types 3–4 + type 5 ka-ya', 212 type 5 ibdal waw.
6. **Tashdid al-ta'at (al-Buzi only) — 526–535:** exactly the 31 agreed positions of
   sharh; Qunbol correctly none. (Forms/abyat defects §D.)
7. **Ya'at al-idafa:** 390–391 (fath before hamzat qat' maftuha, sama), 392
   (ذروني/ادعوني/فاذكروني Ibn Kathir fath; أوزعني Warsh+al-Buzi — Qunbol iskan),
   393–398 specific lists (397 haramiyyahum = Nafi'+Ibn Kathir), 400–403 (before
   hamza maksura Ibn Kathir iskan except listed), 407–410 (before al-, عهدي البقرة 124
   fath), 411–412 (hamzat wasl, 7), 413–419 (before non-hamza, 30; معي iskan,
   شركائي/وراءي fath, ولي دين al-Buzi khilaf).
8. **Ya'at zawa'id:** 421 (Ibn Kathir ithbat halayn), 422–434 specifics,
   427 بالوادي (Qunbol waqf khilaf), 428 أكرمني/أهانني (Nafi'+al-Buzi only),
   430 كالجواب/الباد, 434 يتّقي يوسف 90 (Qunbol only), 435 المتعالي/التلاق/التناد,
   441 نرتع يوسف (Qunbol khilaf, tariq hadhf).
9. **Recurring farsh verified in core** (word-form fits, differs from Hafs):
   460–461 هزؤا/كفؤا damm; 468–470 ينزل takhfif + exceptions; 494 خطوات al-Buzi iskan
   (Qunbol damm = Hafs, correctly absent); 495–496 damm awwal al-sakinayn;
   502 قرآن naql; 503 بيوت kasr; 516–517 يضاعف qasr+tathqil; 538 يحسب kasr;
   550–551 الميت takhfif; 553 زكرياء hamz+raf'; 570–571 كائن madd+kasr;
   574 متّ damm; 593 هذانّ/اللذانّ tashdid nun; 595 مبينة fath ya'; 598 سل naql;
   628–629 عيون/جيوب kasr; 677 تذكّرون takhfif; 765 فاسر; 778 المخلصين fath lam;
   830–831 no sakt; 852 يأجوج hamz; 860–861 عتيا damm; 900 يعدّون ghayb;
   912–914 فرضناها/رأفة/أربع/الخامسة; 965–966 اللائي (form defects §B);
   967–968 تظاهرون (form defects §B); 1084–1085 الجن fath; 1114 مؤصدة hamz (albuzi);
   1120 لهب iskan + حمالة raf' (qunbol form defect §B).

## A. Systematic extra abyat that do not govern Ibn Kathir (presentation-wrong)

- **Bayt 112 on all 12,584 mim entries** `[111,112]`: 112 is Warsh (sila before
  hamzat qat') + «وأسكنها الباقون». Core is **111 alone**. Correct: `[111]`.
- **Bayt 158 on 983 albuzi + 987 qunbol ha entries** `[158,159]`: 158 = general/agreed
  cases; distinction core is **159**. Correct: `[159]` (158 at most linked context).
- **Hamzatayn kalima albuzi `[183,195,196]` ×54**: 196 = idkhal alif for Abu 'Amr/
  Qalun/Hisham — Ibn Kathir has NO idkhal. Correct `[183]` (+195 type example).
  Qunbol mostly `[183]` — same words, inconsistent sets. Also albuzi
  `[183,195,200]` آل عمران 15 (200 idkhal, not Ibn Kathir), `[183,195,196,198]`
  الصافات 52 (198 Hisham), `[183,195,196,1076]` الملك 16–17 (1076 Qunbol-only ibdal —
  wrong riwaya), `[183,195,196,789]` الرعد/السجدة (196 still wrong).
  Qunbol defects: الأحقاف 20 word أَذْهَبْتُمُوٓ = Hafs single-hamza form, abyat
  `[186,187,188]` missing 183 core (Qunbol أأذهبتم tashil); آل عمران 73 `[188]` alone
  missing 183; أئمة qunbol `[199]` ×4 / albuzi الأنبياء 73 `[199]` vs albuzi
  `[183,199]` ×4 — correct `[183,199]` both.
- **Muttafiqatayn:** albuzi `[202,203,204]` ×29, `[202,204]` ×17 (202–203 Abu 'Amr
  isqat context; core 204; يوسف 53 `[202,204,205]` 205 khilaf relevant).
  Qunbol `[206,207]` ×28 — **207 Warsh-only, wrong extra**; `[206]` ×6;
  `[202,203,204,206]` ×8 هود with word = second word only (أَمْرُنَا…) — 202–204 do
  not govern Qunbol and truncation loses the first hamza.
- **Mukhtalifatayn subsets inconsistent:** albuzi `[209,210]` ×15, `[209,210,211]`
  ×18, `[209,211,212]` ×23; qunbol `[209,210]` ×27, `[209,210,211]` ×26,
  `[209,211,212]` ×5 — same harakat type gets different sets; correct set is by type
  (210 for fath+kasr/fath+damm, 211 for damm+fath/kasr+fath, 211+212 damm+kasr).
  **Truncated-word entries** (first hamza word missing, pair unverifiable from entry):
  albuzi الكهف 102 إِنَّا، مريم 3 إِذْ، مريم 7 إِنَّا، البقرة 142/213 إِلَىٰ، البقرة 235
  أَوْ، المائدة 14/64 إِلَىٰ، الأعراف 155 أَنْتَ، الأعراف 188 إِنْ، الأنفال 32 أَوْ;
  qunbol additionally البقرة 133 إِذْ، التوبة 23/28 إِن، هود 87 إِنَّكَ، يوسف 24/100
  إِنَّهُ، المؤمنون 44 أُمَّةً (the sole fath+damm — word must show جاء أمة), النور 6
  إِلَّا، الشعراء 4 آيَةً، النمل 80 إِذَا، فاطر 1 إِنَّ، 15 إِلَىٰ، 43 إِلَّا، الشورى
  27/51 إِنَّهُ، البقرة 282 أَنْ/إِذَا، آل عمران 13 إِن، 47 إِذَا، النساء 51 أَهْدَىٰ،
  المائدة 101 إِن، الأنعام 144 إِذْ. Suspect type assignment: الحج 65 السماء أن
  (fath+fath = muttafiqatayn, not mukhtalifatayn).
- **Ya' idafa generic context:** `[390,391]` attached to non-390 positions (before
  non-hamza / kasra hamza, e.g. ليَ المائدة 116; sets `[390,391,631]`, `[390,391,754]`,
  `[390,391,770]`…) — 390's rule does not apply there; surah farsh bayt is the locator.
  Similarly `[413,417]` generic for معي/لي.
- **Zawa'id:** 420 definition bayt as extra (`[420,421,430]` etc.); `[421,423]` vs
  `[422,423]` inconsistent for same sama words (الكهف يهدين/يؤتين/تعلمن vs الشورى
  الجوار/القمر الداع/الفجر يسري).
- **Qunbol صراط `[108,109]` ×46**: 109 = Khalaf/Khallad ishmam, extra for Qunbol;
  core 108 second shatr (sin). Al-Buzi sad = Hafs, correctly absent.
- Multi-ruling sets attached whole to each word (912–914 ×4 rulings; 973/974;
  995/996; 998–1000; 1053–1055; 1084/1085; 1096/1098 جمالات; 1108/1109) — extra
  abyat per word, inconsistent between riwayat (see §F).

## B. Wrong entries: should not exist / agreed / wrong riwaya / wrong word-form

### B1. Usul extraction errors (exact counts)
- **Mim before sakin (no sila for anyone, bayt 113, agreed):** albuzi **127** entries
  ending مْ (126 in juz16 pp.302–321 الكهف 79–طه 134 + الكهف 59 لِمُهْلِكِهِمْ),
  qunbol **3** (الكهف 59، طه 61 فيسحتكم، طه 133 يأتهم). Remove; if kept dalil is 113.
- **Non-mim word labelled sila:** albuzi يس 50 يَرْجِعُونَ (also يس 53 جَمِيعٌ، القلم 20
  لَيَصْرِمُنَّهَا in earlier pass — recheck); qunbol التوبة 24 اقْتَرَفْتُمُوهَا
  (mim+pronoun, agreed).
- **Mim+pronoun agreed sila** (sharh 111: sila for all): albuzi 14, qunbol 20
  (ثقفتموهم type) — not khilaf entries.
- **Ha entries where ha is not after sakin / extraction truncations:** albuzi يوسف 50
  جَاءَهُ، يوسف 96 أَلْقَنَهُ (form suspect)، الذاريات 40 وَجُنُودَهُ، القيامة 17
  قُرَانَهُۥ; qunbol النور 15 بِهِۦ، 17 لِمِثْلِهِۦ، 39 يَحْسِبُهُۥ، الزخرف 54
  قَوْمَهُۥ، الجن 27 خَلْفِهِۦ، and ـنَهُۥ forms with alif dropped (أنجينه/رددنه/
  آتينه/أخذنه/وعدنه/متعنه). Each needs ayah check; as written, suspect.
- **يرضه الزمر 7** `[158,159]` both: valid distinction (Ibn Kathir sila vs Hafs qasr)
  but core is **164**, not 158–159. Correct `[164]`.
- **Duplicate special entries:** ويتّقه النور 52 ×2 and أرجئه الشعراء 36 ×2 in EACH
  riwaya (same page/ref/word/abyat — single occurrence in ayah); أنسانيه الكهف 63
  entered twice (farsh `[844]` + ha `[158,159,844]`); فألقه النمل 28 albuzi
  `[160,161,162]` vs qunbol `[160,161,162,163]` inconsistent; لدنه النساء 40
  `[158,159]` generic (core 832–833 type ruling — verify), الفتح 10 عليه albuzi
  `[158,159]` vs qunbol `[844]` — correct `[844]` both.
- **Missing ha' specials:** نؤته آل عمران 145 ×2, الشورى 20, يأته طه 75 — absent both
  riwayat (Ibn Kathir sila, Hafs qasr). النساء 115: albuzi entry word نُؤْتِيهِ is
  wrong word for the ref (نوله/نصله); qunbol absent. يؤده آل عمران 75 entered as
  تأمنه `[158,159]` — position valid, word is the other occurrence.
- **Qunbol صراط sad forms ×11** (word-form = Hafs, Qunbol reads sin): الحجر 41
  صِرَاطٌ، النحل 76/121 صِرَاطٍ، سبأ 6 صِرَاطٍ، يس 4 صِرَاطٍ، 61 صِرَاطٌ، 66
  الصِّرَاطَ، الصافات 23 صِرَاطِ، 118 الصِّرَاطَ، ص 22 الصِّرَاطِ، آل عمران 101
  صِرَاطٍ. Correct form سِرَاط in all; abyat `[108]`.

### B2. Wrong riwaya / agreed-with-Hafs farsh
- **782 ييأس qalb → qunbol ×5** (يوسف 80/87×2/110، الرعد 31): sharh al-Buzi khilaf
  only; Qunbol = Hafs. Remove. Al-Buzi khilaf must be noted as خلاف (two ways).
- **686 أن لعنة الأعراف 44:** albuzi أَنَّ لَعْنَةَ = Hafs form — al-Buzi agrees,
  entry should not exist; Qunbol takhfif+raf' entry to verify/add.
- **849 أتبع الكهف 85/89/92:** albuzi فَاتَّبَعَ form wrong (Ibn Kathir wasl hamza +
  tashdid ta' maftuha فَاتَّبَعَ); qunbol `[849,850]` mixed with جزاء/حمئة.
- **917 سحاب النور 40:** qunbol سَحَابِ form suspect (Qunbol tanwin + jarr ظلمات);
  albuzi idafa form correct.
- **924 يضاعف الفرقان 69 qunbol** يُضَاعَفْ: raf'/jazm ruling is Ibn 'Amir/Shu'ba vs
  rest; Ibn Kathir distinction is 516–517 (يُضَعَّفْ qasr+tathqil). Abyat wrong.
- **965 اللائي:** albuzi اللَّائِي hamz+ya' form wrong (al-Buzi ya' sakina bila hamz,
  حج); qunbol اللَّاءِ/اللائي hamz = Hafs — agreed, entry should not exist for Qunbol.
- **967–968 تظاهرون forms:** البقرة 85 both تَظَّاهَرُونَ (alif + takhfif ha' =
  Ibn 'Amir form) wrong — Ibn Kathir تَظَّهَّرُونَ (tashdid za'/ha', qasr);
  التحريم 4 albuzi تَظَّاهَرَا wrong, qunbol تَظَّهَّرَا correct; الأحزاب 4
  تَظَّهَّرُونَ correct both.
- **973 وقرن/تكون:** forms وقِرْنَ kasr / تكون ta' are in fact Ibn Kathir vs Hafs
  (sharḥ: نافع وعاصم فتح القاف; هشام والكوفيون يكون) — entries valid, sets
  inconsistent qunbol `[973]` vs albuzi `[973,974]`.
- **979 أكل سبأ 16** under `[979]`: tanwin agreed with Hafs (Abu 'Amr idafa only) —
  entry wrong; يجزي/الكفور raf' part valid.
- **987 عملته يس 35** albuzi `[158,159,987]`: hadhf ha' is صحبة (Shu'ba/Hamza/Kisa'i);
  Ibn Kathir ithbat = Hafs, agreed — entry wrong. القمر raf' part valid.
- **992 لتنذر الأحقاف 12:** albuzi ta' correct (sharḥ: al-Buzi sahih ta' only);
  qunbol ya' entry missing. يس 70 لينذر ya' = Hafs, correctly absent.
- **997 ينزفون الصافات 47** both: fath zay = Hafs (kasr Hamza/Kisa'i) — agreed,
  entries wrong. الواقعة 19: albuzi يَنزِفُونَ fath correct; qunbol يُنزِفُونَ
  damm ya'/kasr zay form wrong.
- **1008 تأمروني الزمر 64 qunbol** under `[1008,1009]`: tashdid nun = Hafs, agreed;
  ya' idafa core is 397. Entry wrong as farsh.
- **1025 يصدون الزخرف 57 albuzi** يَصِدُّونَ kasr sad: 'Asim also kasr — Hafs agreed,
  entry wrong; qunbol absence correct.
- **1035 ليوفيهم الأحقاف 19 albuzi:** ya' = 'Asim/Hafs, agreed — entry wrong;
  qunbol absence correct.
- **1048 المسيطرون الطور 37 albuzi** sad form: al-Buzi sad = Hafs (khilaf) —
  suspect/agreed; qunbol sin correct (sharḥ: هشام وقنبل وحفص بخلف سين).
- **1089 نصفه/ثلثه المزمل 20 qunbol** nasp: Kufi+Ibn Kathir nasp — Hafs agreed,
  entries wrong; albuzi absence correct.
- **1115 رأه العلق 7 qunbol** qasr hamza: Ibn Mujahid riwaya, sharḥ لم يأخذ به —
  suspect entry; al-Buzi absence correct.
- **744 لأقسم القيامة 1** both: Qunbol + al-Buzi khilaf hadhf alif — al-Buzi خلاف
  note required; check companion ولأدراكم يونس 16 presence.
- **559–562 هأنتم qunbol** ×4 (آل عمران 66/119، النساء 109، محمد 38) complete;
  sets inconsistent (`[559,560]` ×3 vs `[559,560,561,562]`); al-Buzi absence correct.

### B3. Wrong word-form (one riwaya correct, other = Hafs/other reader) — correct abyat = cited set core
Albuzi form wrong / qunbol correct: 800 ليضلوا لقمان 6 لِيُضِلَّ damm (Ibn Kathir
fath); 820 قسطاس الشعراء 182 qunbol kasr = Hafs (albuzi damm correct — reversed);
843 لمهلكهم الكهف 59/مهلك النمل 49 لِمُهْلِكِهِمْ kasr lam = Hafs (Ibn Kathir
لِمُهْلَكِهِمْ damm mim+fath lam) both; 851 سدا يس 9 albuzi سَدًّا fath (Ibn Kathir
damm, qunbol correct; الكهف السدين/سدا fath agreed with Hafs, correctly absent);
854 مكنني الكهف 95 albuzi مَكَّنَنِي idgham = Hafs (qunbol izhar correct);
863 من تحتها مريم 24 albuzi مَنْ kasr = Hafs (qunbol fath+nasp correct);
878 تلقف طه 69 both jazm form = Hafs (Ibn Kathir raf'+tashdid qaf; al-Buzi also 526);
881 بملكنا طه 87 albuzi بِمَلْكِنَا fath (Ibn Kathir kasr, qunbol correct);
895 سواء الجاثية 21 albuzi سَوَاءً nasp = Hafs (raf' correct qunbol);
901 معجزين سبأ 5/38 albuzi مُعْجِزِينَ form (qunbol مُعَجِّزِينَ correct);
915 توقد النور 35 qunbol تُوقَدُ (albuzi تَوَقَّدَ correct);
932 شهاب النمل 7 tanwin form wrong where written بِشِهَابٍ (Ibn Kathir hadhf tanwin),
مكث albuzi فَمَكَثَ fath = 'Asim (damm correct qunbol);
943 آتوه النمل 87 albuzi qasr = Hafs/Hamza (madd+damm t correct qunbol);
949 ساحران القصص 48: albuzi سَاحِرَانِ = Hafs agreed entry wrong, qunbol سِحْرَانِ
Kufi form wrong — Ibn Kathir سَاحِرَانِ, so no entry either riwaya;
952 النشأة albuzi qasr (madd correct qunbol); 954 آية العنكبوت 50 albuzi plural
آيات (singular correct qunbol); 957 وليتمتعوا albuzi kasr lam = Hafs (iskan qunbol
correct); 961 يتخذ لقمان 6 albuzi nasp = Hafs (raf' qunbol correct);
971 العذاب الأحزاب 30 qunbol nasp (raf' albuzi correct);
1004 فالحق ص 84 albuzi raf' = 'Asim (nasp qunbol correct);
1005 سالما الزمر 29 albuzi سَلَمًا qasr (madd+kasr lam qunbol correct);
1008 فتحت qunbol takhfif = Hafs (tashdid albuzi correct, incl النبأ 19);
1012 فأطلع غافر 37 qunbol nasp = Hafs (raf' albuzi), أدخلوا 46 qunbol kasr kha'
(damm albuzi correct); 1015 نحسات فصلت 16 albuzi kasr ha' (iskan qunbol correct);
1016 ثمرات فصلت 47 albuzi plural = Hafs (singular qunbol correct);
1021 ينشأ الزخرف 18 albuzi damm+tashdid = صحاب (fath+takhfif qunbol correct);
1023 سقفا الزخرف 33 albuzi damm+damm (fath+iskan qunbol correct);
1024 جاءنا الزخرف 38 albuzi qasr (madd qunbol correct), أسورة 53 albuzi
أَسْوِرَةٌ = Hafs (أَسَاوِرَةٌ qunbol correct);
1028 قيله الزخرف 88 albuzi kasr = 'Asim/Hamza (nasp+damm qunbol correct);
1029 رب الدخان 7 albuzi jarr = Hafs (raf' qunbol correct);
1030 فاعتلوه الدخان 47 albuzi kasr ta' (damm qunbol correct);
1041 فسيؤتيه الفتح 10 qunbol ya' (nun albuzi correct), ref/word also entered as ha;
1043 شطأه الفتح 29 qunbol iskan ta' (fath albuzi correct);
1047 ألتناهم الطور 21 albuzi fath lam (kasr qunbol correct);
1063 نزل الحديد 16 qunbol takhfif = Hafs (tashdid albuzi correct);
1066 انشزوا المجادلة 11 kasr shin is Ibn Kathir (verify written form; damm = Hafs);
1072 خشب المنافقون 4 qunbol iskan shin correct, al-Buzi absence correct (damm = Hafs);
1080 يؤمنون/يذكرون الحاقة 41–42 albuzi ya' correct, qunbol missing suspect,
ref 41 vs 42 inconsistent;
1083 نصب المعارج 43 albuzi damm+damm = Hafs (fath+iskan qunbol correct);
1090 الرجز المدثر 5 albuzi damm = Hafs (kasr qunbol correct);
1092 القيامة 20/21/37 albuzi ta' forms تُحِبُّونَ/وَتَذَرُونَ wrong (Ibn Kathir
ya': يُحِبُّونَ/وَيَذَرُونَ, qunbol correct but refs off by one 19/20/36; تمنى ta'
both correct vs Hafs يمنى);
1096 خضر الإنسان 21 albuzi raf' = Hafs (jarr qunbol correct);
1101 تزكى/تصدى عبس albuzi tashdid correct (حرمي), qunbol takhfif form wrong;
1102 فتنفعه عبس 4 albuzi nasp = 'Asim (raf' qunbol correct);
1103 سجرت التكوير 6 albuzi tashdid wrong (takhfif qunbol), نشرت 10 qunbol takhfif
wrong (tashdid albuzi), سعرت 12 albuzi tashdid wrong (takhfif qunbol);
1104 يوم الانفطار 19 albuzi nasp (raf' qunbol correct);
1106 يصلى الانشقاق 12 albuzi fath+takhfif wrong (damm+tashdid qunbol),
لتركبن 19 albuzi damm ba' = Hafs (fath qunbol correct);
1111 تحضون الفجر form correct both, qunbol ref 20 wrong (18);
1112 فك رقبة/إطعام البلد albuzi raf' forms = Hafs (nasp/past qunbol correct);
1114 مؤصدة qunbol موصدة bila hamz form wrong (hamz albuzi correct);
1120 حمالة qunbol nasp form suspect (raf' correct).
Also: 576 قتلوا, 610 نزّل/أنزل النساء 136/140, 611 نؤتيهم/الدرك, 644–645 أنجيتنا/
ينجيكم (sets `[644,645]` vs `[645]` inconsistent), 687–688 النجوم مسخرات nasb valid,
نشراً ref الأعراف 56 vs 57 off-by-one qunbol; 773–776 يوسف نرتع/بشرى sets
inconsistent, Qunbol narta' ya' khilaf (441) not cited, 773–774 غيابات/تأمننا do
not govern Ibn Kathir; 783 يوحى النحل 43/الأنبياء 7/25 valid, يوسف 109 word-form
check (Ibn Kathir يوحى vs written نوحي); 788 تسقى الرعد 4 ta' valid; 795 توقدون
ta' valid, يقاتلون-type fath-ta' forms wrong where written; 808 تدعون النحل 20 ta'
valid, شركائي al-Buzi khilaf not entered (sharḥ لا يقرأ به — note only);
813 ظعنكم fath valid; 822 يذّكّر مريم 67 tashdid valid; 827 كسفا سبأ 9 qunbol
`[828]` alone wrong core (828 Hafs tahril; core 827); 834 تزاور الكهف 17 form
verify full sharh; 838 ثمر damm valid; 844 أنسانيه/عليه core 844 (158–159 extra);
860–861 damm forms correct; 876 فيسحتكم fath valid (+ sakin-mim double entry);
885 يأتهم طه 133 ta' valid, sharh block `[تصوير]` evidence gap;
890 ليحصنكم الأنبياء 80 ya' valid — albuzi missing suspect (qunbol only);
892 للكتاب singular valid; 898 يدفع/أذن/هدمت valid;
903 أمانتهم singular, سيناء kasr valid vs Hafs fath, تنبت written fath form wrong
(damm ta'+kasr ba'); 905 تترا tanwin, وأن هذه fath valid;
920 يجعل raf', يستطيعون ya' valid; 923 تشقق الفرقان 25/ق 44 tashdid shin form
suspect (verify غالب ramz); 927 حذرون/فرهين qasr, خلق fath+iskan valid;
933 سبأ al-Buzi fath bila tanwin / Qunbol iskan both correct;
937 يخفون/يعلنون ya' valid, تمدونني abyat inconsistent (`[937]` albuzi vs
`[421,426]` qunbol — core 426+421); 938 ساقيها/سوق Qunbol hamz valid, written
سَأَقَيْهَا fath-hamza spelling suspect (hamza sakina), al-Buzi absence correct;
940 إنا النمل 51/إن الناس 82 kasr, تشركون ta' valid; 941 ادّارك النمل 66 forms
أَدْرَكَ/بَلْ أَدْرَكَ suspect (Ibn Kathir takhfif sakin dal + qat' hamza);
947 جذوة kasr, الرهب fath+fath valid; 948 يصدقني raf', قال موسى bila waw valid;
950 لخسف damm+kasr valid; 953 مودة raf' bila tanwin (tanwin form wrong where
written); 955 ونقول nun valid; 958 عاقبة raf', لنذيقهم Qunbol nun correct /
al-Buzi absence correct, للعالمين kasr agreed absence correct;
959 أثر singular valid; 960 تنفع ta' valid; 962 نعمة singular; 963 خلقه iskan;
970 مقام fath, لأتوها qasr valid; 971 أسوة kasr, نضعف qasr+tathqil valid;
978 مساكنهم fath+alif+kasr kaf valid; 980 بعّد qasr+tashdid, صدق takhfif valid;
986 تنزيل raf' valid (spelling variant only); 988 يخصمون fath+tashdid valid;
995 بزينة hadhf tanwin, يسمعون takhfif valid, sets inconsistent;
998–1000 الله ربكم raf' valid, sets inconsistent, رَبُّكُمُو mim entry double-counts;
1001 عبدنا singular; 1002 يوعدون ya' (ص + ق), غساق takhfif valid;
1005 أمن takhfif valid; 1018 يوحى fath ha', يفعلون ya' valid;
1026 آلهتنا tashil spelling variant, core ok; 1027 تشتهي hadhf ha', يرجعون ya' valid;
1033 حسنا valid, الساعة raf' agreed absence/entry suspect;
1034 يتقبل/أحسن/يتجاوز ya'+raf' valid; 1036 ترى ta' + مساكنهم nasp valid,
qunbol extra مساكنهمو duplicate-ish; 1050 مناءة, 1051 ضئزى hamz valid;
1053–1055 شواظ kasr shin + نحاس jarr valid, sets inconsistent;
1060 قدرنا takhfif, شرب fath shin valid; 1063 مصدقين takhfif sad valid;
1068 جدار singular kasr; 1069 يفصل damm+fath; 1071 أنصارا tanwin;
1074 بالغ أمره tanwin+nasp; 1082 نزاعة raf', بشهادتهم singular;
1086 نسلكه ya', قال إنما valid; 1093–1094 قواريرا tanwin/qasr = waqf khilaf, note;
1096 يشاءون ya' valid; 1100 رب السماوات/الرحمن raf' valid, ref النبأ 36 vs 37
off-by-one; 1102 إنا صببنا kasr valid; 1104 بظنين za', فعدلك tashdid valid;
1105 فاكهين qasr; 1108–1109 يسمع/لاغية ya'+raf' valid.

## C. Ta'at details
31 albuzi entries match sharh list. Suspects: word-forms without written tashdid —
البقرة 267 وَلَا تَيَمَّمُوا، آل عمران 103 وَلَا تَفَرَّقُوا، المائدة 2 وَلَا تَعَاوَنُوا;
تلقف ×3 inconsistent abyat (الأعراف 117 `[526,694]`, طه 69 `[526,878]` jazm form,
الشعراء 45 `[526,528]`). Missing 2 khilaf positions كنتم تمنون آل عمران 143,
فظلتم تفكهون الواقعة 65 (bayt 535) — خلاف not entered, note.

## D. Fawatih / missing
- **No basmala entries (abyat 100–107):** Ibn Kathir basmala between surahs missing
  entirely. **No takbir (1121–1133):** al-Buzi takbir from آخر الضحى (1128) missing;
  Qunbol none (عن المكين khilaf 1126 — note).
- الفاتحة ملك `[108]` both correct. عليهم/إليهم kasr ha' agreed, correctly absent
  as farsh (entered only as mim sila).
- Missing suspects collected: نؤته ×3 + يأته طه 75 (both), النساء 115 نوله/نصله
  (qunbol; albuzi wrong word), لتنذر الأحقاف (qunbol), ليحصنكم (albuzi),
  يؤمنون/يذكرون الحاقة (qunbol), أن لعنة Qunbol form (verify).

## E. Inconsistent abyat for same word (examples; full derivable from sets)
Hamzatayn kalima `[183,195,196]` vs `[183]`; أئمة `[183,199]` vs `[199]`;
muttafiqatayn 3 set variants; mukhtalifatayn 3 variants; ينزل `[468]` qunbol ×11
vs `[468,469]` albuzi ×24/qunbol ×3 vs `[468,469,470]`; زكرياء `[553]` vs
`[553,209,210]` (compound with إذ/إنا — legitimate, note); كائن `[570]` ×2 albuzi
(الطلاق ref 8 vs 7 suspect) vs `[570,571]`; قتل آل عمران 146 `[570,571]` vs `[571]`;
يحسبن آل عمران 178/180/188 `[538,579]`/`[538,583]`/`[538,584]`/qunbol
`[538,583,584]`; يكتمون/ليبيننه `[583]` vs `[583,584]`; اللذان النساء 16 `[593]`
vs `[592,593]`; مبينة الطلاق 1/11 ref/form variants; عيون/جيوب `[628]` vs
`[628,629]` split by riwaya; تذكرون `[677]` vs `[677,681]` الأعراف 3/57 albuzi,
`[677,941]` النمل/الصافات/الجاثية, `[681]` الأعراف 2 qunbol (ref 2 vs 3);
هأنتم, يوسف 12/19, تمدونني, فألقه, عليه الفتح 10, جمالات, الجن 1084/1085 above.
Exact-duplicate groups 204 per riwaya are mostly legitimate repeated occurrences
in one ayah (e.g. الفاتحة 7 عليهم ×2) — not reported as duplicates except §B1
single-occurrence specials.

## Conclusion
Core dalil assignment is sound for the usul system and most farsh. The data is
**not clean**: (1) presentation violates the one-position-per-page / core-bayt rule
systematically (112, 158, 196, 207, generic 390/413, multi-ruling sets);
(2) ~130 sakin-mim + agreed/mim+pronoun entries should not exist; (3) wrong-riwaya
entries (782 qunbol, 965 qunbol, 1025/1035 albuzi, 1089 qunbol…); (4) ~70
word-form errors, usually one riwaya carrying the Hafs form; (5) missing ha'
specials, basmala and al-Buzi takbir. Fix order: remove §B1/B2, correct §B3 forms,
add §D missing, then normalize abyat sets to core (+ linked shatr) consistently
across both riwayat.
