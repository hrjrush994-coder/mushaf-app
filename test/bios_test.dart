// اختبارات السير الذاتية لأئمة القراءات العشر ورواتهم (v2.4).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/bios.dart';
import 'package:mushaf/data/books.dart';
import 'package:mushaf/screens/biography_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ملف السير يُحمَّل وفيه 30 سيرة', () async {
    final bios = await loadBios();
    expect(bios.length, 30);
  });

  test('الأئمة العشرة كلهم موجودون بصفة إمام', () async {
    final bios = await loadBios();
    for (final group in imamGroups) {
      final bio = bios[group.name];
      expect(bio, isNotNull, reason: 'سيرة مفقودة: ${group.name}');
      expect(bio!.role, 'إمام');
    }
  });

  test('رواة المصاحف الـ 25 كلهم موجودون بصفة راوٍ', () async {
    final bios = await loadBios();
    for (final book in mushafs) {
      final bioId = rawiBioIdForBook[book.id];
      expect(bioId, isNotNull, reason: 'لا يوجد ربط للكتاب: ${book.id}');
      final bio = bios[bioId];
      expect(bio, isNotNull, reason: 'سيرة مفقودة: $bioId');
      expect(bio!.role, 'راوٍ');
    }
    // الأصبهاني صاحب طريق مصحف ورش من طريق الأصبهاني.
    expect(bios['الأصبهاني'], isNotNull);
    expect(bios['الأصبهاني']!.role, 'راوٍ');
  });

  test('لا سيرة بنص فارغ ولا بلا مصدر', () async {
    final bios = await loadBios();
    for (final bio in bios.values) {
      expect(bio.text.trim(), isNotEmpty, reason: 'نص فارغ: ${bio.id}');
      expect(bio.source.trim(), isNotEmpty, reason: 'مصدر فارغ: ${bio.id}');
      expect(
        bio.sourceUrl.trim(),
        isNotEmpty,
        reason: 'رابط مصدر فارغ: ${bio.id}',
      );
      expect(
        bio.sourceUrl,
        startsWith('https://shamela.ws/book/'),
        reason: 'رابط مصدر غير متوقع: ${bio.id}',
      );
    }
  });

  test('الدوري سيرة واحدة لروايتيه، وخلف سيرتان (إمام وراوٍ)', () async {
    final bios = await loadBios();
    expect(rawiBioIdForBook['dori-abi-amr'], 'الدوري');
    expect(rawiBioIdForBook['dori-kisai'], 'الدوري');
    expect(bios['الدوري'], isNotNull);
    // خلف بن هشام: إمام (خلف العاشر) وراوٍ عن حمزة — نفس النص.
    final imamKhalaf = bios['خلف العاشر']!;
    final rawiKhalaf = bios['خلف']!;
    expect(imamKhalaf.role, 'إمام');
    expect(rawiKhalaf.role, 'راوٍ');
    expect(imamKhalaf.text, rawiKhalaf.text);
  });

  testWidgets('شاشة السيرة تعرض الاسم والصفة والنص والمصدر',
      (tester) async {
    final bios = await loadBios();
    final bio = bios['قالون']!;
    await tester.pumpWidget(
      MaterialApp(home: BiographyScreen(bio: bio)),
    );
    expect(find.text('قالون'), findsWidgets);
    expect(find.text('راوٍ'), findsOneWidget);
    expect(find.textContaining('عيسى بن ميناء'), findsOneWidget);
    expect(find.textContaining('معرفة القراء الكبار'), findsOneWidget);
    expect(find.textContaining('shamela.ws/book/8349'), findsOneWidget);
  });
}
