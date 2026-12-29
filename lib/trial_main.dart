// رَتِّل-تجريبي: الجزء الأول من مصحف ورش فقط + «الشواهد».
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:pdfx/pdfx.dart';
import 'screens/shawahid_sheet.dart';

void main() => runApp(const TrialApp());

class TrialApp extends StatelessWidget {
  const TrialApp({super.key});
  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    return MaterialApp(
      title: 'رَتِّل-تجريبي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green, secondary: const Color(0xFF00897B)),
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white, centerTitle: true),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.dark),
        appBarTheme: const AppBarTheme(centerTitle: true),
      ),
      home: const TrialReader(),
    );
  }
}

class TrialReader extends StatefulWidget {
  const TrialReader({super.key});
  @override
  State<TrialReader> createState() => _TrialReaderState();
}

class _TrialReaderState extends State<TrialReader> {
  static const int totalPages = 21;
  final PageController _controller = PageController();
  PdfDocument? _doc;
  final Map<int, Future<Uint8List?>> _renders = {};
  int _page = 1;

  @override
  void initState() {
    super.initState();
    PdfDocument.openAsset('assets/trial/warsh-juz1.pdf').then((doc) {
      if (mounted) setState(() => _doc = doc);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _doc?.close();
    super.dispose();
  }

  Future<Uint8List?> _render(int page) => _renders.putIfAbsent(page, () async {
        final doc = _doc;
        if (doc == null) return null;
        final pdfPage = await doc.getPage(page);
        try {
          final image = await pdfPage.render(
            width: pdfPage.width * 3,
            height: pdfPage.height * 3,
            format: PdfPageImageFormat.png,
            backgroundColor: '#FFFFFF',
          );
          return image?.bytes;
        } finally {
          await pdfPage.close();
        }
      });

  void _go(int page) => _controller.animateToPage(
        page.clamp(1, totalPages) - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );

  @override
  Widget build(BuildContext context) {
    final surah = _page == 1 ? 'الفاتحة' : 'البقرة';
    return Scaffold(
      appBar: AppBar(
        title: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('سورة $surah', style: const TextStyle(height: 1.05)),
          const Text('(ورش عن نافع)', style: TextStyle(fontSize: 11.5, height: 1.05)),
        ]),
        actions: [
          TextButton(
            onPressed: () => showShawahidSheet(context, bookId: 'warsh', bookTitle: 'ورش عن نافع', page: _page),
            child: const Text('الشواهد',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFFFE69B))),
          ),
        ],
      ),
      body: _doc == null
          ? const Center(child: CircularProgressIndicator())
          : PageView.builder(
              controller: _controller,
              itemCount: totalPages,
              onPageChanged: (i) => setState(() => _page = i + 1),
              itemBuilder: (context, index) => FutureBuilder<Uint8List?>(
                future: _render(index + 1),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  return InteractiveViewer(
                    maxScale: 4,
                    child: Center(child: Image.memory(snapshot.data!, fit: BoxFit.contain, width: double.infinity)),
                  );
                },
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            tooltip: 'الصفحة التالية',
            onPressed: _page < totalPages ? () => _go(_page + 1) : null,
          ),
          Text('صفحة $_page من $totalPages'),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios),
            tooltip: 'الصفحة السابقة',
            onPressed: _page > 1 ? () => _go(_page - 1) : null,
          ),
        ]),
      ),
    );
  }
}
