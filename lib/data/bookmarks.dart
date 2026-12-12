// الحفظ في التطبيق:
// - استئناف القراءة: صفحة أخيرة لكل كتاب على حدة.
// - أربع إشارات عامة على مستوى التطبيق كله: علامة 1، علامة 2،
//   الورد، الإجازة. كل إشارة تحفظ الكتاب والصفحة معًا، وتعيين
//   إشارة جديدة يستبدل القديمة من نوعها.
// - تثبيت الروايات بالضغطة المطوّلة.
// - آخر موضع قُرئ في التطبيق كله (لزرار "أكمل القراءة" وللودجت).

import 'dart:ui';

import 'package:shared_preferences/shared_preferences.dart';

import 'books.dart';

/// أنواع الإشارات العامة الأربع.
enum BookmarkKind { mark1, mark2, wird, ijazah }

extension BookmarkKindInfo on BookmarkKind {
  /// الاسم الظاهر في القوائم.
  String get label {
    switch (this) {
      case BookmarkKind.mark1:
        return 'علامة 1';
      case BookmarkKind.mark2:
        return 'علامة 2';
      case BookmarkKind.wird:
        return 'الورد';
      case BookmarkKind.ijazah:
        return 'الإجازة';
    }
  }

  /// اللون المميّز البارز للإشارة: علامة 1 أصفر، علامة 2 أزرق،
  /// الورد بني (كان أخضر فاختلط بخلفية البانر الخضراء واختفى،
  /// غيّره يوسف 2026-12-12)، الإجازة أحمر هادئ (كان فاقعًا).
  int get colorValue {
    switch (this) {
      case BookmarkKind.mark1:
        return 0xFFFFC107;
      case BookmarkKind.mark2:
        return 0xFF1E88E5;
      case BookmarkKind.wird:
        return 0xFF6D4C41;
      case BookmarkKind.ijazah:
        return 0xFF9E3B3B;
    }
  }
}

/// موضع الدايرة العائمة لقائمة القارئ (كسور من أبعاد الشاشة
/// 0.0–1.0، حتى يبقى الموضع صحيحًا عند تدوير الشاشة أو تغيير
/// حجمها)؛ يُحفظ عند انتهاء السحب.
class FloatingMenuStore {
  static const String _xKey = 'floating_menu_x';
  static const String _yKey = 'floating_menu_y';

  static Future<Offset?> position() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final x = prefs.getDouble(_xKey);
      final y = prefs.getDouble(_yKey);
      if (x == null || y == null) return null;
      return Offset(x.clamp(0.0, 1.0), y.clamp(0.0, 1.0));
    } catch (_) {
      return null;
    }
  }

  static Future<void> savePosition(Offset pos) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_xKey, pos.dx.clamp(0.0, 1.0));
      await prefs.setDouble(_yKey, pos.dy.clamp(0.0, 1.0));
    } catch (_) {
      // فشل الحفظ لا يوقف السحب.
    }
  }
}

class Bookmark {
  const Bookmark({required this.bookId, required this.page});

  final String bookId;
  final int page;
}

class BookmarkStore {
  static const String _mark1BookKey = 'bookmark_mark1_book';
  static const String _mark1PageKey = 'bookmark_mark1_page';
  static const String _mark2BookKey = 'bookmark_mark2_book';
  static const String _mark2PageKey = 'bookmark_mark2_page';
  static const String _wirdBookKey = 'bookmark_wird_book';
  static const String _wirdPageKey = 'bookmark_wird_page';
  static const String _ijazahBookKey = 'bookmark_ijazah_book';
  static const String _ijazahPageKey = 'bookmark_ijazah_page';
  static const String _pinnedBooksKey = 'pinned_books';
  static const String _lastOpenedBookKey = 'last_opened_book';
  static const String _lastOpenedPageKey = 'last_opened_page';
  static const String _lastMatnBookKey = 'last_matn_book';
  static const String _lastMatnPageKey = 'last_matn_page';

  static String _lastPageKey(String bookId) => 'last_page_$bookId';

  /// آخر صفحة قُرئت في كتاب معيّن (أو null إن لم يُقرأ بعد).
  static Future<int?> lastPage(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    // توافق مع الإصدار 1: مفتاح الاستئناف القديم كان لمصحف ورش فقط.
    final page = prefs.getInt(_lastPageKey(bookId)) ??
        (bookId == 'warsh' ? prefs.getInt('last_read_page') : null);
    return page;
  }

