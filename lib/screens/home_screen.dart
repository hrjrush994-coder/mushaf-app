import 'package:flutter/material.dart';

import '../data/bios.dart';
import '../data/bookmarks.dart';
import '../data/books.dart';
import '../data/cert_expiry.dart';
import '../data/widget_sync.dart';
import 'biography_screen.dart';
import 'matn_screen.dart';
import 'mushaf_detail_screen.dart';
import 'mutun_search_screen.dart';
import 'reader_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  /// آخر صفحة لكل كتاب (بحسب معرّفه).
  Map<String, int> _lastPages = {};
  Bookmark? _mark1;
  Bookmark? _mark2;
  Bookmark? _wird;
  Bookmark? _ijazah;

  /// معرّفات الروايات المثبّتة بالترتيب الذي ثُبّتت به.
  List<String> _pins = [];

  /// أسماء الأئمة الموسَّعة حاليًا في قائمة المصاحف (الروايتان
  /// تظهران تحت اسم الإمام في نفس الواجهة، بلا تنقّل).
  final Set<String> _expandedGroups = <String>{};

  /// آخر موضع في كل قسم (لزرار "أكمل القراءة" الخاص
  /// بالقسم المعروض: المصاحف/المتون).
  Bookmark? _lastMushaf;
  Bookmark? _lastMatn;

  /// نص تحذير انتهاء الشهادة (null = لا تحذير).
  String? _certWarning;
  bool _certDismissed = false;

  /// ألوان الواجهة بحسب الثيم (الليلي رمادي غامق، والنهاري
  /// كما كان) — تخصّ واجهة التطبيق فقط لا الصفحات.
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardColor => _dark
      ? Theme.of(context).colorScheme.surfaceContainerHighest
      : Colors.white;
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;
  Color get _primary => Theme.of(context).colorScheme.primary;
  Color get _secondary => Theme.of(context).colorScheme.secondary;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _reload();
    _checkCert();
  }

  Future<void> _reload() async {
    final lastPages = <String, int>{};
    for (final book in allBooks) {
      final page = await BookmarkStore.lastPage(book.id);
      // صفحة محفوظة من إصدار سابق قد تقع خارج نطاق الكتاب
      // الحالي (مثلًا صفحة الملحق 12 للجزرية) فتُقصّ إلى النطاق.
      if (page != null && book.clampPage(page) > book.startPage) {
        lastPages[book.id] = book.clampPage(page);
      }
    }
    final mark1 = await BookmarkStore.get(BookmarkKind.mark1);
    final mark2 = await BookmarkStore.get(BookmarkKind.mark2);
    final wird = await BookmarkStore.wird();
    final ijazah = await BookmarkStore.ijazah();
    final pins = await BookmarkStore.pinnedBookIds();
    final lastMushaf = await BookmarkStore.lastMushaf();
    final lastMatn = await BookmarkStore.lastMatn();
    if (mounted) {
      setState(() {
        _lastPages = lastPages;
        _mark1 = mark1;
        _mark2 = mark2;
        _wird = wird;
        _ijazah = ijazah;
        _pins = pins;
        _lastMushaf = lastMushaf;
        _lastMatn = lastMatn;
      });
      // حدّث بيانات الودجت بعد كل تحميل للحالة.
      WidgetSync.sync();
      // سخّن مستندات آخر كتاب والورد والإجازة في الخلفية حتى
      // يكون فتحها فوريًا بلا انتظار تحميل.
      for (final bookmark in [lastMushaf, lastMatn, wird, ijazah]) {
        final book = bookmark == null ? null : findBook(bookmark.bookId);
        if (book != null) ReaderScreen.warmUp(book);
      }
    }
  }

  /// يفحص تاريخ انتهاء شهادة التوقيع مرة عند فتح التطبيق، ويُظهر
  /// تحذيرًا إن بقي يومان أو أقل. يفشل بصمت إن غاب الملف (محاكي).
  Future<void> _checkCert() async {
    final expiry = await CertExpiry.fetchExpiry();
    if (expiry == null || !mounted) return;
    if (!CertExpiry.shouldWarn(expiry, DateTime.now())) return;
    final days = CertExpiry.daysLeft(expiry, DateTime.now());
    final text = days <= 0
        ? 'شهادة التطبيق منتهية أو تنتهي اليوم — افتح AltStore وحدّثها فورًا حتى لا يتوقف التطبيق.'
        : days == 1
            ? 'شهادة التطبيق تنتهي غدًا — افتح AltStore وحدّثها قبل أن يتوقف التطبيق.'
            : 'شهادة التطبيق تنتهي خلال يومين — افتح AltStore وحدّثها قبل أن يتوقف التطبيق.';
    if (mounted) {
      setState(() => _certWarning = text);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Book> get _filteredMushafs {
    final q = _query.trim();
    if (q.isEmpty) return mushafs;
    return mushafs.where((b) {
      return b.title.contains(q) || b.subtitle.contains(q);
    }).toList();
  }

  void _openBook(Book book, int page, {String? title}) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) =>
                ReaderScreen(book: book, initialPage: page, title: title),
          ),
        )
        .then((_) => _reload());
  }

  void _openBookmark(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    if (book == null) return;
    _openBook(book, bookmark.page);
  }

  void _openMushafDetail(Book book) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (_) => MushafDetailScreen(book: book)),
        )
        .then((_) => _reload());
  }

  void _openMatn(Book book) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => MatnScreen(book: book)))
        .then((_) => _reload());
  }

  /// ضغطة مطوّلة على رواية: تثبيتها في الأعلى أو إلغاء تثبيتها.
  Future<void> _togglePin(Book book) async {
    final pinned = await BookmarkStore.togglePin(book.id);
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pinned
                ? 'تم تثبيت ${book.title} في أعلى القائمة'
                : 'تم إلغاء تثبيت ${book.title}',
          ),
        ),
      );
    }
  }

  void _openSettings() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => const SettingsScreen(),
          ),
        )
        .then((_) => _reload());
  }

  /// ضغطة مطوّلة على إمام أو رواية: قائمة بخيارين فقط — التثبيت
  /// والسيرة الذاتية. تثبيت الإمام يثبّت مصاحفه كلها معًا (أو
  /// يلغي تثبيتها إن كانت كلها مثبّتة).
  void _showLongPressMenu({
    required String bioId,
    Book? book,
    ImamGroup? group,
  }) {
    final isPinned = book != null
        ? _pins.contains(book.id)
        : group != null && group.books.every((b) => _pins.contains(b.id));
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.push_pin,
                  color: _secondary,
                ),
                title: Text(isPinned ? 'إلغاء التثبيت' : 'التثبيت'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (book != null) {
                    _togglePin(book);
                  } else if (group != null) {
                    _togglePinGroup(group);
                  }
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.person,
                  color: _primary,
                ),
                title: const Text('السيرة الذاتية'),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openBiography(bioId);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// تثبيت مصاحف إمام كلها معًا أو إلغاء تثبيتها.
  Future<void> _togglePinGroup(ImamGroup group) async {
    final allPinned = group.books.every((b) => _pins.contains(b.id));
    for (final book in group.books) {
      if (_pins.contains(book.id) == allPinned) {
        await BookmarkStore.togglePin(book.id);
      }
    }
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            allPinned
                ? 'تم إلغاء تثبيت مصاحف ${group.name}'
                : 'تم تثبيت مصاحف ${group.name} في أعلى القائمة',
          ),
        ),
      );
    }
  }

  /// يفتح شاشة السيرة الذاتية لشخص بمعرّفه (اسم إمام أو راوٍ).
  Future<void> _openBiography(String bioId) async {
    final bio = await loadBio(bioId);
    if (bio == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => BiographyScreen(bio: bio)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final green =
        _dark ? Theme.of(context).colorScheme.primary : const Color(0xFF0B6B4F);
    final teal = _dark
        ? Theme.of(context).colorScheme.secondary
        : const Color(0xFF00897B);

    return Scaffold(
      key: _scaffoldKey,
      // درج علامات الحفظ من اليمين (start في RTL): يفتح
      // بأيقونة القائمة أو بالسحب من الطرف الأيمن، ويُغلق
      // بالسحب نحو اليمين أو الضغط خارجه.
      drawer: _bookmarksDrawer(),
      drawerEnableOpenDragGesture: true,
      // العنوان في الشريط العلوي (مكان التبويبين القديم)،
      // والتبويبان (المصاحف / المتون) في شريط سفلي أسفل
      // الصفحة تمامًا حتى يسهل الوصول إليهما بالإبهام.
      // زرار الإعدادات في الشريط العلوي.
      appBar: AppBar(
        leading: IconButton(
          // ثلاث شرطات وثلاث نقط على اليمين كالصورة المطلوبة:
          // قلب أيقونة القائمة أفقيًا يجعل النقط يمينًا.
          icon: Transform.scale(
            scaleX: -1,
            child: const Icon(Icons.format_list_bulleted),
          ),
          tooltip: 'علامات الحفظ',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(
          'مصاحف القراءات العشر',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'الإعدادات',
            onPressed: _openSettings,
          ),
        ],
      ),
      // زرار «أكمل القراءة» على اليمين دائمًا (طلب يوسف
      // 2026-12-12): في الاتجاه العربي startFloat = يمين.
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      // الزرار خاص بالقسم المعروض: في المصاحف يفتح آخر
      // مصحف، وفي المتون يفتح آخر متن (طلب يوسف 2026-12-20).
      floatingActionButton: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) {
          final target = _tabController.index == 0 ? _lastMushaf : _lastMatn;
          if (target == null) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: () => _openBookmark(target),
            backgroundColor: green,
            // أبيض دائمًا: خلفية السقالة شفافة منذ v2.14
            // (النجوم خلف المحتوى) فلا تصلح لونًا أماميًا.
            foregroundColor: Colors.white,
            icon: const Icon(Icons.play_arrow),
            label: const Text(
              'أكمل القراءة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          );
        },
      ),
      bottomNavigationBar: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) {
          return BottomNavigationBar(
            currentIndex: _tabController.index,
            onTap: (index) => _tabController.animateTo(index),
            selectedItemColor: teal,
            unselectedItemColor: _muted,
            backgroundColor:
                _dark ? Theme.of(context).colorScheme.surface : Colors.white,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.menu_book),
                label: 'المصاحف',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.library_books),
                label: 'المتون',
              ),
            ],
          );
        },
      ),
      body: Column(
        children: [
          // تحذير انتهاء شهادة AltStore (يظهر قبل الانتهاء بيومين).
          if (_certWarning != null && !_certDismissed)
            Container(
              width: double.infinity,
              color: const Color(0xFFB3261E),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _certWarning!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    tooltip: 'إخفاء التحذير',
                    onPressed: () => setState(() => _certDismissed = true),
                  ),
                ],
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildMushafList(),
                _buildMatnList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmDeleteBookmark(String title, String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteBookmark(BookmarkKind kind) async {
    final confirmed = await _confirmDeleteBookmark(
      'حذف ${kind.label}؟',
      'هتتمسح العلامة دي بس، وباقي العلامات زي ما هي.',
    );
    if (!confirmed) return;
    await BookmarkStore.clear(kind);
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم حذف ${kind.label}')),
      );
    }
  }

  Future<void> _deleteAllBookmarks() async {
    final confirmed = await _confirmDeleteBookmark(
      'حذف الأربع علامات؟',
      'علامة 1 وعلامة 2 والورد والإجازة هيتمسحوا كلهم.',
    );
    if (!confirmed) return;
    await BookmarkStore.clearAll();
    await _reload();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف الأربع علامات')),
      );
    }
  }

  String _bookmarkDetail(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    final name = book?.title ?? '';
    return '$name • صفحة ${bookmark.page}';
  }

  /// درج علامات الحفظ من اليمين: العلامات الأربع دائمًا
  /// (علامة 1، علامة 2، الورد، الإجازة) بألوانها، مع
  /// المصحف والصفحة؛ الضغطة تذهب إليها. غير المحفوظة
  /// تظهر باهتة بلا ضغطة.
  Widget _bookmarksDrawer() {
    final items = <({BookmarkKind kind, Bookmark? bookmark, IconData icon})>[
      (kind: BookmarkKind.mark1, bookmark: _mark1, icon: Icons.bookmark),
      (kind: BookmarkKind.mark2, bookmark: _mark2, icon: Icons.bookmark),
      (kind: BookmarkKind.wird, bookmark: _wird, icon: Icons.bookmark),
      (kind: BookmarkKind.ijazah, bookmark: _ijazah, icon: Icons.school),
    ];
    return Drawer(
      backgroundColor:
          _dark ? Theme.of(context).colorScheme.surface : Colors.white,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              color: _dark
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : const Color(0xFF0B6B4F),
              child: Text(
                'علامات الحفظ',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _dark
                      ? Theme.of(context).colorScheme.primary
                      : Colors.white,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                'اضغط مطوّلًا على أي علامة لحذفها',
                style: TextStyle(fontSize: 13),
              ),
            ),
            for (final item in items)
              _bookmarkDrawerTile(
                icon: item.icon,
                label: item.kind.label,
                detail: item.bookmark == null
                    ? 'غير محفوظة بعد'
                    : _bookmarkDetail(item.bookmark!),
                color: Color(item.kind.colorValue),
                onTap: item.bookmark == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        _openBookmark(item.bookmark!);
                      },
                onLongPress: item.bookmark == null
                    ? null
                    : () => _deleteBookmark(item.kind),
              ),
            if (items.any((item) => item.bookmark != null)) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: OutlinedButton.icon(
                  onPressed: _deleteAllBookmarks,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('حذف الأربع علامات'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bookmarkDrawerTile({
    required IconData icon,
    required String label,
    required String detail,
    required Color color,
    required VoidCallback? onTap,
    VoidCallback? onLongPress,
  }) {
    final enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: _dark
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : const Color(0xFFF2F7F4),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _dark
                  ? Theme.of(context).colorScheme.outline
                  : Colors.black12,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor:
                    enabled ? color : color.withValues(alpha: 0.35),
                foregroundColor: color.computeLuminance() > 0.5
                    ? Colors.black87
                    : Colors.white,
                child: Icon(icon, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: enabled ? null : _muted,
                      ),
                    ),
                    Text(
                      detail,
                      style: TextStyle(fontSize: 13, color: _muted),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (enabled) Icon(Icons.chevron_left, color: _secondary),
            ],
          ),
        ),
      ),
    );
  }

  /// صف إمام واحد: اسمه فقط؛ الضغطة توسّع روايتيه تحته أو تطويهما.
  Widget _imamRow(ImamGroup group) {
    final expanded = _expandedGroups.contains(group.name);
    return Column(
      children: [
        ListTile(
          title: Text(
            group.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            group.sections.isNotEmpty
                ? 'روايتان بمذهبين'
                : group.bookIds.length == 2
                    ? 'روايتان'
                    : '${group.bookIds.length} مصاحف',
          ),
          trailing: Icon(
            expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
            color: _secondary,
          ),
          onTap: () {
            setState(() {
              if (expanded) {
                _expandedGroups.remove(group.name);
              } else {
                _expandedGroups.add(group.name);
              }
            });
          },
          onLongPress: () =>
              _showLongPressMenu(bioId: group.name, group: group),
        ),
        const Divider(height: 1),
      ],
    );
  }

  /// عنوان قسم فرعي داخل مجموعة إمام (مذهبا حمزة).
  Widget _sectionHeading(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 20, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: _secondary,
        ),
      ),
    );
  }

  /// صف رواية واحدة في القائمة (مع رقمها في القائمة).
  Widget _mushafTile(Book book) {
    final lastPage = _lastPages[book.id];
    final pinned = _pins.contains(book.id);
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor: _dark
                ? Theme.of(context).colorScheme.surfaceContainerHighest
                : const Color(0xFF0B6B4F),
            foregroundColor: Colors.white,
            child: Text('${mushafs.indexOf(book) + 1}'),
          ),
          title: Text(
            book.title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            lastPage != null
                ? '${book.subtitle} • متابعة من صفحة $lastPage'
                : book.subtitle,
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pinned) Icon(Icons.push_pin, color: _secondary),
              Icon(
                Icons.chevron_left,
                color: _secondary,
              ),
            ],
          ),
          onTap: () => _openMushafDetail(book),
          onLongPress: () => _showLongPressMenu(
            bioId: rawiBioIdForBook[book.id]!,
            book: book,
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }

  Widget _buildMushafList() {
    final searching = _query.trim().isNotEmpty;
    final filtered = _filteredMushafs;

    final List<Widget> slivers = <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchController,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: 'ابحث عن رواية...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
      ),
    ];

    if (searching) {
      // أثناء البحث: قائمة مسطّحة بالنتائج المطابقة فقط.
      slivers.add(
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _mushafTile(filtered[index]),
            childCount: filtered.length,
          ),
        ),
      );
      return CustomScrollView(slivers: slivers);
    }

    // الروايات المثبّتة أولًا.
    final pinnedBooks = _pins
        .map((id) => findBook(id))
        .whereType<Book>()
        .where((b) => b.isMushaf)
        .toList();
    if (pinnedBooks.isNotEmpty) {
      // المثبّتة في كارت لوحده (كحلي أفتح وحد دهبي) مفصول بمسافة
      // وخط فاصل عن قائمة القراءات اللي تحته، عشان ما تبانش لازقة فيها.
      final gold = _dark
          ? Theme.of(context).colorScheme.primary
          : const Color(0xFFB8860B);
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Container(
              decoration: BoxDecoration(
                color: _dark
                    ? Theme.of(context).colorScheme.surfaceContainerHighest
                    : const Color(0xFFF7F3E8),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: gold, width: 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Row(
                        children: [
                          Icon(Icons.push_pin, color: gold, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'المثبّتة',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: gold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final book in pinnedBooks) _mushafTile(book),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 18, 12, 6),
            child: Divider(height: 1, thickness: 1),
          ),
        ),
      );
    }

    // الأئمة العشرة فقط: الضغطة على اسم الإمام تُظهر روايتيه
    // تحته في نفس الواجهة (شريط منسدل)، بلا تنقّل لصفحة تانية.
    for (final group in imamGroups) {
      slivers.add(SliverToBoxAdapter(child: _imamRow(group)));
      if (_expandedGroups.contains(group.name)) {
        if (group.sections.isEmpty) {
          final books = group.books;
          slivers.add(
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: _mushafTile(books[index]),
                ),
                childCount: books.length,
              ),
            ),
          );
        } else {
          // أقسام بعناوين داخل المجموعة (حمزة: مذهب أبي
          // الفتح فارس ثم مذهب أبي الحسن طاهر بن غلبون،
          // وتحت كل عنوان خلف وخلاد).
          for (final section in group.sections) {
            slivers.add(
              SliverToBoxAdapter(child: _sectionHeading(section.title)),
            );
            final books = section.books;
            slivers.add(
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: _mushafTile(books[index]),
                  ),
                  childCount: books.length,
                ),
              ),
            );
          }
        }
      }
    }

    // ورش عن نافع من طريق الأصبهاني: وحده في آخر القائمة.
    final asbahani = findBook(asbahaniId);
    if (asbahani != null) {
      slivers.add(
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _mushafTile(asbahani),
            childCount: 1,
          ),
        ),
      );
    }

    return CustomScrollView(slivers: slivers);
  }

  void _openMutunSearch() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MutunSearchScreen()),
    );
  }

  Widget _buildMatnList() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: InkWell(
            onTap: _openMutunSearch,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _dark
                      ? Theme.of(context).colorScheme.outline
                      : Colors.black12,
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.search, color: _muted),
                  const SizedBox(width: 8),
                  Text(
                    'ابحث في المتون...',
                    style: TextStyle(fontSize: 16, color: _muted),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: mutun.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final book = mutun[index];
              final lastPage = _lastPages[book.id];
              return InkWell(
                onTap: () => _openMatn(book),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _dark
                          ? Theme.of(context).colorScheme.outline
                          : const Color(0xFF00897B),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_stories,
                        color: _primary,
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.title,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: _primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              book.subtitle,
                              style: TextStyle(
                                fontSize: 13,
                                color: _muted,
                              ),
                            ),
                            if (lastPage != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'متابعة من صفحة $lastPage',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: _primary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'فهرس الأبواب: ${book.chapters.length} بابًا',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_left, color: _secondary),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
