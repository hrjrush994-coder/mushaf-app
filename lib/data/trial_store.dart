// حفظ النسخة التجريبية: آخر صفحة، العلامات الأربع العامة،
// وخيار عند فتح التطبيق. كلها في SharedPreferences الخاصة
// بالنسخة التجريبية (Bundle ID مختلف) فلا تمسّ الأساسية.

import 'package:shared_preferences/shared_preferences.dart';

/// عدد صفحات الجزء الأول لقالون في النسخة التجريبية.
const int trialPageCount = 21;

/// مسار صورة صفحة (1..21).
String trialPageAsset(int page) =>
    'assets/pages/qaloon-juz1/p${page.toString().padLeft(2, '0')}.webp';

/// اسم السورة لصفحة من الجزء الأول (الفاتحة ص1، البقرة 2–21).
String trialSurahForPage(int page) => page <= 1 ? 'الفاتحة' : 'البقرة';

enum LaunchMode { home, lastPosition }

class TrialStore {
  static const String _lastPageKey = 'trial_last_page';
  static const String _launchModeKey = 'launch_mode';

  /// أسماء العلامات الأربع العامة كما في الأساسية.
  static const List<String> markNames = <String>[
    'علامة 1',
    'علامة 2',
    'الورد',
    'الإجازة',
  ];

  static String _markKey(int index) => 'trial_mark_$index';

  static Future<int?> lastPage() async {
    final prefs = await SharedPreferences.getInstance();
    final page = prefs.getInt(_lastPageKey);
    if (page == null || page < 1 || page > trialPageCount) return null;
    return page;
  }

  static Future<void> setLastPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastPageKey, page.clamp(1, trialPageCount));
  }

  static Future<void> clearLastPage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastPageKey);
  }

  /// العلامات المحفوظة: فهرس العلامة -> رقم الصفحة.
  static Future<Map<int, int>> marks() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <int, int>{};
    for (var i = 0; i < markNames.length; i++) {
      final page = prefs.getInt(_markKey(i));
      if (page != null && page >= 1 && page <= trialPageCount) {
        result[i] = page;
      }
    }
    return result;
  }

  static Future<void> setMark(int index, int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_markKey(index), page.clamp(1, trialPageCount));
  }

  static Future<void> deleteMark(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_markKey(index));
  }

  static Future<void> deleteAllMarks() async {
    final prefs = await SharedPreferences.getInstance();
    for (var i = 0; i < markNames.length; i++) {
      await prefs.remove(_markKey(i));
    }
  }

  static Future<LaunchMode> launchMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_launchModeKey) == 'last'
        ? LaunchMode.lastPosition
        : LaunchMode.home;
  }

  static Future<void> setLaunchMode(LaunchMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _launchModeKey, mode == LaunchMode.lastPosition ? 'last' : 'home');
  }
}
