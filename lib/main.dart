import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const MushafApp());
}

class MushafApp extends StatelessWidget {
  const MushafApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مصاحف القراءات العشر',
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
