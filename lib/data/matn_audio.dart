// خريطة صوت المتون: لكل متن وصفحة، ملف الصوت (مقطع أبيات الصفحة) والقارئ.
//
// الملف: `assets/audio/matn-audio.json`، يبنيه سكربت التقسيم من تسجيلات
// المتون الكاملة (الشاطبية بصوت الشيخ عبد الرشيد صوفي، والجزرية والتحفة
// بصوت الشيخ سعد بن سعيد الغامدي — لا يوجد تسجيل للجزرية أو التحفة بصوت
// الصوفي؛ وتسجيلات الشيخ عادل السنيد استُبعدت لأنها تكرر كل بيت 3 مرات).
// مخطط الملف:
//   {"shatibiyyah": {"reciter": "...", "source": "...",
//                     "pages": {"9": {"file": "assets/audio/shatibiyyah/p9.mp3"}, ...}}, ...}
// أرقام الصفحات مطابقة لصفحات الـ PDF المطلقة كما في خرائط الشرح
// (الشاطبية 9–102، الجزرية 1–11، التحفة 13–16).

import 'dart:convert';

import 'package:flutter/services.dart';

/// مقطع صوتي واحد: أبيات صفحة من متن.
class MatnAudioClip {
  const MatnAudioClip({
    required this.file,
    required this.reciter,
    required this.source,
  });

  factory MatnAudioClip.fromJson(
    Map<String, dynamic> json, {
    required String reciter,
    required String source,
  }) {
    return MatnAudioClip(
      file: json['file'] as String,
      reciter: reciter,
      source: source,
    );
  }

  /// مسار الملف داخل assets، مثل `assets/audio/shatibiyyah/p9.mp3`.
  final String file;

  /// اسم القارئ، مثل `الشيخ عبد الرشيد صوفي`.
  final String reciter;

  /// مصدر التسجيل، مثل `IslamHouse — Reading The Text Of Shatabi`.
  final String source;

  /// المسار كما يريده `AssetSource` في audioplayers (بدون بادئة `assets/`).
  String get assetSourcePath =>
      file.startsWith('assets/') ? file.substring('assets/'.length) : file;
}

/// خريطة صوت المتون الثلاثة، محمّلة من `assets/audio/matn-audio.json`.
class MatnAudioMap {
  MatnAudioMap._(this._clips, this._reciters);

  factory MatnAudioMap.fromJson(Map<String, dynamic> json) {
    final clips = <String, Map<int, MatnAudioClip>>{};
    final reciters = <String, String>{};
    for (final entry in json.entries) {
      final matnId = entry.key;
      final matn = entry.value as Map<String, dynamic>;
      final reciter = matn['reciter'] as String? ?? '';
      final source = matn['source'] as String? ?? '';
      reciters[matnId] = reciter;
      final pages = matn['pages'] as Map<String, dynamic>? ?? {};
      final byPage = <int, MatnAudioClip>{};
      for (final page in pages.entries) {
        final pageNo = int.tryParse(page.key);
        if (pageNo == null) continue;
        byPage[pageNo] = MatnAudioClip.fromJson(
          page.value as Map<String, dynamic>,
          reciter: reciter,
          source: source,
        );
      }
      clips[matnId] = byPage;
    }
    return MatnAudioMap._(clips, reciters);
  }

  static Future<MatnAudioMap>? _cached;

  /// تحميل الخريطة مع تخزين مؤقت مشترك (تُحمّل مرة واحدة فقط).
  static Future<MatnAudioMap> loadCached() {
    _cached ??= rootBundle
        .loadString('assets/audio/matn-audio.json')
        .then((s) => MatnAudioMap.fromJson(json.decode(s) as Map<String, dynamic>));
    return _cached!;
  }

  /// لأغراض الاختبار فقط: إعادة ضبط التخزين المؤقت.
  static void resetCacheForTest() {
    _cached = null;
  }

  final Map<String, Map<int, MatnAudioClip>> _clips;
  final Map<String, String> _reciters;

  /// مقطع صوت صفحة [page] من متن [matnId]، أو null إن لم يوجد.
  MatnAudioClip? clipFor(String matnId, int page) => _clips[matnId]?[page];

  /// هل توجد صفحة صوتية لـ [matnId] و[page]؟
  bool hasAudio(String matnId, int page) => clipFor(matnId, page) != null;

  /// كل الصفحات التي لها صوت في متن [matnId]، مرتبة.
  List<int> pagesFor(String matnId) {
    final pages = _clips[matnId]?.keys.toList() ?? <int>[];
    pages.sort();
    return pages;
  }

  /// القارئ المعتمد لمتن [matnId]، أو '' إن لم يوجد.
  String reciterFor(String matnId) => _reciters[matnId] ?? '';

  /// كل المتون التي لها صوت.
  List<String> get matnIds => _clips.keys.toList()..sort();
}
