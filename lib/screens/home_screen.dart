// الشاشة الرئيسية للنسخة التجريبية: مفتاح سفلي منزلق
// (المصاحف/المتون) مع انتقال صفحات ناعم، قارئ واحد (نافع)
// يتوسع براوِيَيه بحركة متدرجة — قالون (الجزء الأول) قابل
// للقراءة وورش غير متاح في التجريبي — وقائمة المتون الثلاثة.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/trial_store.dart';
import '../ui/liquid_glass.dart';
import '../ui/premium.dart';
import 'reader_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _tabController = PageController();
  int _tabIndex = 0;
  bool _nafiExpanded = false;
  int? _lastPage;
  Map<int, int> _marks = const {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final last = await TrialStore.lastPage();
    final marks = await TrialStore.marks();
    if (!mounted) return;
    setState(() {
      _lastPage = last;
      _marks = marks;
    });
  }

  void _selectTab(int index) {
    if (index == _tabIndex) return;
    setState(() => _tabIndex = index);
    _tabController.animateToPage(
      index,
      duration: const Duration(milliseconds: 540),
      curve: premiumCurve,
    );
  }

  Future<void> _openReader(int page) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReaderScreen(initialPage: page),
      ),
    );
    await _reload();
  }

  Future<void> _openReaderCopy(QaloonSizeCopy copy) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ReaderScreen(initialPage: _lastPage ?? 1, sizeCopy: copy),
      ),
    );
    await _reload();
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      PremiumRoute<void>(builder: (_) => const SettingsScreen()),
    );
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: GlassAppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('رَتِّل'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.5)),
              ),
              child: Text(
                'تجريبي',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: theme.brightness == Brightness.dark
                      ? theme.colorScheme.primary
                      : Colors.white,
                ),
              ),
            ),
          ],
        ),
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'علامات الحفظ',
            icon: const Icon(Icons.bookmarks_outlined),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
          ),
        ],
      ),
      drawer: _buildBookmarksDrawer(context),
      body: PageView(
        controller: _tabController,
        onPageChanged: (index) {
          if (index != _tabIndex) {
            HapticFeedback.selectionClick();
            setState(() => _tabIndex = index);
          }
        },
        children: [
          _buildMushafTab(context),
          _buildMutunTab(context),
        ],
      ),
      // «أكمل القراءة» وحدها بلا رقم صفحة، بلون هادئ
      // فاخر: زمردي عميق نهارًا، وسطح عميق بلمسة لون
      // الثيم ونص بلونه ليلًا — لا نعناعي فاتح.
      floatingActionButton: _tabIndex == 0 && _lastPage != null
          ? FloatingActionButton.extended(
              onPressed: () => _openReader(_lastPage!),
              // بلون الثيم الليلي المختار نفسه ليلًا.
              backgroundColor: theme.brightness == Brightness.dark
                  ? theme.colorScheme.primary
                  : const Color(0xFF0B5C43),
              foregroundColor: theme.brightness == Brightness.dark
                  ? theme.colorScheme.onPrimary
                  : Colors.white,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: theme.brightness == Brightness.dark
                      ? Colors.white.withValues(alpha: 0.35)
                      : const Color(0xFF0B5C43).withValues(alpha: 0.55),
                ),
              ),
              icon: const Icon(Icons.play_arrow),
              label: const Text('أكمل القراءة'),
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      bottomNavigationBar: SafeArea(
        top: false,
        child: AnimatedPillSwitch(
          index: _tabIndex,
          onChanged: _selectTab,
          options: const [
            PillOption(icon: Icons.menu_book, label: 'المصاحف'),
            PillOption(icon: Icons.library_books, label: 'المتون'),
          ],
        ),
      ),
    );
  }

  Widget _buildBookmarksDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final content = SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('علامات الحفظ',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
                'أربع علامات عامة في قالون — الجزء الأول. انقر للانتقال، والمطوّل للحذف.'),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < TrialStore.markNames.length; i++)
            StaggerIn(
              index: i,
              child: ListTile(
                leading: Icon(
                  _marks[i] == null ? Icons.bookmark_border : Icons.bookmark,
                  // كل علامة بلونها: أصفر، أزرق، بني الورد،
                  // أحمر الإجازة المخفف.
                  color: const <Color>[
                    Color(0xFFF2C230),
                    Color(0xFF3D7BFF),
                    Color(0xFFB08968),
                    Color(0xFFAD5858),
                  ][i],
                ),
                title: Text(TrialStore.markNames[i]),
                subtitle: Text(_marks[i] == null
                    ? 'غير محفوظة'
                    : 'صفحة ${_marks[i]} — ${trialSurahForPage(_marks[i]!)}'),
                onTap: _marks[i] == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        _openReader(_marks[i]!);
                      },
                onLongPress: _marks[i] == null
                    ? null
                    : () async {
                        await TrialStore.deleteMark(i);
                        await _reload();
                      },
              ),
            ),
          const Spacer(),
          if (_marks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                onPressed: () async {
                  await TrialStore.deleteAllMarks();
                  await _reload();
                },
                icon: const Icon(Icons.delete_sweep_outlined),
                label: const Text('حذف كل العلامات'),
              ),
            ),
        ],
      ),
    );
    return Drawer(
      backgroundColor: dark ? Colors.transparent : null,
      elevation: dark ? 0 : null,
      // بلا زوايا مستديرة: استدارة الدرج مع حافة الزجاج
      // كانت تصنع خطًا معووجًا على طرفه.
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
      ),
      child: dark
          ? LiquidGlass(
              tint: theme.colorScheme.surface,
              accent: theme.colorScheme.primary,
              secondary: theme.colorScheme.secondary,
              radius: 0,
              opacity: 0.34,
              shadow: false,
              // الدرج ملتصق بأعلى الشاشة وأسفلها وجانب
              // فتحه: الحافة المضيئة على جانبه الداخلي
              // وحده فلا خطوط بيضاء عند أطراف الشاشة.
              rim: Directionality.of(context) == TextDirection.rtl
                  ? GlassRim.leftOnly
                  : GlassRim.rightOnly,
              child: content,
            )
          : content,
    );
  }

  Widget _buildMushafTab(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        StaggerIn(
          index: 0,
          child: GlassCard(
            color: theme.colorScheme.primary.withValues(alpha: 0.10),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.science_outlined, size: 30),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'نسخة تجريبية خفيفة لتجربة التفاعلات الجديدة: قارئ واحد (نافع) والجزء الأول من قالون فقط.',
                      style: TextStyle(fontSize: 15, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        StaggerIn(
          index: 1,
          child: GlassCard(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                PressScale(
                  pressedScale: 0.985,
                  onTap: () => setState(() => _nafiExpanded = !_nafiExpanded),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor:
                          theme.colorScheme.primary.withValues(alpha: 0.14),
                      child: Icon(Icons.person_outline,
                          color: theme.colorScheme.primary, size: 26),
                    ),
                    title: const Text('نافع المدني',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.bold)),
                    subtitle: const Text('روايتان: قالون وورش'),
                    trailing: RotatingChevron(expanded: _nafiExpanded),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 460),
                  curve: premiumCurve,
                  alignment: Alignment.topCenter,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 320),
                    opacity: _nafiExpanded ? 1 : 0,
                    child: _nafiExpanded
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              children: [
                                const Divider(height: 1),
                                const SizedBox(height: 12),
                                const Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    'قالون عن نافع — نسخ التكبير',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    'جرّب النسخ واختار التكبير اللي يعجبك',
                                    style: TextStyle(fontSize: 13),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                for (var c = 0;
                                    c < QaloonSizeCopy.values.length;
                                    c++) ...[
                                  StaggerIn(
                                    key: ValueKey(
                                        'qaloon-copy-${QaloonSizeCopy.values[c].name}'),
                                    index: c,
                                    child: _rawiCard(
                                      context,
                                      number: '${c + 1}',
                                      title: QaloonSizeCopy.values[c].label,
                                      subtitle:
                                          QaloonSizeCopy.values[c].description,
                                      enabled: true,
                                      onTap: () => _openReaderCopy(
                                          QaloonSizeCopy.values[c]),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                const SizedBox(height: 10),
                                StaggerIn(
                                  key: const ValueKey('warsh-row'),
                                  index: 1,
                                  child: _rawiCard(
                                    context,
                                    number: '٢',
                                    title: 'ورش عن نافع',
                                    subtitle: 'غير متاح في النسخة التجريبية',
                                    enabled: false,
                                    onTap: () {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'ورش غير متاح في التجريبي — التجربة على قالون (الجزء الأول) فقط، وورش كامل في الأساسية.'),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _rawiCard(
    BuildContext context, {
    required String number,
    required String title,
    required String subtitle,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: enabled
              ? theme.colorScheme.primary.withValues(alpha: 0.45)
              : theme.dividerColor,
          width: enabled ? 1.6 : 1,
        ),
        color: enabled
            ? theme.colorScheme.primary.withValues(alpha: 0.06)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: enabled
                ? theme.colorScheme.primary
                : theme.colorScheme.surfaceContainerHighest,
            foregroundColor:
                enabled ? theme.colorScheme.onPrimary : theme.disabledColor,
            child: Text(number,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: enabled ? null : theme.disabledColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle,
                    style:
                        TextStyle(color: enabled ? null : theme.disabledColor)),
              ],
            ),
          ),
          if (!enabled)
            Chip(
              label: const Text('تجريبي'),
              visualDensity: VisualDensity.compact,
              avatar: Icon(Icons.lock_outline,
                  size: 16, color: theme.disabledColor),
            )
          else
            const Icon(Icons.chevron_left),
        ],
      ),
    );
    return PressScale(
      pressedScale: enabled ? 0.97 : 0.99,
      onTap: onTap,
      child: Opacity(opacity: enabled ? 1 : 0.65, child: content),
    );
  }

  Widget _buildMutunTab(BuildContext context) {
    const mutun = <(String, String, String)>[
      (
        'متن الشاطبية',
        'حرز الأماني ووجه التهاني في القراءات السبع',
        'أبواب الأصول وفرش الحروف — المحتوى الكامل في الأساسية، وشرح الوافي مضمّن هنا لأبيات الشواهد.'
      ),
      (
        'متن المقدمة الجزرية',
        'المقدمة فيما على قارئ القرآن أن يعلمه',
        'أبواب المخارج والصفات والتجويد — المحتوى الكامل في الأساسية.'
      ),
      (
        'تحفة الأطفال',
        'تحفة الأطفال والغلمان في تجويد القرآن',
        'أحكام النون الساكنة والمدود — المحتوى الكامل في الأساسية.'
      ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        for (var i = 0; i < mutun.length; i++)
          StaggerIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PressScale(
                onTap: () => Navigator.of(context).push(
                  PremiumRoute<void>(
                    builder: (_) => MatnDetailScreen(
                      title: mutun[i].$1,
                      subtitle: mutun[i].$2,
                      note: mutun[i].$3,
                    ),
                  ),
                ),
                child: GlassCard(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    leading: CircleAvatar(
                      radius: 24,
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.14),
                      child: Icon(Icons.library_books_outlined,
                          color: Theme.of(context).colorScheme.primary),
                    ),
                    title: Text(mutun[i].$1,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    subtitle: Text(mutun[i].$2),
                    trailing: const Icon(Icons.chevron_left),
                  ),
                ),
              ),
            ),
          ),
        const GlassCard(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'المتون في التجريبي للتنقل وتجربة التفاعل فقط؛ صفحاتها وشروحها وصوتها كاملة في النسخة الأساسية.',
              style: TextStyle(height: 1.7),
            ),
          ),
        ),
      ],
    );
  }
}

