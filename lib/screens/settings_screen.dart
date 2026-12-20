// شاشة الإعدادات: خيار "عند فتح التطبيق"، والمظهر والصفحة
// (الوضع الليلي، الكلمات المفتاحية — الصفحة بيضاء دائمًا)،
// وأيقونة التطبيق على الشاشة الرئيسية، ولمحة عن التطبيق،
// ومصادر المصاحف والمتون وشروح المتون.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/enlarged_text.dart';
import '../data/launch_mode.dart';

/// تفضيلات المظهر والصفحة، محفوظة في SharedPreferences بالمفاتيح:
/// `dark_mode` (الافتراضي مغلق)، `keywords_shown` (الافتراضي
/// مفتوح). صفحة المصحف بيضاء دائمًا (لا خيار لون منذ v2.8).
///
/// الوضع الليلي يلوّن واجهة التطبيق فقط (رمادي غامق) ولا يمسّ
/// صفحات المصاحف ولا المتون؛ الكلمات المفتاحية تخصّ صفحة
/// المصحف المعروضة في القارئ وحده.
class UiPrefsStore {
  static const String darkModeKey = 'dark_mode';
  static const String keywordsShownKey = 'keywords_shown';

  /// مفتاح لون الصفحة الأصفر في الإصدارات السابقة؛ يُحذف عند
  /// التحميل حتى تعود الصفحة بيضاء عند من كان مفعّله.
  static const String _legacyPageBgYellowKey = 'page_bg_yellow';

  /// خلفية صفحة المصحف: بيضاء دائمًا.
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

  /// يحمّل القيم المحفوظة في المُشعِرات الحية (عند إقلاع
  /// التطبيق وفتح الإعدادات والقارئ) حتى تنعكس فورًا بلا إعادة
  /// تشغيل. يفشل بصمت إن غابت المنصة (اختبارات بلا mock).
  static Future<void> load() async {
    try {
      darkModeNotifier.value = await darkMode();
      keywordsShownNotifier.value = await keywordsShown();
      // ترحيل صامت: حذف اختيار الأصفر القديم (الصفحة بيضاء الآن).
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyPageBgYellowKey);
    } catch (_) {
      // تبقى القيم الافتراضية.
    }
  }
}

/// الحالة الحية لتفضيلات المظهر: يسمعها التطبيق (الثيم) والقارئ
/// (الكلمات المفتاحية) فتتحدث الواجهة لحظيًا عند تبديل أي خيار
/// من الإعدادات.
final ValueNotifier<bool> darkModeNotifier = ValueNotifier<bool>(false);
final ValueNotifier<bool> keywordsShownNotifier = ValueNotifier<bool>(true);

/// خيار أيقونة لشاشة الآيفون الرئيسية. [nativeName] هو اسم
/// مجموعة الأيقونة البديلة في كتالوج الأصول
/// (`AppIconGold.appiconset` مثلًا) كما هو معلَن في Info.plist
/// وإعدادات البناء؛ null = الأيقونة الأصلية الأساسية.
class AppIconOption {
  const AppIconOption({
    required this.nativeName,
    required this.label,
    required this.asset,
  });

  final String? nativeName;
  final String label;
  final String asset;
}

/// الأيقونات المعروضة في الإعدادات: الأصلية + أربع بدائل
/// مولّدة من نفس رسم الأيقونة الأصلية بألوان مختلفة.
const List<AppIconOption> appIconOptions = <AppIconOption>[
  AppIconOption(
    nativeName: null,
    label: 'الأصلية',
    asset: 'assets/icon/icon.png',
  ),
  AppIconOption(
    nativeName: 'AppIconGold',
    label: 'ذهبية',
    asset: 'assets/icon/icon-gold.png',
  ),
  AppIconOption(
    nativeName: 'AppIconEmerald',
    label: 'زمردية',
    asset: 'assets/icon/icon-emerald.png',
  ),
  AppIconOption(
    nativeName: 'AppIconNight',
    label: 'ليلية',
    asset: 'assets/icon/icon-night.png',
  ),
  AppIconOption(
    nativeName: 'AppIconSand',
    label: 'رملية',
    asset: 'assets/icon/icon-sand.png',
  ),
];

