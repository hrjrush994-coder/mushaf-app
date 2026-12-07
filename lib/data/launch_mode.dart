// خيار "عند فتح التطبيق": الشاشة الرئيسية أم آخر موضع قُرئ.
//
// يُحفظ في SharedPreferences بالمفتاح `launch_mode` والقيمتين
// `home` (الافتراضي) و `last`.

import 'package:shared_preferences/shared_preferences.dart';

import 'bookmarks.dart';

enum LaunchMode { home, last }

class LaunchModeStore {
  static const String key = 'launch_mode';
  static const String _homeValue = 'home';
  static const String _lastValue = 'last';

  /// أي قيمة غير معروفة (أو غياب القيمة) تعني الشاشة الرئيسية.
  static LaunchMode parse(String? value) {
    return value == _lastValue ? LaunchMode.last : LaunchMode.home;
  }

  static Future<LaunchMode> get() async {
    final prefs = await SharedPreferences.getInstance();
    return parse(prefs.getString(key));
  }

  static Future<void> set(LaunchMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      mode == LaunchMode.last ? _lastValue : _homeValue,
    );
  }
}

/// هل يُفتح آخر موضع مباشرة عند التشغيل؟ ثلاثة شروط مجتمعة:
/// الخيار مضبوط على "آخر موضع"، ويوجد موضع محفوظ فعلًا، ولا
/// توجد نقرة ودجت معلّقة (فالودجت يفتح هدفه الخاص ولا يُفتح
/// موضعان معًا).
bool shouldOpenLastPosition({
  required LaunchMode mode,
  required Bookmark? lastOpened,
  required bool widgetDeepLinkPending,
}) {
  return mode == LaunchMode.last &&
      lastOpened != null &&
      !widgetDeepLinkPending;
}