/// صفحة قالون: ابدأ/أكمل وفهرس سور الجزء الأول.
class QaloonDetailScreen extends StatefulWidget {
  const QaloonDetailScreen({super.key});

  @override
  State<QaloonDetailScreen> createState() => _QaloonDetailScreenState();
}

class _QaloonDetailScreenState extends State<QaloonDetailScreen> {
  int? _lastPage;

  @override
  void initState() {
    super.initState();
    TrialStore.lastPage().then((page) {
      if (mounted) setState(() => _lastPage = page);
    });
  }

  Future<void> _open(int page) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReaderScreen(initialPage: page)),
    );
    final last = await TrialStore.lastPage();
    if (mounted) setState(() => _lastPage = last);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('قالون عن نافع')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          StaggerIn(
            index: 0,
            child: GlassCard(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.menu_book,
                        size: 52, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 12),
                    const Text('مصحف قالون عن نافع',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('القارئ: نافع المدني — الجزء الأول (21 صفحة)',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _open(1),
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('ابدأ من الأول'),
                          ),
                        ),
                        if (_lastPage != null) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _open(_lastPage!),
                              icon: const Icon(Icons.history),
                              label: Text('أكمل من صفحة $_lastPage'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('فهرس الجزء الأول',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          for (final (index, surah, page) in const [
            (0, 'الفاتحة', 1),
            (1, 'البقرة', 2),
          ])
            StaggerIn(
              index: index + 1,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PressScale(
                  onTap: () => _open(page),
                  child: GlassCard(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${index + 1}')),
                      title: Text('سورة $surah',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('تبدأ من صفحة $page'),
                      trailing: const Icon(Icons.chevron_left),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// صفحة متن في التجريبي: تعريف وتنبيه أن المحتوى في الأساسية.
class MatnDetailScreen extends StatelessWidget {
  const MatnDetailScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.note,
  });

  final String title;
  final String subtitle;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GlassAppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          StaggerIn(
            index: 0,
            child: GlassCard(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(Icons.library_books_outlined,
                        size: 52, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(height: 12),
                    Text(title,
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 6),
                    Text(subtitle, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    Text(note,
                        textAlign: TextAlign.center,
                        style: const TextStyle(height: 1.8)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