/// خطأ تغيير أيقونة التطبيق، برسالة عربية جاهزة للعرض.
class AppIconException implements Exception {
  const AppIconException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// تغيير أيقونة الشاشة الرئيسية عبر قناة iOS الأصلية
/// (`UIApplication.setAlternateIconName` في AppDelegate)، مع
/// حفظ الاختيار في SharedPreferences بالمفتاح `app_icon_name`
/// (غياب المفتاح = الأيقونة الأصلية). النظام نفسه يحتفظ
/// بالاختيار أيضًا؛ الحفظ هنا لعرض الاختيار فورًا في
/// الإعدادات ولو تعذّرت قراءته من النظام.
class AppIconStore {
  static const String prefsKey = 'app_icon_name';
  static const MethodChannel channel = MethodChannel('mushaf/app_icon');

  static bool isKnownName(String? name) =>
      appIconOptions.any((option) => option.nativeName == name);

  /// الاختيار المحفوظ محليًا (null = الأصلية أو لا اختيار).
  static Future<String?> savedName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(prefsKey);
    return isKnownName(name) ? name : null;
  }

  /// الأيقونة الحالية من النظام نفسه إن أمكنت قراءتها، وإلا
  /// الاختيار المحفوظ (منصة غير iOS/اختبارات بلا قناة أصلية).
  static Future<String?> currentName() async {
    try {
      final name = await channel.invokeMethod<String>('getAlternateIconName');
      return isKnownName(name) ? name : null;
    } on MissingPluginException {
      return savedName();
    } on PlatformException {
      return savedName();
    }
  }

