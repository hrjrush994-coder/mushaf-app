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

/// عنوان قسم ثابت (Sticky) فوق مجموعته أثناء التمرير.
class _SectionHeaderDelegate extends SliverPersistentHeaderDelegate {
  _SectionHeaderDelegate(this.title);

  final String title;

  @override
  double get minExtent => 38;

  @override
  double get maxExtent => 38;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      // ليلي: رمادي غامق أفتح قليلًا من الخلفية؛ نهاري: الأخضر.
      color: dark ? const Color(0xFF232329) : const Color(0xFF0B6B4F),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_SectionHeaderDelegate old) => title != old.title;
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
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

  /// آخر موضع قُرئ في التطبيق كله (لزرار "أكمل القراءة").
  Bookmark? _lastOpened;

  /// نص تحذير انتهاء الشهادة (null = لا تحذير).
  String? _certWarning;
  bool _certDismissed = false;

  /// ألوان الواجهة بحسب الثيم (الليلي رمادي غامق، والنهاري
  /// كما كان) — تخصّ واجهة التطبيق فقط لا الصفحات.
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardColor => _dark ? const Color(0xFF26262C) : Colors.white;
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
    final lastOpened = await BookmarkStore.lastOpened();
    if (mounted) {
      setState(() {
        _lastPages = lastPages;
        _mark1 = mark1;
        _mark2 = mark2;
        _wird = wird;
        _ijazah = ijazah;
        _pins = pins;
        _lastOpened = lastOpened;
      });
      // حدّث بيانات الودجت بعد كل تحميل للحالة.
      WidgetSync.sync();
      // سخّن مستندات آخر كتاب والورد والإجازة في الخلفية حتى
      // يكون فتحها فوريًا بلا انتظار تحميل.
      for (final bookmark in [lastOpened, wird, ijazah]) {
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
  /// والسيرة الذاتية. تثبيت الإمام يثبّت روايتيه معًا (أو يلغي
  /// تثبيتهما إن كانتا مثبّتتين).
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

  /// تثبيت روايتي إمام معًا أو إلغاء تثبيتهما.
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
                ? 'تم إلغاء تثبيت روايتي ${group.name}'
                : 'تم تثبيت روايتي ${group.name} في أعلى القائمة',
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
    final green = _dark ? const Color(0xFF35B79A) : const Color(0xFF0B6B4F);
    final teal = _dark ? const Color(0xFF4CC9B0) : const Color(0xFF00897B);

    return Scaffold(
      // العنوان في الشريط العلوي (مكان التبويبين القديم)،
      // والتبويبان (المصاحف / المتون) في شريط سفلي أسفل
      // الصفحة تمامًا حتى يسهل الوصول إليهما بالإبهام.
      // زرار الإعدادات في الشريط العلوي.
      appBar: AppBar(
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
      floatingActionButton: _lastOpened == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openBookmark(_lastOpened!),
              backgroundColor: green,
              foregroundColor: _dark ? const Color(0xFF0B1F1A) : Colors.white,
              icon: const Icon(Icons.play_arrow),
              label: const Text(
                'أكمل القراءة',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      bottomNavigationBar: AnimatedBuilder(
        animation: _tabController,
        builder: (context, _) {
          return BottomNavigationBar(
            currentIndex: _tabController.index,
            onTap: (index) => _tabController.animateTo(index),
            selectedItemColor: teal,
            unselectedItemColor: _muted,
            backgroundColor: _dark ? const Color(0xFF1E1E22) : Colors.white,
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
          // Header banner: سطر العدد + صفوف إشارات الحفظ الأربع.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            decoration: BoxDecoration(
              // ليلي: أخضر رمادي غامق هادئ بدل الأخضر الصريح.
              color: _dark ? const Color(0xFF1C2B26) : green,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                const Text(
                  '21 مصحفًا بروايات القراءات العشر • 3 متون',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 6),
                ..._bookmarkChipRows(),
              ],
            ),
          ),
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

  String _bookmarkDetail(Bookmark bookmark) {
    final book = findBook(bookmark.bookId);
    final name = book?.title ?? '';
    return '$name • صفحة ${bookmark.page}';
  }

  /// صفوف إشارات الحفظ في البانر: صفّان كحد أقصى، كل صف
  /// إشارتان؛ كل إشارة بلونها المميّز (علامة 1 أصفر، علامة 2
  /// أزرق، الورد بني، الإجازة أحمر هادئ).
  List<Widget> _bookmarkChipRows() {
    final items = <({BookmarkKind kind, Bookmark bookmark, IconData icon})>[
      if (_mark1 != null)
        (kind: BookmarkKind.mark1, bookmark: _mark1!, icon: Icons.bookmark),
      if (_mark2 != null)
        (kind: BookmarkKind.mark2, bookmark: _mark2!, icon: Icons.bookmark),
      if (_wird != null)
        (kind: BookmarkKind.wird, bookmark: _wird!, icon: Icons.bookmark),
      if (_ijazah != null)
        (kind: BookmarkKind.ijazah, bookmark: _ijazah!, icon: Icons.school),
    ];
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      final pair = items.sublist(i, (i + 2).clamp(0, items.length));
      rows.add(
        Row(
          children: [
            for (var j = 0; j < pair.length; j++) ...[
              if (j > 0) const SizedBox(width: 8),
              Expanded(
                child: _bookmarkChip(
                  icon: pair[j].icon,
                  label: pair[j].kind.label,
                  detail: _bookmarkDetail(pair[j].bookmark),
                  color: Color(pair[j].kind.colorValue),
                  onTap: () => _openBookmark(pair[j].bookmark),
                ),
              ),
            ],
          ],
        ),
      );
      if (i + 2 < items.length) rows.add(const SizedBox(height: 8));
    }
    return rows;
  }

  Widget _bookmarkChip({
    required IconData icon,
    required String label,
    required String detail,
    required Color color,
    required VoidCallback onTap,
  }) {
    // لون النص/الأيقونة حسب سطوع لون الإشارة: الأصفر الفاتح
    // يأخذ نصًا غامقًا، والألوان الغامقة تأخذ نصًا أبيض.
    final onColor =
        color.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: onColor, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: onColor,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      fontSize: 12,
                      color: onColor,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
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
          subtitle: const Text('روايتان'),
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

  /// صف رواية واحدة في القائمة (مع رقمها الأصلي 1–21).
  Widget _mushafTile(Book book) {
    final lastPage = _lastPages[book.id];
    final pinned = _pins.contains(book.id);
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor:
                _dark ? const Color(0xFF2A3B35) : const Color(0xFF0B6B4F),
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
              fillColor: _cardColor,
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
      slivers.add(
        SliverPersistentHeader(
          pinned: true,
          delegate: _SectionHeaderDelegate('المثبّتة'),
        ),
      );
      slivers.add(
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => _mushafTile(pinnedBooks[index]),
            childCount: pinnedBooks.length,
          ),
        ),
      );
    }

    // الأئمة العشرة فقط: الضغطة على اسم الإمام تُظهر روايتيه
    // تحته في نفس الواجهة (شريط منسدل)، بلا تنقّل لصفحة تانية.
    for (final group in imamGroups) {
      slivers.add(SliverToBoxAdapter(child: _imamRow(group)));
      if (_expandedGroups.contains(group.name)) {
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
                  color: _dark ? const Color(0xFF3A3A42) : Colors.black12,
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
                          ? const Color(0xFF3A3A42)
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
