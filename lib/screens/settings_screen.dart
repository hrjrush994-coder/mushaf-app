// شاشة الإعدادات: خيار "عند فتح التطبيق"، والمظهر والصفحة
// (الوضع الليلي، الكلمات المفتاحية، لون الصفحة)، ولمحة عن
// التطبيق، ومصادر المصاحف والمتون وشروح المتون.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/enlarged_text.dart';
import '../data/launch_mode.dart';

/// تفضيلات المظهر والصفحة، محفوظة في SharedPreferences بالمفاتيح:
/// `dark_mode` (الافتراضي مغلق)، `keywords_shown` (الافتراضي
/// مفتوح)، `page_bg_yellow` (الافتراضي مغلق = صفحة بيضاء).
///
/// الوضع الليلي يلوّن واجهة التطبيق فقط (رمادي غامق) ولا يمسّ
/// صفحات المصاحف ولا المتون؛ لون الصفحة والكلمات المفتاحية
/// يخصّان صفحة المصحف المعروضة في القارئ وحده.
class UiPrefsStore {
  static const String darkModeKey = 'dark_mode';
  static const String keywordsShownKey = 'keywords_shown';
  static const String pageBgYellowKey = 'page_bg_yellow';

  /// لون خلفية الصفحة الأصفر (كريمي دافئ) والأبيض.
  /// نفس درجة الأصفر الفاتح في خط تصيير الصفحة المكبَّرة.
  static const Color pageYellow = Color(0xFFFFFEF2);
  static const Color pageWhite = Colors.white;

  static Future<bool> _get(String key, bool fallback) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? fallback;
  }

  static Future<void> _set(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  static Future<bool> darkMode() => _get(darkModeKey, false);
  static Future<bool> keywordsShown() => _get(keywordsShownKey, true);
  static Future<bool> pageBgYellow() => _get(pageBgYellowKey, false);

  static Future<void> setDarkMode(bool value) async {
    // الحفظ أولًا ثم الإشعار: القارئ يعيد التصيير عند الإشعار
    // ويقرأ القيمة المحفوظة، فلا يسبق الإشعارُ الحفظَ.
    await _set(darkModeKey, value);
    darkModeNotifier.value = value;
  }

  static Future<void> setKeywordsShown(bool value) async {
    await _set(keywordsShownKey, value);
    keywordsShownNotifier.value = value;
  }

  static Future<void> setPageBgYellow(bool value) async {
    await _set(pageBgYellowKey, value);
    pageBgYellowNotifier.value = value;
  }

  /// يحمّل القيم المحفوظة في المُشعِرات الحية (عند إقلاع
  /// التطبيق وفتح الإعدادات والقارئ) حتى تنعكس فورًا بلا إعادة
  /// تشغيل. يفشل بصمت إن غابت المنصة (اختبارات بلا mock).
  static Future<void> load() async {
    try {
      darkModeNotifier.value = await darkMode();
      keywordsShownNotifier.value = await keywordsShown();
      pageBgYellowNotifier.value = await pageBgYellow();
    } catch (_) {
      // تبقى القيم الافتراضية.
    }
  }
}

