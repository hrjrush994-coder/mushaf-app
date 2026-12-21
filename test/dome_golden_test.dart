import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mushaf/screens/reader_screen.dart';

void main() {
  testWidgets('semicircle dome base sits on blue top line of bottom bar',
      (tester) async {
    tester.view.physicalSize = const Size(780, 360);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFF0E2447),
                    border: Border(
                      top: BorderSide(color: Color(0xFF6FB1E8), width: 2),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Icon(Icons.zoom_in, color: Color(0xFFD9A441)),
                      Icon(Icons.zoom_out, color: Color(0xFFD9A441)),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 47,
                child: Center(
                  child: Material(
                    color: const Color(0xFFD9A441),
                    elevation: 3,
                    clipBehavior: Clip.antiAlias,
                    shape: const SemicircleDomeBorder(),
                    child: const SizedBox(
                      width: 56,
                      height: 28,
                      child: Align(
                        alignment: Alignment(0, 0.55),
                        child: Icon(
                          Icons.keyboard_arrow_up,
                          color: Color(0xFF081A33),
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/dome_bottom_bar.png'),
    );
  });
}
