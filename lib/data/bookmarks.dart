// الحفظ في التطبيق:
// - استئناف القراءة: صفحة أخيرة لكل كتاب على حدة.
// - إشارتان عامتان على مستوى التطبيق كله: الورد والإجازة. كل إشارة تحفظ
//   الكتاب والصفحة معًا، وتعيين إشارة جديدة يستبدل القديمة من نوعها.
// - تثبيت الروايات بالضغطة المطوّلة.
// - آخر موضع قُرئ في التطبيق كله (لزرار "أكمل القراءة" وللودجت).

import 'package:shared_preferences/shared_preferences.dart';

import 'books.dart';

class Bookmark {
  const Bookmark({required this.bookId, required this.page});

  final String bookId;
  final int page;
}

class BookmarkStore {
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

  static Future<Bookmark?> wird() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_wirdBookKey);
    final page = prefs.getInt(_wirdPageKey);
    if (bookId == null || page == null) return null;
    return Bookmark(bookId: bookId, page: page);
  }

  static Future<Bookmark?> ijazah() async {
    final prefs = await SharedPreferences.getInstance();
    final bookId = prefs.getString(_ijazahBookKey);
    final page = prefs.getInt(_ijazahPageKey);
    if (bookId == null || page == null) return null;
    return Bookmark(bookId: bookId, page: page);
  }

  static Future<void> setWird(String bookId, int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_wirdBookKey, bookId);
    await prefs.setInt(_wirdPageKey, page);
  }

  static Future<void> setIjazah(String bookId, int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ijazahBookKey, bookId);
    await prefs.setInt(_ijazahPageKey, page);
  }
}
