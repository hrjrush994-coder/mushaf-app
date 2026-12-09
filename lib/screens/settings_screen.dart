// شاشة الإعدادات: خيار "عند فتح التطبيق"، ولمحة عن التطبيق،
// ومصادر المصاحف والمتون وشروح المتون.

import 'package:flutter/material.dart';

import '../data/enlarged_text.dart';
import '../data/launch_mode.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  LaunchMode _mode = LaunchMode.home;
  bool _loaded = false;

  // تكبير نص مصحف ورش — الجزء 18 (تجريبي، الافتراضي مفعّل).
  bool _enlarged = true;

  @override
  void initState() {
    super.initState();
    LaunchModeStore.get().then((mode) {
      if (mounted) {
        setState(() {
          _mode = mode;
          _loaded = true;
        });
      }
    });
    EnlargedTextStore.get().then((value) {
      if (mounted) setState(() => _enlarged = value);
    });
  }

  Future<void> _setMode(LaunchMode mode) async {
    setState(() => _mode = mode);
    await LaunchModeStore.set(mode);
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF0B6B4F);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('عند فتح التطبيق'),
          Card(
            child: RadioGroup<LaunchMode>(
              groupValue: _loaded ? _mode : null,
              onChanged: (mode) {
                if (mode != null) _setMode(mode);
              },
              child: const Column(
                children: [
                  RadioListTile<LaunchMode>(
                    title: Text('فتح آخر موضع'),
                    subtitle: Text(
                      'يفتح التطبيق على آخر مصحف أو متن قُرئ، وعلى صفحته.',
                    ),
                    value: LaunchMode.last,
                    activeColor: green,
                  ),
                  Divider(height: 1),
                  RadioListTile<LaunchMode>(
                    title: Text('فتح الشاشة الرئيسية'),
                    subtitle: Text(
                      'يفتح التطبيق دائمًا على قائمة المصاحف والمتون.',
                    ),
                    value: LaunchMode.home,
                    activeColor: green,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('تكبير نص المصحف (تجريبي)'),
          Card(
            child: SwitchListTile(
              title: const Text('تكبير نص مصحف ورش — الجزء 18'),
              subtitle: const Text(
                'يكبّر نص صفحات الجزء الثامن عشر من مصحف ورش مع بقاء الإطار الأخضر، لتسهيل القراءة. أوقفها للعودة للعرض العادي.',
              ),
              value: _enlarged,
              activeThumbColor: green,
              onChanged: (value) async {
                setState(() => _enlarged = value);
                await EnlargedTextStore.set(value);
              },
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('لمحة عن التطبيق'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'تطبيق مصاحف القراءات العشر: واحد وعشرون مصحفًا بروايات القراءات العشر، مع قسم المتون: متن الشاطبية، والمقدمة الجزرية، وتحفة الأطفال، وشروحها، لتيسير قراءة القرآن الكريم ومدارسة علم القراءات والتجويد.',
                style: TextStyle(fontSize: 16, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر المصاحف'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'المصاحف الواحد والعشرون مأخوذة من موقع إسلام ويب — صفحة القراءات العشر:\nislamweb.net/ar/rewayat/القراءات-العشر',
                style: TextStyle(fontSize: 15, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'متن الشاطبية (حرز الأماني ووجه التهاني في القراءات السبع)، والمقدمة الجزرية، وتحفة الأطفال — من نسخ مطبوعة معتمدة.',
                style: TextStyle(fontSize: 15, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر شروح المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الوافي في شرح الشاطبية — عبد الفتاح القاضي — المكتبة الشاملة:\nshamela.ws/book/38075',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'فتح ذي الجلال في شرح تحفة الأطفال — موقع الألوكة:\nalukah.net/literature_language/0/36192',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'المنح الفكرية في شرح المقدمة الجزرية — ملا علي القاري — موقع ذهبي (مرآة الشاملة):\nthahabi.org/book/21890',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر السير الذاتية'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'معرفة القراء الكبار على الطبقات والأعصار — شمس الدين الذهبي — المكتبة الشاملة:\nshamela.ws/book/8349',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'غاية النهاية في طبقات القراء — ابن الجزري — المكتبة الشاملة:\nshamela.ws/book/30040',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const _SectionTitle('مصادر صوت المتون'),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'متن الشاطبية: قراءة الشيخ عبد الرشيد صوفي — سلسلة «قراءة متن الشاطبية» — موقع إسلام هاوس (IslamHouse).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'المقدمة الجزرية: قراءة الشيخ سعد بن سعيد الغامدي — «متن المقدمة الجزرية» — أرشيف الإنترنت (archive.org).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'تحفة الأطفال: قراءة الشيخ سعد بن سعيد الغامدي — «متن تحفة الأطفال» — أرشيف الإنترنت (archive.org).',
                    style: TextStyle(fontSize: 15, height: 1.8),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Color(0xFF0B6B4F),
        ),
      ),
    );
  }
}
