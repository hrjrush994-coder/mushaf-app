// مزامنة بيانات الودجت (WidgetKit) مع حالة التطبيق.
//
// يكتب التطبيق آخر حالة قراءة (آخر كتاب وصفحة، الورد، الإجازة، آخر متن،
// الروايات المثبّتة) في مخزن مجموعة التطبيقات المشتركة App Group،
// فيقرأها امتداد الودجت ويعرضها. كل عملية محاطة بمعالجة أخطاء؛
// فشل المزامنة لا يؤثر أبدًا على عمل التطبيق نفسه.

import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import 'bookmarks.dart';
import 'books.dart';

class WidgetSync {
  /// معرّف مجموعة التطبيقات المشتركة بين التطبيق وامتداد الودجت.
  /// يجب أن يطابق ما في ملفي Entitlements للهدفين.
  static const String appGroupId = 'group.com.yousef.mushaf';

  /// اسم الودجت (kind) كما في كود Swift للامتداد.
  static const String widgetKind = 'MushafWidget';

  static bool _groupSet = false;

  /// يكتب الحالة الحالية للودجت ويطلب تحديثه.
  static Future<void> sync() async {
    try {
      if (!_groupSet) {
        await HomeWidget.setAppGroupId(appGroupId);
        _groupSet = true;
      }
      final lastOpened = await BookmarkStore.lastOpened();
      final lastBook = lastOpened == null
          ? null
          : findBook(lastOpened.bookId);
      final wird = await BookmarkStore.wird();
      final ijazah = await BookmarkStore.ijazah();
      final lastMatn = await BookmarkStore.lastMatn();
      final pins = await BookmarkStore.pinnedBookIds();

      Future<void> set<T>(String key, T? value) =>
          HomeWidget.saveWidgetData<T>(key, value, appGroupId: appGroupId);

      await set<String>('last_book_id', lastOpened?.bookId);
      await set<String>('last_book_title', lastBook?.title);
      await set<int>('last_page', lastOpened?.page);
      await set<int>('last_total', lastBook?.totalPages);

      final wirdBook = wird == null ? null : findBook(wird.bookId);
      await set<String>('wird_book_id', wird?.bookId);
      await set<String>('wird_book_title', wirdBook?.title);
      await set<int>('wird_page', wird?.page);

      final ijazahBook = ijazah == null ? null : findBook(ijazah.bookId);
      await set<String>('ijazah_book_id', ijazah?.bookId);
      await set<String>('ijazah_book_title', ijazahBook?.title);
      await set<int>('ijazah_page', ijazah?.page);

      final matnBook = lastMatn == null ? null : findBook(lastMatn.bookId);
      await set<String>('last_matn_id', lastMatn?.bookId);
      await set<String>('last_matn_title', matnBook?.title);
      await set<int>('last_matn_page', lastMatn?.page);
      String? chapterTitle;
      if (matnBook != null && lastMatn != null) {
        Chapter? current;
        for (final chapter in matnBook.chapters) {
          if (chapter.page <= lastMatn.page) {
            current = chapter;
          } else {
            break;
          }
        }
        chapterTitle = current?.title;
      }
      await set<String>('last_chapter_title', chapterTitle);

      // الروايات المثبّتة (حتى 3) مع آخر صفحة لكل منها.
      final pinned = <Map<String, dynamic>>[];
      for (final id in pins.take(3)) {
        final book = findBook(id);
        if (book == null) continue;
        final page = await BookmarkStore.lastPage(id) ?? book.startPage;
        pinned.add(<String, dynamic>{
          'id': id,
          'title': book.title,
          'page': page,
        });
      }
      await set<String>('pinned_json', jsonEncode(pinned));

      await HomeWidget.updateWidget(iOSName: widgetKind);
    } catch (_) {
      // الودجت إضافة اختيارية؛ أي فشل هنا يُتجاهل بصمت.
    }
  }

  /// يبني رابط فتح مكان معيّن من الودجت (يُستخدم في Swift أيضًا
  /// بصيغة `mushaf://open?book=<id>&page=<n>`).
  static String openUrl(String bookId, int page) =>
      'mushaf://open?book=$bookId&page=$page';
}
