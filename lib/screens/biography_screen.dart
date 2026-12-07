// شاشة السيرة الذاتية: نص كامل قابل للتمرير، الاسم والصفة
// في الأعلى، وسطر المصدر في النهاية.

import 'package:flutter/material.dart';

import '../data/bios.dart';

class BiographyScreen extends StatelessWidget {
  const BiographyScreen({super.key, required this.bio});

  final Biography bio;

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    const gold = Color(0xFFC9A227);
    return Scaffold(
      appBar: AppBar(title: Text(bio.name)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    bio.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: green,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: gold,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    bio.role,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              bio.text,
              style: const TextStyle(fontSize: 17, height: 1.9),
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 8),
            const Text(
              'المصدر:',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: green,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              bio.source,
              style: const TextStyle(
                fontSize: 14,
                height: 1.8,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              bio.sourceUrl,
              style: const TextStyle(fontSize: 14, color: Colors.black54),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
            ),
          ],
        ),
      ),
    );
  }
}
