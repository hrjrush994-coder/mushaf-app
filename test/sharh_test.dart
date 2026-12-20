// اختبارات شروح المتون والبحث فيها (v2.3).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/sharh.dart';
import 'package:mushaf/screens/mutun_search_screen.dart';
import 'package:mushaf/screens/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ملفات شرح المتون الثلاثة تُحمَّل بأعدادها الموثّقة', () async {
    final shatibiyyah = await loadSharh('shatibiyyah');
    expect(shatibiyyah.totalBayts, 1173);
    expect(shatibiyyah.bayts.length, 1173);
    expect(shatibiyyah.blocks.length, 763);
    expect(shatibiyyah.sharhTitle, contains('الوافي'));
    expect(shatibiyyah.sharhAuthor, contains('القاضي'));

    final jazariyyah = await loadSharh('jazariyyah');
    expect(jazariyyah.totalBayts, 107);
    expect(jazariyyah.bayts.length, 107);
    expect(jazariyyah.blocks.length, 106);
    expect(jazariyyah.intro, isNotNull);
    expect(jazariyyah.khatimah, isNotNull);

    final tuhfa = await loadSharh('tuhfa');
    expect(tuhfa.totalBayts, 61);
    expect(tuhfa.bayts.length, 61);
    expect(tuhfa.blocks.length, 56);
    // مقال الألوكة بلا توقيع: المؤلف null ولا يُخمَّن.
    expect(tuhfa.sharhAuthor, isNull);
  });

  test('البحث برقم الصفحة يعيد أبياتها الصحيحة', () async {
    final shatibiyyah = await loadSharh('shatibiyyah');
    final page9 = shatibiyyah.baytsForPage(9);
    expect(page9.first.n, 1);
    expect(page9.last.n, 9);
    expect(page9.length, 9);
    // صفحة بلا أبيات (مقدمة الشاطبية المطبوعة قبل البيت الأول).
    expect(shatibiyyah.baytsForPage(3), isEmpty);

    final jazariyyah = await loadSharh('jazariyyah');
    final jazPage9 = jazariyyah.baytsForPage(9);
    expect(jazPage9.first.n, 81);
    expect(jazPage9.last.n, 90);
    final lastPage = jazariyyah.baytsForPage(11);
    expect(lastPage.last.n, 107);

    final tuhfa = await loadSharh('tuhfa');
    final tuhfaPage13 = tuhfa.baytsForPage(13);
    expect(tuhfaPage13.first.n, 1);
    expect(tuhfaPage13.last.n, 17);
  });

  test('بلوكات الصفحة: اتحاد الـ refs بلا تكرار', () async {
    final shatibiyyah = await loadSharh('shatibiyyah');
    final blocks = shatibiyyah.blocksForPage(9);
    expect(blocks.length, 9);
    expect(blocks.first.bayts, <int>[1]);

    // الجزرية صفحة 9: البيت 87 له مرجعان (b86 و b87) يتداخلان،
    // لكن كل بلوك يظهر مرة واحدة فقط.
    final jazariyyah = await loadSharh('jazariyyah');
    final jazBlocks = jazariyyah.blocksForPage(9);
    expect(jazBlocks.length, 10);
    final seenBayts = <int>{};
    for (final block in jazBlocks) {
      // بلوك واحد لا يتكرر في القائمة نفسها.
      expect(block.text, isNotEmpty);
      seenBayts.addAll(block.bayts);
    }
    expect(seenBayts.contains(87), isTrue);
  });

  test('علامات [تصوير] موجودة في نصوص الشرح كما هي', () async {
    final shatibiyyah = await loadSharh('shatibiyyah');
    final count = shatibiyyah.blocks.values
        .fold<int>(0, (sum, b) => sum + '[تصوير]'.allMatches(b.text).length);
    expect(count, 72);
  });

  test('تطبيع العربية للمطابقة: بلا تشكيل ولا تطويل', () {
    expect(normalizeArabic('الْحَمْدُ للهِ'), 'الحمد لله');
    expect(normalizeArabic('أَحْمَدُ'), 'احمد');
    expect(normalizeArabic('إِيمَان'), 'ايمان');
    expect(normalizeArabic('آيَة'), 'ايه');
    expect(normalizeArabic('مَدْرَسَة'), 'مدرسه');
    expect(normalizeArabic('مُوسَى'), 'موسي');
    expect(normalizeArabic('سُـلَيْمَان'), 'سليمان');
  });

  test('البحث يطابق مع التشكيل وبدونه ويعيد النص الأصلي', () async {
    final books = await loadAllSharh();
    expect(books.length, 3);

    final withDiacritics = searchSharhBooks(books, 'الْحَمْدُ');
    final without = searchSharhBooks(books, 'الحمد');
    // 7 أبيات فيها "الحمد": الشاطبية 4 و1127 و1170،
    // والجزرية 2 و35 و107، والتحفة 2 — بنفس الترتيب مع التشكيل وبدونه.
    const expected = <int>[4, 1127, 1170, 2, 35, 107, 2];
    expect(withDiacritics.map((r) => r.bayt.n).toList(), expected);
    expect(without.map((r) => r.bayt.n).toList(), expected);
    // النص المعروض هو الأصلي بالتشكيل كما في المتن.
    expect(without.first.bayt.t, contains('الحمد'));

    // "راجي" في مطلع الجزرية والتحفة معًا.
    final raji = searchSharhBooks(books, 'راجي');
    expect(raji.length, 2);
    expect(raji.map((r) => r.bookId).toSet(), <String>{
      'jazariyyah',
      'tuhfa',
    });

    expect(searchSharhBooks(books, ''), isEmpty);
    expect(searchSharhBooks(books, 'كلمةغيرموجودةأبدا'), isEmpty);
  });

  test('تحديد موضع التطابق في النص الأصلي', () {
    final range = findMatchRange('الْحَمْدُ للهِ', 'الحمد');
    expect(range, isNotNull);
    expect(range!.start, 0);
    // 'الْحَمْدُ' ثمانية أحرف أصلية بما فيها التشكيل.
    expect(range.end, 8);
    expect(findMatchRange('الْحَمْدُ للهِ', 'xyz'), isNull);
    expect(findMatchRange('الْحَمْدُ للهِ', ''), isNull);
  });

  test('معرّف كتاب بلا شرح يرمي خطأً واضحًا', () async {
    await expectLater(loadSharh('warsh'), throwsArgumentError);
  });

  testWidgets('شاشة البحث: حالة فارغة ثم نتائج عند الكتابة',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        home: MutunSearchScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('ابحث في المتون'), findsOneWidget);
    expect(find.textContaining('اكتب كلمة أو جملة'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'راجي');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // نتيجتان: مطلع الجزرية ومطلع التحفة.
    expect(find.textContaining('متن المقدمة الجزرية'), findsWidgets);
    expect(find.textContaining('متن تحفة الأطفال'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'كلمةغيرموجودةأبدا');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('لا توجد نتائج مطابقة'), findsOneWidget);
  });

  testWidgets('شاشة الإعدادات تعرض خياري الفتح والمصادر',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('ar'),
        home: SettingsScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('عند فتح التطبيق'), findsOneWidget);
    expect(find.text('فتح آخر موضع'), findsOneWidget);
    expect(find.text('فتح الشاشة الرئيسية'), findsOneWidget);
    // الأقسام اللاحقة تُبنى عند التمرير إليها (ListView كسول).
    // pump بعد كل تمرير حتى تُبنى العناصر عند موضع التمرير الجديد
    // قبل تقييم البحث التالي (وإلا قفزت خطوة التمرير فوق عنوان قصير
    // وتخلّصت منه القائمة الكسولة قبل بنائه).
    await tester.scrollUntilVisible(find.text('لمحة'), 300);
    await tester.pump();
    expect(find.text('لمحة'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);
    await tester.tap(find.text('لمحة'));
    await tester.pumpAndSettle();
    expect(find.text('المصادر'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('مصادر المصاحف'), 300);
    await tester.pump();
    expect(find.text('مصادر المصاحف'), findsOneWidget);
    // نص إسلام ويب في بطاقة هذا القسم؛ يُفحص هنا قبل التمرير للأسفل،
    // لأن القائمة الكسولة تتخلص من الأقسام العلوية بعد تجاوزها.
    expect(find.textContaining('islamweb.net'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('مصادر المتون'), 300);
    await tester.pump();
    expect(find.text('مصادر المتون'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('مصادر شروح المتون'), 300);
    await tester.pump();
    expect(find.text('مصادر شروح المتون'), findsOneWidget);
    expect(find.textContaining('shamela.ws/book/38075'), findsOneWidget);
    expect(find.textContaining('thahabi.org/book/21890'), findsOneWidget);
    expect(find.textContaining('alukah.net/literature_language/0/36192'),
        findsOneWidget);
    await tester.scrollUntilVisible(find.text('مصادر السير الذاتية'), 300);
    await tester.pump();
    expect(find.text('مصادر السير الذاتية'), findsOneWidget);
    expect(find.textContaining('shamela.ws/book/8349'), findsOneWidget);
    expect(find.textContaining('shamela.ws/book/30040'), findsOneWidget);
  });
}
