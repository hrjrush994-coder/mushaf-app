import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/bookmarks.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('أكمل القراءة منفصل لكل قسم: متن لا يطغى على مصحف', () async {
    await BookmarkStore.saveLastPage('warsh', 302);
    await BookmarkStore.saveLastPage('shatibiyyah', 40);

    final mushaf = await BookmarkStore.lastMushaf();
    final matn = await BookmarkStore.lastMatn();
    expect(mushaf?.bookId, 'warsh');
    expect(mushaf?.page, 302);
    expect(matn?.bookId, 'shatibiyyah');
    expect(matn?.page, 40);
  });

  test('مصحف جديد لا يغيّر موضع المتون والعكس', () async {
    await BookmarkStore.saveLastPage('shatibiyyah', 40);
    await BookmarkStore.saveLastPage('hafs', 50);
    expect((await BookmarkStore.lastMatn())?.page, 40);
    expect((await BookmarkStore.lastMushaf())?.bookId, 'hafs');

    await BookmarkStore.saveLastPage('jazariyyah', 7);
    expect((await BookmarkStore.lastMushaf())?.page, 50);
    expect((await BookmarkStore.lastMatn())?.bookId, 'jazariyyah');
  });

  test('حذف علامة واحدة لا يمس الباقي، وحذف الكل يمسح الأربع', () async {
    await BookmarkStore.set(BookmarkKind.mark1, 'hafs', 10);
    await BookmarkStore.set(BookmarkKind.mark2, 'warsh', 20);
    await BookmarkStore.set(BookmarkKind.wird, 'qaloon', 30);
    await BookmarkStore.set(BookmarkKind.ijazah, 'hafs', 40);

    await BookmarkStore.clear(BookmarkKind.mark1);
    expect(await BookmarkStore.get(BookmarkKind.mark1), isNull);
    expect((await BookmarkStore.get(BookmarkKind.mark2))?.page, 20);
    expect((await BookmarkStore.get(BookmarkKind.wird))?.page, 30);
    expect((await BookmarkStore.get(BookmarkKind.ijazah))?.page, 40);

    await BookmarkStore.clearAll();
    for (final kind in BookmarkKind.values) {
      expect(await BookmarkStore.get(kind), isNull);
    }
  });

  test('توافق: آخر موضع عام قديم يُستخدم لقسمه فقط', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'last_opened_book': 'qaloon',
      'last_opened_page': 123,
    });
    expect((await BookmarkStore.lastMushaf())?.bookId, 'qaloon');
    expect(await BookmarkStore.lastMatn(), isNull);
  });
}
