// اختبارات خيار "عند فتح التطبيق" (v2.3).
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/bookmarks.dart';
import 'package:mushaf/data/launch_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('الافتراضي هو الشاشة الرئيسية، والقيمة تدور ذهابًا وإيابًا', () async {
    expect(await LaunchModeStore.get(), LaunchMode.home);

    await LaunchModeStore.set(LaunchMode.last);
    expect(await LaunchModeStore.get(), LaunchMode.last);

    await LaunchModeStore.set(LaunchMode.home);
    expect(await LaunchModeStore.get(), LaunchMode.home);
  });

  test('parse: أي قيمة غير معروفة تعني الشاشة الرئيسية', () {
    expect(LaunchModeStore.parse(null), LaunchMode.home);
    expect(LaunchModeStore.parse('home'), LaunchMode.home);
    expect(LaunchModeStore.parse('last'), LaunchMode.last);
    expect(LaunchModeStore.parse('bogus'), LaunchMode.home);
  });

  test('shouldOpenLastPosition: الشروط الثلاثة مجتمعة', () {
    const last = Bookmark(bookId: 'warsh', page: 17);
    expect(
      shouldOpenLastPosition(
        mode: LaunchMode.last,
        lastOpened: last,
        widgetDeepLinkPending: false,
      ),
      isTrue,
    );
    // الوضع الافتراضي: لا فتح تلقائي.
    expect(
      shouldOpenLastPosition(
        mode: LaunchMode.home,
        lastOpened: last,
        widgetDeepLinkPending: false,
      ),
      isFalse,
    );
    // بلا موضع محفوظ: لا فتح تلقائي.
    expect(
      shouldOpenLastPosition(
        mode: LaunchMode.last,
        lastOpened: null,
        widgetDeepLinkPending: false,
      ),
      isFalse,
    );
    // نقرة ودجت معلّقة: الودجت يفتح هدفه وحده، بلا فتح مزدوج.
    expect(
      shouldOpenLastPosition(
        mode: LaunchMode.last,
        lastOpened: last,
        widgetDeepLinkPending: true,
      ),
      isFalse,
    );
  });
}