  /// يبدّل الأيقونة فعليًا ثم يحفظ الاختيار بعد نجاح التبديل
  /// فقط، حتى لا يعرض الإعدادات اختيارًا لم يطبّقه النظام.
  /// يرمي [AppIconException] برسالة عربية عند أي فشل.
  static Future<void> setIcon(String? nativeName) async {
    if (!isKnownName(nativeName)) {
      throw const AppIconException('الأيقونة المطلوبة غير موجودة.');
    }
    try {
      await channel.invokeMethod<void>(
        'setAlternateIconName',
        <String, Object?>{'name': nativeName},
      );
    } on MissingPluginException {
      throw const AppIconException(
        'تغيير أيقونة التطبيق متاح على الآيفون فقط.',
      );
    } on PlatformException catch (e) {
      throw AppIconException(
        e.code == 'unsupported'
            ? 'هذا الجهاز لا يدعم تغيير أيقونة التطبيق.'
            : 'تعذّر تغيير أيقونة التطبيق، حاول مرة أخرى.',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    if (nativeName == null) {
      await prefs.remove(prefsKey);
    } else {
      await prefs.setString(prefsKey, nativeName);
    }
  }
}

/// مفتاح إعدادات بنقطة (thumb) ظاهرة بوضوح في الحالتين:
/// مفتوحًا نقطة فاتحة/غامقة متباينة مع مسار أخضر، ومغلقًا
/// نقطة بيضاء على مسار رمادي متوسط بحدّ أوضح — لا نقطة بلون
/// المسار نفسه كما كان (`activeThumbColor` أخضر على مسار
/// أخضر فتختفي النقطة). علامة ✓/✕ داخل النقطة تزيد وضوحها.
class VisibleSwitchListTile extends StatelessWidget {
  const VisibleSwitchListTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Widget title;
  final Widget subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final activeTrack = scheme.primary;
    // نهاري: أبيض على الأخضر الغامق. ليلي: غامق على الأخضر
    // المزرقّ الفاتح — تباين واضح في الحالتين.
    final activeThumb = dark ? const Color(0xFF06231B) : Colors.white;
    final inactiveTrack =
        dark ? const Color(0xFF4A4A52) : const Color(0xFF7A8288);
    const inactiveThumb = Colors.white;
    final inactiveOutline =
        dark ? const Color(0xFF8A8A94) : const Color(0xFF5F6368);
    return SwitchListTile(
      title: title,
      subtitle: subtitle,
      value: value,
      activeThumbColor: activeThumb,
      activeTrackColor: activeTrack,
      inactiveThumbColor: inactiveThumb,
      inactiveTrackColor: inactiveTrack,
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? activeTrack
            : inactiveOutline,
      ),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => Icon(
          states.contains(WidgetState.selected) ? Icons.check : Icons.close,
          size: 16,
          color: states.contains(WidgetState.selected)
              ? scheme.primary
              : inactiveOutline,
        ),
      ),
      onChanged: onChanged,
    );
  }
}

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

  // أيقونة الشاشة الرئيسية الحالية (null = الأصلية)، وحارس
  // أثناء تبديلها حتى لا تتداخل نقرتان.
  String? _appIconName;
  bool _changingAppIcon = false;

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
        });
      }
    });
    AppIconStore.currentName().then((name) {
      if (mounted) setState(() => _appIconName = name);
    });
  }

  Future<void> _setAppIcon(AppIconOption option) async {
    if (_changingAppIcon || option.nativeName == _appIconName) return;
    setState(() => _changingAppIcon = true);
    try {
      await AppIconStore.setIcon(option.nativeName);
      if (!mounted) return;
      setState(() => _appIconName = option.nativeName);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم تغيير أيقونة التطبيق إلى: ${option.label}')),
      );
    } on AppIconException catch (e) {
      if (!mounted) return;
      // يبقى الاختيار المعروض كما كان: لم يطبّق النظام شيئًا.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _changingAppIcon = false);
    }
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
                VisibleSwitchListTile(
                  title: const Text('الوضع الليلي'),
                  subtitle: const Text(
                    'رمادي غامق لواجهة التطبيق فقط؛ صفحات المصاحف والمتون تبقى كما هي دون أي تغيير.',
                  ),
                  value: _darkMode,
                  onChanged: (value) async {
                    setState(() => _darkMode = value);
                    await UiPrefsStore.setDarkMode(value);
                  },
                ),
                const Divider(height: 1),
                VisibleSwitchListTile(
                  title: const Text('الكلمات المفتاحية'),
                  subtitle: Text(
                    _keywordsShown
                        ? 'مفتوحة: تظهر الكلمات المفتاحية أسفل صفحة المصحف.'
                        : 'مغلقة: تُخفى الكلمات المفتاحية من أسفل صفحة المصحف.',
                  ),
                  value: _keywordsShown,
                  onChanged: (value) async {
                    setState(() => _keywordsShown = value);
                    await UiPrefsStore.setKeywordsShown(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('أيقونة التطبيق'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'اختر شكل أيقونة التطبيق على الشاشة الرئيسية للآيفون.',
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final option in appIconOptions)
                        _AppIconChoice(
                          option: option,
                          selected: option.nativeName == _appIconName,
                          enabled: !_changingAppIcon,
                          onTap: () => _setAppIcon(option),
                        ),
                    ],
                  ),
                  if (_changingAppIcon) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('تكبير نص المصحف'),
          Card(
            child: VisibleSwitchListTile(
              title: const Text('تكبير نص المصاحف'),
              subtitle: const Text(
                'يكبّر نص صفحات المصاحف الواحد والعشرين كلها مع بقاء إطار كل مصحف وصندوق ألوانه، لتسهيل القراءة. أوقفها للعودة للعرض العادي.',
              ),
              value: _enlarged,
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

/// اختيار واحد في منتقي أيقونة التطبيق: صورة الأيقونة
/// واسمها، وإطار وعلامة ✓ على المختارة حاليًا.
class _AppIconChoice extends StatelessWidget {
  const _AppIconChoice({
    required this.option,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final AppIconOption option;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'أيقونة ${option.label}',
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color:
                            selected ? scheme.primary : scheme.outlineVariant,
                        width: selected ? 3 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        option.asset,
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        cacheWidth: 180,
                      ),
                    ),
                  ),
                  if (selected)
                    PositionedDirectional(
                      top: -6,
                      end: -6,
                      child: CircleAvatar(
                        radius: 11,
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        child: const Icon(Icons.check, size: 14),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                option.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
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
