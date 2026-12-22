// الحفظ في التطبيق:
// - استئناف القراءة: صفحة أخيرة لكل كتاب على حدة.
// - أربع إشارات عامة على مستوى التطبيق كله: علامة 1، علامة 2،
//   الورد، الإجازة. كل إشارة تحفظ الكتاب والصفحة معًا، وتعيين
//   إشارة جديدة يستبدل القديمة من نوعها.
// - تثبيت الروايات بالضغطة المطوّلة.
// - آخر موضع قُرئ في كل قسم على حدة (لزرار "أكمل القراءة":
//   المصاحف ترجع لآخر مصحف، والمتون ترجع لآخر متن)، وآخر
//   موضع في التطبيق كله للودجت/الإقلاع.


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
  /// الورد بني فاتح (طلب يوسف تفتيحه 2026-12-20)،
  /// الإجازة أحمر هادئ مفتّح 15% نحو الأبيض (طلب يوسف 2026-12-20).
  int get colorValue {
    switch (this) {
      case BookmarkKind.mark1:
        return 0xFFFFC107;
      case BookmarkKind.mark2:
        return 0xFF1E88E5;
      case BookmarkKind.wird:
        return 0xFFB08968;
      case BookmarkKind.ijazah:
        return 0xFFAD5858;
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
  static const String _lastMushafBookKey = 'last_mushaf_book';
  static const String _lastMushafPageKey = 'last_mushaf_page';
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
    // آخر موضع في قسم الكتاب (لزرار "أكمل القراءة" الخاص
    // بالقسم): المصحف يحدّث موضع المصاحف فقط، والمتن يحدّث
    // موضع المتون فقط، فلا يطغى أحدهما على الآخر.
    final book = findBook(bookId);
    if (book != null && book.isMushaf) {
      await prefs.setString(_lastMushafBookKey, bookId);
      await prefs.setInt(_lastMushafPageKey, page);
    } else if (book != null && !book.isMushaf) {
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

  /// آخر مصحف قُرئ (لزرار "أكمل القراءة" في قسم المصاحف).
  /// توافق مع الإصدارات السابقة: إن لم يوجد موضع مصاحف بعد
  /// وكان آخر موضع عام مصحفًا، يُستخدم هو.
  static Future<Bookmark?> lastMushaf() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_lastMushafBookKey);
    final page = prefs.getInt(_lastMushafPageKey);
    if (bookId != null && page != null) {
      return Bookmark(bookId: bookId, page: page);
    }
    final last = await lastOpened();
    if (last != null && (findBook(last.bookId)?.isMushaf ?? false)) {
      return last;
    }
    return null;
  }

  /// آخر متن قُرئ (لزرار "أكمل القراءة" في قسم المتون
  /// وللودجت) — كتاب وصفحة. توافق: إن غاب وكان آخر موضع
  /// عام متنًا، يُستخدم هو.
  static Future<Bookmark?> lastMatn() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_lastMatnBookKey);
    final page = prefs.getInt(_lastMatnPageKey);
    if (bookId != null && page != null) {
      return Bookmark(bookId: bookId, page: page);
    }
    final last = await lastOpened();
    if (last != null && !(findBook(last.bookId)?.isMushaf ?? true)) {
      return last;
    }
    return null;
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

  static Future<void> _clear(String bookKey, String pageKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(bookKey);
    await prefs.remove(pageKey);
  }

  /// يحذف إشارة من نوع [kind] فقط، من غير ما يمس باقي العلامات
  /// أو آخر صفحة قراءة.
  static Future<void> clear(BookmarkKind kind) async {
    switch (kind) {
      case BookmarkKind.mark1:
        return _clear(_mark1BookKey, _mark1PageKey);
      case BookmarkKind.mark2:
        return _clear(_mark2BookKey, _mark2PageKey);
      case BookmarkKind.wird:
        return _clear(_wirdBookKey, _wirdPageKey);
      case BookmarkKind.ijazah:
        return _clear(_ijazahBookKey, _ijazahPageKey);
    }
  }

  /// يحذف العلامات الأربع كلها.
  static Future<void> clearAll() async {
    for (final kind in BookmarkKind.values) {
      await clear(kind);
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
