// بيانات شروح المتون الثلاثة (الشاطبية، الجزرية، التحفة).
//
// ملفات JSON في `assets/sharh/` مبنية وموثّقة مسبقًا — لا تُعاد
// كتابتها هنا ولا تُعدَّل من الكود. نصوص الشرح تُعرض كما هي
// تمامًا، بما فيها علامات [تصوير]، ولا يُحذف منها شيء.
//
// مخطط كل ملف:
//   {book, matn_title, sharh_title, sharh_author, source,
//    total_bayts, intro?, khatimah?,
//    bayts: [{n, t, c, p, refs, site_text?}],
//    blocks: {"b1": {bayts: [n...], text}},
//    pages: {"9": [firstBayt, lastBayt]}}
// `t` هو نص البيت المعتمد (قرار المتن) ويُعرض دائمًا؛ أما
// `site_text` فمعلومة فقط عن اختلاف صياغة الموقع ولا تُعرض
// بدل `t` أبدًا.

import 'dart:convert';

import 'package:flutter/services.dart';

/// مسار ملف الشرح لكل متن (حسب معرّف الكتاب في [books.dart]).
const Map<String, String> sharhAssetForBook = <String, String>{
  'shatibiyyah': 'assets/sharh/shatibiyyah.json',
  'jazariyyah': 'assets/sharh/jazariyyah.json',
  'tuhfa': 'assets/sharh/tuhfa.json',
};

/// بيت واحد من المتن مع شرحِه.
class SharhBayt {
  const SharhBayt({
    required this.n,
    required this.t,
    required this.c,
    required this.p,
    required this.refs,
    this.siteText,
  });

  factory SharhBayt.fromJson(Map<String, dynamic> json) {
    return SharhBayt(
      n: json['n'] as int,
      t: json['t'] as String,
      c: json['c'] as String,
      p: json['p'] as int,
      refs: (json['refs'] as List<dynamic>).cast<String>(),
      siteText: json['site_text'] as String?,
    );
  }

  /// رقم البيت المعياري.
  final int n;

  /// نص البيت (الصياغة المعتمدة حسب المتن نفسه).
  final String t;

  /// اسم الباب الذي يقع فيه البيت.
  final String c;

  /// رقم صفحة الـ PDF التي يقع فيها البيت.
  final int p;

  /// معرّفات بلوكات الشرح التي تغطي هذا البيت (قد تكون أكثر
  /// من واحد عند تداخل بلوكين في بيت واحد).
  final List<String> refs;

  /// صياغة الموقع إن اختلفت عن `t` — معلومة فقط، لا تُعرض.
  final String? siteText;
}

/// بلوك شرح واحد: قد يغطي بيتًا واحدًا أو عدة أبيات.
class SharhBlock {
  const SharhBlock({required this.bayts, required this.text});

  factory SharhBlock.fromJson(Map<String, dynamic> json) {
    return SharhBlock(
      bayts: (json['bayts'] as List<dynamic>).cast<int>(),
      text: json['text'] as String,
    );
  }

  /// أرقام الأبيات التي يغطيها هذا البلوك.
  final List<int> bayts;

  /// نص الشرح كاملًا كما هو (بما فيه علامات [تصوير]).
  final String text;
}

/// شرح متن كامل (كتاب واحد من الكتب الثلاثة).
class SharhBook {
  SharhBook({
    required this.book,
    required this.matnTitle,
    required this.sharhTitle,
    required this.sharhAuthor,
    required this.source,
    required this.totalBayts,
    required this.intro,
    required this.khatimah,
    required this.bayts,
    required this.blocks,
    required this.pages,
  });

