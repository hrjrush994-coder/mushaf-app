// تنبيه انتهاء شهادة التطبيق (AltStore).
//
// التطبيق المثبَّت عبر AltStore بشهادة Apple ID مجانية يتوقف بعد 7 أيام
// إن لم تُجدَّد الشهادة. يقرأ التطبيق تاريخ انتهاء ملف التوقيع الخاص به
// (embedded.mobileprovision) عبر قناة أصلية، ويحذّر قبل انتهائها بيومين.
// إن غاب الملف (المحاكي، أو بيئة بلا توقيع) يفشل بصمت ولا يظهر شيء.

import 'package:flutter/services.dart';

class CertExpiry {
  static const MethodChannel _channel = MethodChannel('mushaf/cert');

  /// تاريخ انتهاء شهادة التوقيع الحالية، أو null إن تعذّرت قراءته.
  static Future<DateTime?> fetchExpiry() async {
    try {
      final String? iso = await _channel.invokeMethod<String>('expiryDate');
      if (iso == null) return null;
      return DateTime.tryParse(iso);
    } catch (_) {
      return null;
    }
  }

  /// هل يجب التحذير؟ أي: بقي يومان أو أقل على الانتهاء (أو انتهت فعلًا).
  static bool shouldWarn(DateTime expiry, DateTime now) {
    return expiry.difference(now) <= const Duration(days: 2);
  }

  /// عدد الأيام الكاملة المتبقية (قد يكون سالبًا إن انتهت).
  static int daysLeft(DateTime expiry, DateTime now) {
    return expiry.difference(now).inDays;
  }
}