/// الحالة الحية لتفضيلات المظهر: يسمعها التطبيق (الثيم) والقارئ
/// (لون الصفحة والكلمات المفتاحية) فتتحدث الواجهة لحظيًا عند
/// تبديل أي خيار من الإعدادات.
final ValueNotifier<bool> darkModeNotifier = ValueNotifier<bool>(false);
final ValueNotifier<bool> keywordsShownNotifier = ValueNotifier<bool>(true);
final ValueNotifier<bool> pageBgYellowNotifier = ValueNotifier<bool>(false);

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  LaunchMode _mode = LaunchMode.home;
  bool _loaded = false;

  // تكبير نص المصاحف (الافتراضي مفعّل).
  bool _enlarged = true;

  // المظهر والصفحة.
  bool _darkMode = darkModeNotifier.value;
  bool _keywordsShown = keywordsShownNotifier.value;
  bool _pageBgYellow = pageBgYellowNotifier.value;

  @override
  void initState() {
    super.initState();
    LaunchModeStore.get().then((mode) {
      if (mounted) {
        setState(() {
          _mode = mode;
          _loaded = true;
        });
      }
    });
    EnlargedTextStore.get().then((value) {
      if (mounted) setState(() => _enlarged = value);
    });
    UiPrefsStore.load().then((_) {
      if (mounted) {
        setState(() {
          _darkMode = darkModeNotifier.value;
          _keywordsShown = keywordsShownNotifier.value;
          _pageBgYellow = pageBgYellowNotifier.value;
        });
      }
    });
  }

  Future<void> _setMode(LaunchMode mode) async {
    setState(() => _mode = mode);
    await LaunchModeStore.set(mode);
  }

  @override
  Widget build(BuildContext context) {
    // لون التمييز من الثيم: أخضر في النهاري، وأخضر مزرقّ فاتح
    // على الرمادي الغامق في الليلي.
    final green = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('عند فتح التطبيق'),
          Card(
            child: RadioGroup<LaunchMode>(
              groupValue: _loaded ? _mode : null,
              onChanged: (mode) {
                if (mode != null) _setMode(mode);
              },
              child: Column(
                children: [
                  RadioListTile<LaunchMode>(
                    title: const Text('فتح آخر موضع'),
                    subtitle: const Text(
                      'يفتح التطبيق على آخر مصحف أو متن قُرئ، وعلى صفحته.',
                    ),
                    value: LaunchMode.last,
                    activeColor: green,
                  ),
                  const Divider(height: 1),
                  RadioListTile<LaunchMode>(
                    title: const Text('فتح الشاشة الرئيسية'),
                    subtitle: const Text(
                      'يفتح التطبيق دائمًا على قائمة المصاحف والمتون.',
                    ),
                    value: LaunchMode.home,
                    activeColor: green,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('المظهر والصفحة'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('الوضع الليلي'),
                  subtitle: const Text(
                    'رمادي غامق لواجهة التطبيق فقط؛ صفحات المصاحف والمتون تبقى كما هي دون أي تغيير.',
                  ),
                  value: _darkMode,
                  activeThumbColor: green,
                  onChanged: (value) async {
                    setState(() => _darkMode = value);
                    await UiPrefsStore.setDarkMode(value);
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('الكلمات المفتاحية'),
                  subtitle: Text(
                    _keywordsShown
                        ? 'مفتوحة: تظهر الكلمات المفتاحية أسفل صفحة المصحف.'
                        : 'مغلقة: تُخفى الكلمات المفتاحية من أسفل صفحة المصحف.',
                  ),
                  value: _keywordsShown,
                  activeThumbColor: green,
                  onChanged: (value) async {
                    setState(() => _keywordsShown = value);
                    await UiPrefsStore.setKeywordsShown(value);
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('لون الصفحة'),
                  subtitle: Text(
                    _pageBgYellow
                        ? 'أصفر: خلفية صفحة المصحف صفراء فاتحة.'
                        : 'أبيض: خلفية صفحة المصحف بيضاء.',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment<bool>(value: false, label: Text('أبيض')),
                      ButtonSegment<bool>(value: true, label: Text('أصفر')),
                    ],
                    selected: <bool>{_pageBgYellow},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) async {
                      final value = selection.first;
                      setState(() => _pageBgYellow = value);
                      await UiPrefsStore.setPageBgYellow(value);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('تكبير نص المصحف'),
          Card(
            child: SwitchListTile(
              title: const Text('تكبير نص المصاحف'),
              subtitle: const Text(
                'يكبّر نص صفحات المصاحف الواحد والعشرين كلها مع بقاء إطار كل مصحف وصندوق ألوانه، لتسهيل القراءة. أوقفها للعودة للعرض العادي.',
              ),
              value: _enlarged,
              activeThumbColor: green,
              onChanged: (value) async {
                setState(() => _enlarged = value);
                await EnlargedTextStore.set(value);
              },
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('لمحة عن التطبيق'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'تطبيق مصاحف القراءات العشر: واحد وعشرون مصحفًا بروايات القراءات العشر، مع قسم المتون: متن الشاطبية، والمقدمة الجزرية، وتحفة الأطفال، وشروحها، لتيسير قراءة القرآن الكريم ومدارسة علم القراءات والتجويد.',
                style: TextStyle(fontSize: 16, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر المصاحف'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'المصاحف الواحد والعشرون مأخوذة من موقع إسلام ويب — صفحة القراءات العشر:\nislamweb.net/ar/rewayat/القراءات-العشر',
                style: TextStyle(fontSize: 15, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'متن الشاطبية (حرز الأماني ووجه التهاني في القراءات السبع)، والمقدمة الجزرية، وتحفة الأطفال — من نسخ مطبوعة معتمدة.',
                style: TextStyle(fontSize: 15, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر شروح المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الوافي في شرح الشاطبية — عبد الفتاح القاضي — المكتبة الشاملة:\nshamela.ws/book/38075',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'فتح ذي الجلال في شرح تحفة الأطفال — موقع الألوكة:\nalukah.net/literature_language/0/36192',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'المنح الفكرية في شرح المقدمة الجزرية — ملا علي القاري — موقع ذهبي (مرآة الشاملة):\nthahabi.org/book/21890',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر السير الذاتية'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'معرفة القراء الكبار على الطبقات والأعصار — شمس الدين الذهبي — المكتبة الشاملة:\nshamela.ws/book/8349',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'غاية النهاية في طبقات القراء — ابن الجزري — المكتبة الشاملة:\nshamela.ws/book/30040',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر صوت المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'متن الشاطبية: قراءة الشيخ عبد الرشيد صوفي — سلسلة «قراءة متن الشاطبية» — موقع إسلام هاوس (IslamHouse).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'المقدمة الجزرية: قراءة الشيخ سعد بن سعيد الغامدي — «متن المقدمة الجزرية» — أرشيف الإنترنت (archive.org).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'تحفة الأطفال: قراءة الشيخ سعد بن سعيد الغامدي — «متن تحفة الأطفال» — أرشيف الإنترنت (archive.org).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
