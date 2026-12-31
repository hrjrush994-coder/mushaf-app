// ذاكرة صفحات مصيَّرة على القرص: كل صفحة تُصيَّر مرة واحدة
// (تصيير PDF + إعادة صياغة التكبير) ثم تُحفظ صورتها في
// مجلد دعم التطبيق، فتُفتح في المرات التالية فورًا بلا تصيير
// ولا انتظار. أبلغ يوسف 2026-12-12 أن مؤشر التحميل يظهر عند
// فتح سورة/رواية/علامة رغم أن كل البيانات محلية، وأقرّ أن
// استهلاك مساحة إضافية مقبول مقابل السلاسة.
//
// المفتاح يشمل وضع التكبير وخيار الكلمات المفتاحية
// (`keywords_shown`): كل تركيبة صورة مختلفة، فلا تظهر نسخة
// قديمة بعد تغيير الإعداد. الخلفية بيضاء دائمًا فلا لون في
// المفتاح. رقم النسخة في اسم المجلد: عند تغيير خط
// التصيير/التكبير مستقبلًا يُرفع الرقم فتُهمل الصور القديمة
// وتُحذف (v7: إصلاح كشف صندوق ورش الذي قصّ آيات صفحات
// كاملة مثل 235 — صور v6 المكسورة على الجهاز لا تُقرأ
// أبدًا وتُحذف عند أول استعمال؛ v6 كان قالب العرض
// المعتمَد 3633/6058 بخطَّي الكلمات المفتاحية المتوازيين
// وتصيير 2480).

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'enlarged_text.dart';

class PageDiskCache {
  /// نسخة ذاكرة الصفحات الحالية (في اسم المجلد).
  static const String cacheVersion = 'v8';
  static const String _dirName = 'page_cache_$cacheVersion';

  /// مجلدات النسخ السابقة: تُحذف عند أول استعمال حتى لا
  /// تبقى صور قديمة (ملونة الخلفية أو غير متساوية الإطار)
  /// على القرص ولا تُقرأ أبدًا.
  static const List<String> _legacyDirNames = <String>[
    'page_cache_v7',
    'page_cache_v2',
    'page_cache_v3',
    'page_cache_v4',
    'page_cache_v5',
    'page_cache_v6',
  ];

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
        // تنظيف النسخ القديمة مرة واحدة (أفضل جهد: الفشل
        // لا يمنع استعمال الذاكرة الحالية).
        for (final legacy in _legacyDirNames) {
          try {
            final old = Directory('${base.path}/$legacy');
            if (await old.exists()) {
              await old.delete(recursive: true);
            }
          } catch (_) {
            // تبقى على القرص مهملة: لا تُقرأ أبدًا.
          }
        }
        return dir;
      } catch (_) {
        return null;
      }
    }();
  }

  /// اسم ملف الصفحة بحسب وضعها: عادية `p`، أو مكبَّرة
  /// `e` + الكلمات المفتاحية (`k` ظاهرة / `n` مخفية).
  /// لا لون في الاسم: الصفحة بيضاء دائمًا.
  static String fileNameFor(
    String bookId,
    int page,
    bool enlarged,
    PageRenderOptions options,
  ) {
    // khalaf/khallad بقيا بمعرّفيهما لمذهب أبي الفتح فارس
    // لكن ملفيهما تغيّرا؛ اسم ذاكرة مختلف حتى لا تُقرأ
    // صور الصفحات القديمة المحفوظة على الجهاز أبدًا.
    final cacheId = switch (bookId) {
      'khalaf' => 'khalaf-fath',
      'khallad' => 'khallad-fath',
      _ => bookId,
    };
    if (!enlarged) return '${cacheId}_${page}_p.jpg';
    final kw = options.keywordsShown ? 'k' : 'n';
    return '${cacheId}_${page}_e$kw.jpg';
  }

  static Future<PageRenderOptions> _options(
    bool enlarged,
    bool? keywordsShown,
  ) async {
    if (!enlarged) return const PageRenderOptions();
    if (keywordsShown != null) {
      return PageRenderOptions(keywordsShown: keywordsShown);
    }
    return PageRenderOptionsStore.load();
  }

  /// صورة الصفحة المحفوظة على القرص، أو null إن لم تُصيَّر بعد.
  /// خيار الكلمات المفتاحية يُقرأ من SharedPreferences إن
  /// لم يُمرَّر.
  static Future<Uint8List?> read(
    String bookId,
    int page, {
    required bool enlarged,
    bool? keywordsShown,
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return null;
      final options = await _options(enlarged, keywordsShown);
      final file =
          File('${dir.path}/${fileNameFor(bookId, page, enlarged, options)}');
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
    bool? keywordsShown,
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return;
      final options = await _options(enlarged, keywordsShown);
      final file =
          File('${dir.path}/${fileNameFor(bookId, page, enlarged, options)}');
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