  static Future<void> saveLastPage(String bookId, int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey(bookId), page);
    // آخر موضع قُرئ في التطبيق كله (لزرار "أكمل القراءة" وللودجت).
    await prefs.setString(_lastOpenedBookKey, bookId);
    await prefs.setInt(_lastOpenedPageKey, page);
    // آخر متن قُرئ (للودجت) — يُسجَّل فقط عند قراءة متن.
    final book = findBook(bookId);
    if (book != null && !book.isMushaf) {
      await prefs.setString(_lastMatnBookKey, bookId);
      await prefs.setInt(_lastMatnPageKey, page);
    }
  }

  /// آخر كتاب وصفحة فُتحا في التطبيق (أي كتاب كان).
  static Future<Bookmark?> lastOpened() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_lastOpenedBookKey);
    final page = prefs.getInt(_lastOpenedPageKey);
    if (bookId == null || page == null) return null;
    return Bookmark(bookId: bookId, page: page);
  }

  /// آخر متن قُرئ (للودجت) — كتاب وصفحة.
  static Future<Bookmark?> lastMatn() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_lastMatnBookKey);
    final page = prefs.getInt(_lastMatnPageKey);
    if (bookId == null || page == null) return null;
    return Bookmark(bookId: bookId, page: page);
  }

  /// معرّفات الروايات المثبّتة (بالضغطة المطوّلة) بالترتيب الذي ثُبّتت به.
  static Future<List<String>> pinnedBookIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_pinnedBooksKey) ?? <String>[];
  }

  static Future<bool> isPinned(String bookId) async {
    final pins = await pinnedBookIds();
    return pins.contains(bookId);
  }

  /// يثبّت الرواية إن لم تكن مثبّتة، ويلغي تثبيتها إن كانت مثبّتة.
  /// يعيد الحالة الجديدة (true = مثبّتة الآن).
  static Future<bool> togglePin(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final pins = prefs.getStringList(_pinnedBooksKey) ?? <String>[];
    final pinned = !pins.contains(bookId);
    if (pinned) {
      pins.add(bookId);
    } else {
      pins.remove(bookId);
    }
    await prefs.setStringList(_pinnedBooksKey, pins);
    return pinned;
  }

  static Future<Bookmark?> _get(String bookKey, String pageKey) async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(bookKey);
    final page = prefs.getInt(pageKey);
    if (bookId == null || page == null) return null;
    return Bookmark(bookId: bookId, page: page);
  }

  static Future<void> _set(
    String bookKey,
    String pageKey,
    String bookId,
    int page,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(bookKey, bookId);
    await prefs.setInt(pageKey, page);
  }

  /// إشارة من نوع [kind] (أو null إن لم تُحفظ بعد).
  static Future<Bookmark?> get(BookmarkKind kind) async {
    switch (kind) {
      case BookmarkKind.mark1:
        return _get(_mark1BookKey, _mark1PageKey);
      case BookmarkKind.mark2:
        return _get(_mark2BookKey, _mark2PageKey);
      case BookmarkKind.wird:
        return wird();
      case BookmarkKind.ijazah:
        return ijazah();
    }
  }

  /// يحفظ إشارة من نوع [kind]؛ التعيين الجديد يستبدل القديمة
  /// من النوع نفسه.
  static Future<void> set(BookmarkKind kind, String bookId, int page) async {
    switch (kind) {
      case BookmarkKind.mark1:
        return _set(_mark1BookKey, _mark1PageKey, bookId, page);
      case BookmarkKind.mark2:
        return _set(_mark2BookKey, _mark2PageKey, bookId, page);
      case BookmarkKind.wird:
        return setWird(bookId, page);
      case BookmarkKind.ijazah:
        return setIjazah(bookId, page);
    }
  }

  static Future<Bookmark?> wird() async {
    return _get(_wirdBookKey, _wirdPageKey);
  }

  static Future<Bookmark?> ijazah() async {
    return _get(_ijazahBookKey, _ijazahPageKey);
  }

  static Future<void> setWird(String bookId, int page) async {
    await _set(_wirdBookKey, _wirdPageKey, bookId, page);
  }

  static Future<void> setIjazah(String bookId, int page) async {
    await _set(_ijazahBookKey, _ijazahPageKey, bookId, page);
  }
}