  factory SharhBook.fromJson(Map<String, dynamic> json) {
    final baytsJson = json['bayts'] as List<dynamic>;
    final blocksJson = json['blocks'] as Map<String, dynamic>;
    final pagesJson = json['pages'] as Map<String, dynamic>;
    return SharhBook(
      book: json['book'] as String,
      matnTitle: json['matn_title'] as String,
      sharhTitle: json['sharh_title'] as String,
      sharhAuthor: json['sharh_author'] as String?,
      source: json['source'] as String,
      totalBayts: json['total_bayts'] as int,
      intro: json['intro'] as String?,
      khatimah: json['khatimah'] as String?,
      bayts: baytsJson
          .map((e) => SharhBayt.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      blocks: blocksJson.map(
        (k, v) => MapEntry(k, SharhBlock.fromJson(v as Map<String, dynamic>)),
      ),
      pages: pagesJson.map(
        (k, v) => MapEntry(
          int.parse(k),
          (v as List<dynamic>).cast<int>(),
        ),
      ),
    );
  }

  final String book;
  final String matnTitle;
  final String sharhTitle;

  /// اسم مؤلف الشرح؛ قد يكون null (التحفة: مقال الألوكة بلا توقيع)
  /// فتُعرض المصادر حينها بلا اسم مؤلف ولا يُخمَّن اسم.
  final String? sharhAuthor;
  final String source;
  final int totalBayts;

  /// مقدمة الكتاب (الجزرية فقط) وخاتمته (الجزرية فقط).
  final String? intro;
  final String? khatimah;

  final List<SharhBayt> bayts;
  final Map<String, SharhBlock> blocks;

  /// صفحة الـ PDF -> [أول بيت، آخر بيت] فيها.
  final Map<int, List<int>> pages;

  SharhBayt? baytByNumber(int n) {
    for (final bayt in bayts) {
      if (bayt.n == n) return bayt;
    }
    return null;
  }

  /// كل أبيات صفحة PDF معيّنة (بالترتيب). صفحات بلا أبيات
  /// (كمقدمة الشاطبية المطبوعة) تعيد قائمة فارغة.
  List<SharhBayt> baytsForPage(int page) {
    final range = pages[page];
    if (range != null && range.length == 2) {
      final first = range[0];
      final last = range[1];
      return bayts
          .where((b) => b.n >= first && b.n <= last)
          .toList(growable: false);
    }
    return bayts.where((b) => b.p == page).toList(growable: false);
  }

  /// بلوكات شرح صفحة معيّنة: اتحاد refs أبيات الصفحة، كل بلوك
  /// مرة واحدة فقط، بترتيب ظهور الأبيات. البلوك الذي يغطي
  /// أبياتًا في صفحتين يظهر كاملًا في كل صفحة يلامسها.
  List<SharhBlock> blocksForPage(int page) {
    final seen = <String>{};
    final result = <SharhBlock>[];
    for (final bayt in baytsForPage(page)) {
      for (final ref in bayt.refs) {
        if (seen.add(ref)) {
          final block = blocks[ref];
          if (block != null) result.add(block);
        }
      }
    }
    return result;
  }
}

/// ذاكرة مؤقتة: يُحمَّل كل ملف مرة واحدة ويبقى في الذاكرة.
final Map<String, SharhBook> _sharhCache = <String, SharhBook>{};

/// يحمّل شرح متن (بتحميل كسول عند أول استخدام) ويحفظه في الذاكرة.
Future<SharhBook> loadSharh(String bookId) async {
  final cached = _sharhCache[bookId];
  if (cached != null) return cached;
  final asset = sharhAssetForBook[bookId];
  if (asset == null) {
    throw ArgumentError('لا يوجد شرح معروف للكتاب: $bookId');
  }
  final raw = await rootBundle.loadString(asset);
  final book = SharhBook.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  _sharhCache[bookId] = book;
  return book;
}

/// يحمّل شروح المتون الثلاثة كلها (للبحث).
Future<List<SharhBook>> loadAllSharh() async {
  final books = <SharhBook>[];
  for (final bookId in sharhAssetForBook.keys) {
    books.add(await loadSharh(bookId));
  }
  return books;
}

// ---------- تطبيع النص العربي للمطابقة فقط ----------
//
// تُزال التشكيلات والتطويل، وتُتوحَّد أشكال الألف والتاء
// المربوطة والياء، فيوافق البحثُ النصَّ مع التشكيل أو بدونه.
// العرض يبقى دائمًا بالنص الأصلي كما هو.

/// يطبّع نصًا عربيًا للمطابقة: بلا تشكيل ولا تطويل،
/// أ/إ/آ/ٱ ← ا، ة ← ه، ى ← ي، وبلا علامات ترقيم.
String normalizeArabic(String input) {
  final buffer = StringBuffer();
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    final code = ch.codeUnitAt(0);
    // تشكيل وتطويل: يُحذف (تُركيب الحروف لا يتغيّر بلا تشكيل).
    if ((code >= 0x064B && code <= 0x065F) ||
        code == 0x0670 ||
        code == 0x0640) {
      continue;
    }
    switch (ch) {
      case 'أ':
      case 'إ':
      case 'آ':
      case 'ٱ':
        buffer.write('ا');
      case 'ة':
        buffer.write('ه');
      case 'ى':
        buffer.write('ي');
      case '،':
      case '؛':
      case ':':
      case '؟':
      case '!':
      case '.':
      case ',':
      case '(':
      case ')':
      case '«':
      case '»':
      case '"':
      case "'":
      case '-':
      case '/':
        buffer.write(' ');
      default:
        buffer.write(ch);
    }
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// موضع تطابق [query] داخل [original]، بفهارس النص الأصلي
/// (ليُظلَّل الجزء المطابق في العرض). null إن لم يوجد تطابق.
({int start, int end})? findMatchRange(String original, String query) {
  final normalizedQuery = normalizeArabic(query);
  if (normalizedQuery.isEmpty) return null;
  // بناء النص المطبَّع مع خريطة: كل حرف مطبَّع <- فهرسه الأصلي،
  // وبنفس قواعد [normalizeArabic] تمامًا (تشكيل وتطويل يُحذفان،
  // والألفات والتاء والياء تُتوحَّد، والترقيم يصير فراغًا).
  final normalized = StringBuffer();
  final mapping = <int>[];
  for (var i = 0; i < original.length; i++) {
    final ch = original[i];
    final code = ch.codeUnitAt(0);
    if ((code >= 0x064B && code <= 0x065F) ||
        code == 0x0670 ||
        code == 0x0640) {
      continue;
    }
    final mapped = switch (ch) {
      'أ' || 'إ' || 'آ' || 'ٱ' => 'ا',
      'ة' => 'ه',
      'ى' => 'ي',
      '،' ||
      '؛' ||
      ':' ||
      '؟' ||
      '!' ||
      '.' ||
      ',' ||
      '(' ||
      ')' ||
      '«' ||
      '»' ||
      '"' ||
      "'" ||
      '-' ||
      '/' => ' ',
      _ => ch,
    };
    // ضغط الفراغات المتتالية (كما في normalizeArabic): يُبقي
    // أول فراغ فقط مع فهرسه الأصلي.
    if (mapped == ' ' &&
        normalized.isNotEmpty &&
        normalized.toString().endsWith(' ')) {
      continue;
    }
    normalized.write(mapped);
    mapping.add(i);
  }
  final normText = normalized.toString().trim();
  // إزالة فراغ بادئ من الخريطة إن وُجد بعد القصّ.
  var leadingSpaces = 0;
  while (leadingSpaces < normText.length + leadingSpaces &&
      normalized.toString()[leadingSpaces] == ' ') {
    leadingSpaces++;
  }
  final effectiveMapping = mapping.sublist(leadingSpaces);
  final index = normText.indexOf(normalizedQuery);
  if (index < 0) return null;
  final endNorm = index + normalizedQuery.length;
  if (index >= effectiveMapping.length ||
      endNorm - 1 >= effectiveMapping.length) {
    return null;
  }
  return (
    start: effectiveMapping[index],
    end: effectiveMapping[endNorm - 1] + 1,
  );
}

/// نتيجة بحث واحدة في المتون.
class SharhSearchResult {
  const SharhSearchResult({
    required this.bookId,
    required this.matnTitle,
    required this.bayt,
  });

  final String bookId;
  final String matnTitle;
  final SharhBayt bayt;
}

/// يبحث في نصوص أبيات المتون الثلاثة (المطابقة بلا تشكيل)،
/// ويعيد النتائج بترتيب المتون ثم الأبيات. استعلام فارغ = لا نتائج.
List<SharhSearchResult> searchSharhBooks(
  List<SharhBook> books,
  String query,
) {
  final normalizedQuery = normalizeArabic(query);
  if (normalizedQuery.isEmpty) return const <SharhSearchResult>[];
  final results = <SharhSearchResult>[];
  for (final book in books) {
    for (final bayt in book.bayts) {
      if (normalizeArabic(bayt.t).contains(normalizedQuery)) {
        results.add(
          SharhSearchResult(
            bookId: book.book,
            matnTitle: book.matnTitle,
            bayt: bayt,
          ),
        );
      }
    }
  }
  return results;
}
