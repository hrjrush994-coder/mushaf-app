// الحفظ في التطبيق:
// - استئناف القراءة: صفحة أخيرة لكل كتاب على حدة.
// - إشارتان عامتان على مستوى التطبيق كله: الورد والإجازة. كل إشارة تحفظ
//   الكتاب والصفحة معًا، وتعيين إشارة جديدة يستبدل القديمة من نوعها.

import 'package:shared_preferences/shared_preferences.dart';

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
