import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:home_widget/home_widget.dart';

import 'data/books.dart';
import 'screens/home_screen.dart';
import 'screens/reader_screen.dart';

/// مفتاح التنقل العام: يسمح بفتح قارئ من رابط الودجت حتى بعد
/// تشغيل التطبيق من خارج واجهته.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() {
  runApp(const MushafApp());
  _listenForWidgetTaps();
}

/// يستمع لنقرات الودجت (أثناء التشغيل وعند الإطلاق منه) ويفتح
/// المكان المطلوب: `mushaf://open?book=<id>&page=<n>`.
void _listenForWidgetTaps() {
  unawaited(
    HomeWidget.initiallyLaunchedFromHomeWidget().then(_openWidgetUri).catchError(
      (_) => null,
    ),
  );
  HomeWidget.widgetClicked.listen(_openWidgetUri);
}

void _openWidgetUri(Uri? uri) {
  if (uri == null) return;
  final bookId = uri.queryParameters['book'];
  final page = int.tryParse(uri.queryParameters['page'] ?? '');
  if (bookId == null || page == null) return;
  final book = findBook(bookId);
  if (book == null) return;
  // قد تأتي النقرة قبل اكتمال بناء المتصفح؛ نؤجل قليلًا عند الحاجة.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(book: book, initialPage: page),
      ),
    );
  });
}

class MushafApp extends StatelessWidget {
  const MushafApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مصاحف القراءات العشر',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0B6B4F),
          primary: const Color(0xFF0B6B4F),
          secondary: const Color(0xFFC9A227),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F3E8),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0B6B4F),
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
        fontFamily: null,
      ),
      home: const HomeScreen(),
    );
  }
}
