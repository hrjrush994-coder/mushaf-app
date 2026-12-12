// ذاكرة صفحات مصيَّرة على القرص: كل صفحة تُصيَّر مرة واحدة
// (تصيير PDF + إعادة صياغة التكبير) ثم تُحفظ صورتها JPEG في
// مجلد دعم التطبيق، فتُفتح في المرات التالية فورًا بلا تصيير
// ولا انتظار. أبلغ يوسف 2026-12-12 أن مؤشر التحميل يظهر عند
// فتح سورة/رواية/علامة رغم أن كل البيانات محلية، وأقرّ أن
// استهلاك مساحة إضافية مقبول مقابل السلاسة.
//
// المفتاح يشمل وضع التكبير: الصفحة المكبَّرة وغير المكبَّرة
// صورتان مختلفتان. رقم النسخة في اسم المجلد: عند تغيير خط
// التصيير/التكبير مستقبلًا يُرفع الرقم فتُهمل الصور القديمة.

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

class PageDiskCache {
  static const String _dirName = 'page_cache_v1';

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

  static String _fileName(String bookId, int page, bool enlarged) =>
      '${bookId}_${page}_${enlarged ? 'e' : 'p'}.jpg';

  /// صورة الصفحة المحفوظة على القرص، أو null إن لم تُصيَّر بعد.
  static Future<Uint8List?> read(
    String bookId,
    int page, {
    required bool enlarged,
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return null;
      final file = File('${dir.path}/${_fileName(bookId, page, enlarged)}');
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
  }) async {
    try {
      final dir = _dir ?? await _cacheDir();
      if (dir == null) return;
      final file = File('${dir.path}/${_fileName(bookId, page, enlarged)}');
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
