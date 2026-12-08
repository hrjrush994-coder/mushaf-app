// اختبارات صوت المتون (v2.4): خريطة الصوت وزرار الاستماع.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/data/matn_audio.dart';
import 'package:mushaf/screens/listen_button.dart';

class _FakePlayer implements MatnAudioPlayer {
  final played = <String>[];
  final rates = <double>[];
  final repeats = <bool>[];
  int pauses = 0;
  int stops = 0;
  final _controller = StreamController<bool>.broadcast();

  @override
  Stream<bool> get onPlayingChanged => _controller.stream;

  @override
  Future<void> play(String assetSourcePath) async {
    played.add(assetSourcePath);
    _controller.add(true);
  }

  @override
  Future<void> pause() async {
    pauses++;
    _controller.add(false);
  }

  @override
  Future<void> stop() async {
    stops++;
    _controller.add(false);
  }

  @override
  Future<void> setPlaybackRate(double rate) async {
    rates.add(rate);
  }

  @override
  Future<void> setRepeatOne(bool enabled) async {
    repeats.add(enabled);
  }

  @override
  void dispose() {
    _controller.close();
  }
}

MatnAudioMap _fixtureMap() {
  return MatnAudioMap.fromJson({
    'shatibiyyah': {
      'reciter': 'الشيخ عبد الرشيد صوفي',
      'source': 'IslamHouse',
      'pages': {
        '9': {'file': 'assets/audio/shatibiyyah/p9.mp3'},
        '16': {'file': 'assets/audio/shatibiyyah/p16.mp3'},
      },
    },
    'jazariyyah': {
      'reciter': 'الشيخ سعد بن سعيد الغامدي',
      'source': 'IslamHouse',
      'pages': {
        '1': {'file': 'assets/audio/jazariyyah/p1.mp3'},
      },
    },
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('خريطة صوت المتون', () {
    test('تحليل الخريطة: القارئ والمصدر ومسار الملف', () {
      final map = _fixtureMap();
      final clip = map.clipFor('shatibiyyah', 9)!;
      expect(clip.file, 'assets/audio/shatibiyyah/p9.mp3');
      expect(clip.reciter, 'الشيخ عبد الرشيد صوفي');
      expect(clip.source, 'IslamHouse');
      expect(clip.assetSourcePath, 'audio/shatibiyyah/p9.mp3');
      expect(map.reciterFor('jazariyyah'), 'الشيخ سعد بن سعيد الغامدي');
      expect(map.hasAudio('shatibiyyah', 10), isFalse);
      expect(map.pagesFor('shatibiyyah'), [9, 16]);
      expect(map.matnIds, ['jazariyyah', 'shatibiyyah']);
    });

    test('الخريطة المضمّنة: كل صفحة من صفحات المتون لها مقطع صوتي', () async {
      final raw = await rootBundle.loadString('assets/audio/matn-audio.json');
      final map = MatnAudioMap.fromJson(
        json.decode(raw) as Map<String, dynamic>,
      );
      // الشاطبية: صفحات 9–102 (94 صفحة) بصوت الصوفي.
      expect(map.reciterFor('shatibiyyah'), contains('عبد الرشيد صوفي'));
      expect(
        map.pagesFor('shatibiyyah'),
        List<int>.generate(94, (i) => i + 9),
      );
      // الجزرية: صفحات 1–11 بصوت الغامدي (لا يوجد تسجيل للصوفي؛
      // تسجيلات السنيد استُبعدت لأنها تكرر كل بيت 3 مرات).
      expect(map.reciterFor('jazariyyah'), contains('سعد بن سعيد الغامدي'));
      expect(map.pagesFor('jazariyyah'), List<int>.generate(11, (i) => i + 1));
      // التحفة: صفحات 13–16 بصوت الغامدي.
      expect(map.reciterFor('tuhfa'), contains('سعد بن سعيد الغامدي'));
      expect(map.pagesFor('tuhfa'), [13, 14, 15, 16]);
      // كل الملفات داخل assets/audio/.
      for (final matn in ['shatibiyyah', 'jazariyyah', 'tuhfa']) {
        for (final page in map.pagesFor(matn)) {
          final clip = map.clipFor(matn, page)!;
          expect(clip.file, startsWith('assets/audio/$matn/p$page.mp3'));
          expect(clip.reciter, isNotEmpty);
          expect(clip.source, isNotEmpty);
        }
      }
    });
  });

  group('زرار الاستماع', () {
    testWidgets('يظهر أيقونة سماعة ويشغّل ثم يوقف', (tester) async {
      final player = _FakePlayer();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                MatnListenButton(
                  matnId: 'shatibiyyah',
                  page: 9,
                  audioMap: _fixtureMap(),
                  player: player,
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.headphones), findsOneWidget);
      await tester.tap(find.byIcon(Icons.headphones));
      await tester.pumpAndSettle();
      expect(player.played, ['audio/shatibiyyah/p9.mp3']);
      expect(find.byIcon(Icons.pause), findsOneWidget);
      // الإيقاف من داخل ورقة المشغّل (الورقة مودال فبتحجب الشريط العلوي).
      await tester.tap(find.byIcon(Icons.pause_circle_filled));
      await tester.pump();
      expect(player.pauses, 1);
      expect(find.byIcon(Icons.headphones), findsOneWidget);
    });

    testWidgets('تقليب الصفحة يوقف المقطع الحالي', (tester) async {
      final player = _FakePlayer();
      Widget build(int page) => MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  MatnListenButton(
                    matnId: 'shatibiyyah',
                    page: page,
                    audioMap: _fixtureMap(),
                    player: player,
                  ),
                ],
              ),
            ),
          );
      await tester.pumpWidget(build(9));
      await tester.tap(find.byIcon(Icons.headphones));
      await tester.pump();
      expect(player.played, ['audio/shatibiyyah/p9.mp3']);
      await tester.pumpWidget(build(16));
      await tester.pump();
      expect(player.stops, 1);
    });

    testWidgets('لا يظهر الزرار إن لم يكن للصفحة مقطع صوتي', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                MatnListenButton(
                  matnId: 'shatibiyyah',
                  page: 10,
                  audioMap: _fixtureMap(),
                  player: _FakePlayer(),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(IconButton), findsNothing);
    });
  });

  group('مشغّل الصوت (السرعة والتكرار)', () {
    Future<void> openSheet(WidgetTester tester, _FakePlayer player) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                MatnListenButton(
                  matnId: 'shatibiyyah',
                  page: 9,
                  audioMap: _fixtureMap(),
                  player: player,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byIcon(Icons.headphones));
      await tester.pumpAndSettle();
    }

    testWidgets('الضغط على الاستماع يفتح المشغّل بسرعاته وزرار التكرار',
        (tester) async {
      final player = _FakePlayer();
      await openSheet(tester, player);
      expect(find.text('الشاطبية — صفحة 9'), findsOneWidget);
      expect(find.text('القارئ: الشيخ عبد الرشيد صوفي'), findsOneWidget);
      for (final label in ['0.75x', '1x', '1.25x', '1.5x', '2x']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('تكرار المقطع'), findsOneWidget);
      expect(find.byIcon(Icons.pause_circle_filled), findsOneWidget);
      // السرعة الافتراضية 1x محددة.
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1x'))
            .selected,
        isTrue,
      );
      // التكرار مغلق افتراضيًا: لا شارة "1".
      expect(find.byKey(const Key('repeat-one-badge')), findsNothing);
    });

    testWidgets('اختيار سرعة يطبّقها على المشغّل ويحدّدها', (tester) async {
      final player = _FakePlayer();
      await openSheet(tester, player);
      // عند بدء التشغيل طُبّقت السرعة الافتراضية 1.0.
      expect(player.rates, [1.0]);
      expect(player.repeats, [false]);
      await tester.tap(find.text('1.5x'));
      await tester.pump();
      expect(player.rates, [1.0, 1.5]);
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1.5x'))
            .selected,
        isTrue,
      );
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '1x'))
            .selected,
        isFalse,
      );
    });

    testWidgets('زرار التكرار يفعّل التكرار ويظهر شارة "1" ثم يلغيه',
        (tester) async {
      final player = _FakePlayer();
      await openSheet(tester, player);
      await tester.tap(find.text('تكرار المقطع'));
      await tester.pump();
      expect(player.repeats, [false, true]);
      expect(find.byKey(const Key('repeat-one-badge')), findsOneWidget);
      await tester.tap(find.text('تكرار المقطع'));
      await tester.pump();
      expect(player.repeats, [false, true, false]);
      expect(find.byKey(const Key('repeat-one-badge')), findsNothing);
    });

    testWidgets('إغلاق المشغّل لا يوقف الصوت', (tester) async {
      final player = _FakePlayer();
      await openSheet(tester, player);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('السرعة'), findsNothing);
      expect(player.stops, 0);
      expect(find.byIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('تقليب الصفحة يغلق المشغّل ويوقف المقطع', (tester) async {
      final player = _FakePlayer();
      Widget build(int page) => MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: [
                  MatnListenButton(
                    matnId: 'shatibiyyah',
                    page: page,
                    audioMap: _fixtureMap(),
                    player: player,
                  ),
                ],
              ),
            ),
          );
      await tester.pumpWidget(build(9));
      await tester.tap(find.byIcon(Icons.headphones));
      await tester.pumpAndSettle();
      expect(find.text('السرعة'), findsOneWidget);
      await tester.pumpWidget(build(16));
      await tester.pumpAndSettle();
      expect(player.stops, 1);
      expect(find.text('السرعة'), findsNothing);
    });
  });
}
