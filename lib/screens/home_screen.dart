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
    return Container(
      color: const Color(0xFF0B6B4F),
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
    final wird = await BookmarkStore.wird();
    final ijazah = await BookmarkStore.ijazah();
    final pins = await BookmarkStore.pinnedBookIds();
    final lastOpened = await BookmarkStore.lastOpened();
    if (mounted) {
      setState(() {
        _lastPages = lastPages;
        _wird = wird;
        _ijazah = ijazah;
        _pins = pins;
        _lastOpened = lastOpened;
      });
      // حدّث بيانات الودجت بعد كل تحميل للحالة.
      WidgetSync.sync();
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
        : group != null &&
              group.books.every((b) => _pins.contains(b.id));
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.push_pin,
                  color: Color(0xFFC9A227),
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
                leading: const Icon(
                  Icons.person,
                  color: Color(0xFF0B6B4F),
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
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);

    return Scaffold(
      // بلا صف أدوات: التبويبان (المصاحف / المتون) ملاصقان لأعلى
      // الشاشة تحت شريط الحالة مباشرة، بلا فراغ أخضر فوقهما.
      // زرار الإعدادات كان في صف الأدوات، فانتقل إلى صف عنوان
      // البانر (أيقونة على الطرف الأيسر والعنوان متمركز).
      appBar: AppBar(
        toolbarHeight: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: gold,
          tabs: const [
            Tab(icon: Icon(Icons.menu_book), text: 'المصاحف'),
            Tab(icon: Icon(Icons.library_books), text: 'المتون'),
          ],
        ),
      ),
      floatingActionButton: _lastOpened == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openBookmark(_lastOpened!),
              backgroundColor: gold,
              foregroundColor: Colors.black87,
              icon: const Icon(Icons.play_arrow),
              label: const Text(
                'أكمل القراءة',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: Column(
        children: [
          // Header banner (مصغَّر: بلا فراغ زائد فوق التبويبين).
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            decoration: const BoxDecoration(
              color: green,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
            ),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    const Text(
                      'مصاحف القراءات العشر',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        icon: const Icon(Icons.settings),
                        tooltip: 'الإعدادات',
                        color: Colors.white,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _openSettings,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  '21 مصحفًا بروايات القراءات العشر • 3 متون',
                  style: TextStyle(color: Color(0xFFE8D98A), fontSize: 13),
                ),
                const SizedBox(height: 6),
                if (_wird != null || _ijazah != null)
                  Row(
                    children: [
                      if (_wird != null)
                        Expanded(
                          child: _bookmarkChip(
                            icon: Icons.bookmark,
                            label: 'الورد',
                            detail: _bookmarkDetail(_wird!),
                            onTap: () => _openBookmark(_wird!),
                          ),
                        ),
                      if (_wird != null && _ijazah != null)
                        const SizedBox(width: 8),
                      if (_ijazah != null)
                        Expanded(
                          child: _bookmarkChip(
                            icon: Icons.school,
                            label: 'الإجازة',
                            detail: _bookmarkDetail(_ijazah!),
                            onTap: () => _openBookmark(_ijazah!),
                          ),
                        ),
                    ],
                  ),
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

  Widget _bookmarkChip({
    required IconData icon,
    required String label,
    required String detail,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFC9A227),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.black87, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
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
            color: const Color(0xFFC9A227),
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
            backgroundColor: const Color(0xFF0B6B4F),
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
              if (pinned) const Icon(Icons.push_pin, color: Color(0xFFC9A227)),
              const Icon(
                Icons.chevron_left,
                color: Color(0xFFC9A227),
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
              fillColor: Colors.white,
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
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.search, color: Colors.black54),
                  SizedBox(width: 8),
                  Text(
                    'ابحث في المتون...',
                    style: TextStyle(fontSize: 16, color: Colors.black54),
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border:
                        Border.all(color: const Color(0xFFC9A227), width: 1.5),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_stories,
                        color: Color(0xFF0B6B4F),
                        size: 32,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              book.title,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B6B4F),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              book.subtitle,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black54,
                              ),
                            ),
                            if (lastPage != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'متابعة من صفحة $lastPage',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF0B6B4F),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'فهرس الأبواب: ${book.chapters.length} بابًا',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_left, color: Color(0xFFC9A227)),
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
