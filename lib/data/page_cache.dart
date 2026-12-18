// ذاكرة صفحات مصيَّرة على القرص: كل صفحة تُصيَّر مرة واحدة
// (تصيير PDF + إعادة صياغة التكبير) ثم تُحفظ صورتها JPEG في
// مجلد دعم التطبيق، فتُفتح في المرات التالية فورًا بلا تصيير
// ولا انتظار. أبلغ يوسف 2026-12-12 أن مؤشر التحميل يظهر عند
// فتح سورة/رواية/علامة رغم أن كل البيانات محلية، وأقرّ أن
// استهلاك مساحة إضافية مقبول مقابل السلاسة.
//
// المفتاح يشمل وضع التكبير وخياري العرض (لون الخلفية
// `page_bg_yellow` وإظهار الكلمات المفتاحية
// `keywords_shown`): كل تركيبة صورة مختلفة، فلا تظهر نسخة
// قديمة بعد تغيير الإعداد. رقم النسخة في اسم المجلد: عند
// تغيير خط التصيير/التكبير مستقبلًا يُرفع الرقم فتُهمل
// الصور القديمة (v2: الإطار الأسود المنحني بلا إطار أخضر
// ولا سطر إسلام ويب).

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'enlarged_text.dart';

class PageDiskCache {
  static const String _dirName = 'page_cache_v2';

  static Directory? _dir;
  static Future<Directory?>? _dirFuture;

  static Future<Directory?> _cacheDir() {
    return _dirFuture ??= () async {
      try {
        final base = await getApplicationSupportDirectory();
        final dir = Directory('${base.path}/$_dirName');
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
        _dir = dir;
        return dir;
      } catch (_) {
        return null;
      }
    }();
  }

  /// اسم ملف الصفحة بحسب وضعها: عادية `p`، أو مكبَّرة
  /// `e` + الخلفية (`y` أصفر فاتح / `w` أبيض) + الكلمات
  /// المفتاحية (`k` ظاهرة / `n` مخفية).
  static String _fileName(
    String bookId,
    int page,
    bool enlarged,
    PageRenderOptions options,
  ) {
    if (!enlarged) return '${bookId}_${page}_p.jpg';
    final bg = options.yellowBackground ? 'y' : 'w';
    final kw = options.keywordsShown ? 'k' : 'n';
    return '${bookId}_${page}_e$bg$kw.jpg';
  }

  static Future<PageRenderOptions> _options(
    bool enlarged,
    bool? yellowBackground,
    bool? keywordsShown,
  ) async {
    if (!enlarged) return const PageRenderOptions();
    if (yellowBackground != null && keywordsShown != null) {
      return PageRenderOptions(
        yellowBackground: yellowBackground,
        keywordsShown: keywordsShown,
      );
    }
    final loaded = await PageRenderOptionsStore.load();
    return PageRenderOptions(
      yellowBackground: yellowBackground ?? loaded.yellowBackground,
      keywordsShown: keywordsShown ?? loaded.keywordsShown,
    );
  }

  /// صورة الصفحة المحفوظة على القرص، أو null إن لم تُصيَّر بعد.
  /// خيارا العرض يُقرآن من SharedPreferences إن لم يُمرَّرا.
  static Future<Uint8List?> read(
    String bookId,
    int page, {
    required bool enlarged,
    bool? yellowBackground,
    bool? keywordsShown,
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return null;
      final options = await _options(enlarged, yellowBackground, keywordsShown);
      final file =
          File('${dir.path}/${_fileName(bookId, page, enlarged, options)}');
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  /// يحفظ صورة صفحة مصيَّرة؛ الفشل صامت (الذاكرة تحسين لا شرط).
  static Future<void> write(
    String bookId,
    int page,
    Uint8List bytes, {
    required bool enlarged,
    bool? yellowBackground,
    bool? keywordsShown,
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return;
      final options = await _options(enlarged, yellowBackground, keywordsShown);
      final file =
          File('${dir.path}/${_fileName(bookId, page, enlarged, options)}');
      // كتابة ذرّية تقريبًا: ملف مؤقت ثم إعادة تسمية، حتى لا
      // يقرأ فتحٌ متزامن ملفًا نصف مكتوب.
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // تجاهل: الصفحة ستُصيَّر من جديد عند الحاجة.
    }
  }
}
