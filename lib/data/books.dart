// بيانات كتب التطبيق: مصاحف القراءات العشر (25 مصحفًا) والمتون (3 متون).
//
// حمزة بمذهبين (أبي الفتح فارس / أبي الحسن طاهر بن غلبون)،
// ولكل مذهب خلف وخلاد؛ والكسائي بمذهبين في إمالة هاء
// التأنيث وقفًا، ولكل مذهب أبو الحارث والدوري (أربعة
// مصاحف). المعرّفات القديمة khalaf/khallad باقية لمذهب
// أبي الفتح فارس، فعلامات الحفظ والاستئناف والتثبيت
// المحفوظة من الإصدارات السابقة تفتح المذهب نفسه بلا ترحيل.
//
// المصاحف كلها على ترقيم المصحف المدني (604 صفحات) ففهرس السور والأجزاء
// في [surahs.dart] ينطبق عليها جميعًا.
// فهارس أبواب المتون مأخوذة من الملفات نفسها ومراجعة بابًا بابًا
// على صفحات الـ PDF (2026-12-12، بعد بلاغ يوسف أن باب هاء
// الكناية يفتح الصفحة التي قبله): الشاطبية صفحتها المطبوعة + 8
// = صفحة الـ PDF (فهرسها المطبوع في آخر الكتاب)، وكل عنوان باب
// شوهد على صفحته؛ والجزرية والتحفة عناوين أبوابهما ظاهرة على
// الصفحات نفسها وكلها مطابقة.

class Chapter {
  const Chapter({required this.title, required this.page});

  final String title;

  /// رقم الصفحة في ملف الـ PDF (يبدأ من 1).
  final int page;
}

class Book {
  const Book({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.asset,
    required this.totalPages,
    this.startPage = 1,
    this.firstPage = 1,
    int? lastPage,
    this.isMushaf = true,
    this.chapters = const <Chapter>[],
  }) : lastPage = lastPage ?? totalPages;

  /// معرّف ثابت يُستخدم في مفاتيح الحفظ (الاستئناف والإشارات).
  final String id;

  /// الاسم الظاهر، مثل: قالون عن نافع.
  final String title;

  /// سطر تعريفي، مثل: القارئ: نافع المدني.
  final String subtitle;

  /// مسار الملف داخل assets.
  final String asset;

  final int totalPages;

  /// الصفحة التي يُفتح عليها الكتاب أول مرة (قبل أي استئناف).
  final int startPage;

  /// أول صفحة قابلة للقراءة في هذا الكتاب وآخرها (أرقام مطلقة
  /// في ملف الـ PDF). الافتراضي: الكتاب كله 1..totalPages.
  /// الجزرية والتحفة تشتركان في ملف واحد، فنطاق كلٍّ منهما
  /// يقصّ الصفحات التي لا تخصّه (صفحة 12 جدول ملحق ليست متنًا).
  final int firstPage;
  final int lastPage;

  /// عدد الصفحات القابلة للقراءة (lastPage - firstPage + 1).
  int get pageCount => lastPage - firstPage + 1;

  /// يقصّ [page] إلى نطاق الكتاب القابل للقراءة.
  int clampPage(int page) => page.clamp(firstPage, lastPage);

  final bool isMushaf;

  /// فهرس الأبواب (للمتون فقط).
  final List<Chapter> chapters;
}

const List<Book> mushafs = <Book>[
  Book(
    id: 'qaloon',
    title: 'قالون عن نافع',
    subtitle: 'القارئ: نافع المدني',
    asset: 'assets/mushaf-01-qaloon.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'warsh',
    title: 'ورش عن نافع',
    subtitle: 'القارئ: نافع المدني',
    asset: 'assets/mushaf-02-warsh.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'albuzi',
    title: 'البزي عن ابن كثير',
    subtitle: 'القارئ: ابن كثير المكي',
    asset: 'assets/mushaf-03-albuzi.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'qunbol',
    title: 'قنبل عن ابن كثير',
    subtitle: 'القارئ: ابن كثير المكي',
    asset: 'assets/mushaf-04-qunbol.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'dori-abi-amr',
    title: 'الدوري عن أبي عمرو',
    subtitle: 'القارئ: أبو عمرو البصري',
    asset: 'assets/mushaf-05-dori-abi-amr.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'alsosi',
    title: 'السوسي عن أبي عمرو',
    subtitle: 'القارئ: أبو عمرو البصري',
    asset: 'assets/mushaf-06-alsosi.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'hesham',
    title: 'هشام عن ابن عامر',
    subtitle: 'القارئ: ابن عامر الشامي',
    asset: 'assets/mushaf-07-hesham.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'thakwaan',
    title: 'ابن ذكوان عن ابن عامر',
    subtitle: 'القارئ: ابن عامر الشامي',
    asset: 'assets/mushaf-08-thakwaan.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'shuaba',
    title: 'شعبة عن عاصم',
    subtitle: 'القارئ: عاصم الكوفي',
    asset: 'assets/mushaf-09-shuaba.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'hafs',
    title: 'حفص عن عاصم',
    subtitle: 'القارئ: عاصم الكوفي',
    asset: 'assets/mushaf-10-hafs.pdf',
    totalPages: 604,
  ),
  // حمزة — مذهب أبي الفتح فارس: المعرّفات القديمة نفسها
  // (khalaf/khallad) حتى تبقى العلامات والاستئناف كما هي.
  Book(
    id: 'khalaf',
    title: 'خلف عن حمزة',
    subtitle: 'القارئ: حمزة الكوفي — مذهب أبي الفتح فارس',
    asset: 'assets/mushaf-11a-khalaf-fath.pdf',
    totalPages: 604,
  ),
  // حمزة — مذهب أبي الحسن طاهر بن غلبون.
  Book(
    id: 'khalaf-hasan',
    title: 'خلف عن حمزة',
    subtitle: 'القارئ: حمزة الكوفي — مذهب أبي الحسن طاهر بن غلبون',
    asset: 'assets/mushaf-11b-khalaf-hasan.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'khallad',
    title: 'خلاد عن حمزة',
    subtitle: 'القارئ: حمزة الكوفي — مذهب أبي الفتح فارس',
    asset: 'assets/mushaf-12a-khallad-fath.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'khallad-hasan',
    title: 'خلاد عن حمزة',
    subtitle: 'القارئ: حمزة الكوفي — مذهب أبي الحسن طاهر بن غلبون',
    asset: 'assets/mushaf-12b-khallad-hasan.pdf',
    totalPages: 604,
  ),
  // الكسائي — المذهب الأول: المعرّفان القديمين alhareth/
  // dori-kisai حتى تبقى العلامات والاستئناف كما هي.
  Book(
    id: 'alhareth',
    title: 'أبي الحارث عن الكسائي',
    subtitle: 'القارئ: الكسائي الكوفي — المذهب الأول',
    asset: 'assets/mushaf-13a-kisai1.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'dori-kisai',
    title: 'الدوري عن الكسائي',
    subtitle: 'القارئ: الكسائي الكوفي — المذهب الأول',
    asset: 'assets/mushaf-14a-dori-kisai1.pdf',
    totalPages: 604,
  ),
  // الكسائي — المذهب الثاني.
  Book(
    id: 'kisai2',
    title: 'أبي الحارث عن الكسائي',
    subtitle: 'القارئ: الكسائي الكوفي — المذهب الثاني',
    asset: 'assets/mushaf-13b-kisai2.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'dori-kisai2',
    title: 'الدوري عن الكسائي',
    subtitle: 'القارئ: الكسائي الكوفي — المذهب الثاني',
    asset: 'assets/mushaf-14b-dori-kisai2.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'wardan',
    title: 'ابن وردان عن أبي جعفر',
    subtitle: 'القارئ: أبو جعفر المدني',
    asset: 'assets/mushaf-15-wardan.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'jammaz',
    title: 'ابن جماز عن أبي جعفر',
    subtitle: 'القارئ: أبو جعفر المدني',
    asset: 'assets/mushaf-16-jammaz.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'ruwis',
    title: 'رويس عن يعقوب الحضرمي',
    subtitle: 'القارئ: يعقوب الحضرمي',
    asset: 'assets/mushaf-17-ruwis.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'rawh',
    title: 'روح عن يعقوب الحضرمي',
    subtitle: 'القارئ: يعقوب الحضرمي',
    asset: 'assets/mushaf-18-rawh.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'edris',
    title: 'إدريس الحداد عن خلف البزار',
    subtitle: 'القارئ: خلف البزار',
    asset: 'assets/mushaf-19-edris.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'eshaq',
    title: 'إسحاق الوراق عن خلف البزار',
    subtitle: 'القارئ: خلف البزار',
    asset: 'assets/mushaf-20-eshaq.pdf',
    totalPages: 604,
  ),
  Book(
    id: 'warsh-asbahani',
    title: 'ورش عن نافع من طريق الأصبهاني',
    subtitle: 'القارئ: نافع المدني — بقصر المنفصل',
    asset: 'assets/mushaf-21-warsh-asbahani.pdf',
    totalPages: 604,
  ),
];

const List<Book> mutun = <Book>[
  Book(
    id: 'shatibiyyah',
    title: 'متن الشاطبية',
    subtitle: 'حرز الأماني ووجه التهاني في القراءات السبع — 111 صفحة',
    asset: 'assets/matn-shatibiyyah.pdf',
    totalPages: 111,
    startPage: 3,
    isMushaf: false,
    chapters: <Chapter>[
      Chapter(title: 'مقدمة التحقيق', page: 3),
      Chapter(title: 'خطة الكتاب', page: 9),
      Chapter(title: 'مطلب أسماء القراء ورواتهم', page: 11),
      Chapter(title: 'الرموز الدالة على القراء ورواتهم منفردين', page: 12),
      Chapter(title: 'الرموز الدالة على القراء ورواتهم مجتمعين', page: 13),
      Chapter(title: 'اصطلاح النظم', page: 13),
      Chapter(title: 'باب الاستعاذة', page: 16),
      Chapter(title: 'باب البسملة', page: 17),
      Chapter(title: 'باب سورة أم القرآن', page: 17),
      Chapter(title: 'باب الإدغام الكبير', page: 18),
      Chapter(title: 'إدغام الحرفين المتقاربين في كلمة وفي كلمتين', page: 19),
      Chapter(title: 'هاء الكناية', page: 21),
      Chapter(title: 'المد والقصر', page: 22),
      Chapter(title: 'الهمزتين من كلمة', page: 23),
      Chapter(title: 'الهمزتين من كلمتين', page: 25),
      Chapter(title: 'الهمز المفرد', page: 26),
      Chapter(title: 'نقل حركة الهمزة إلى الساكن قبلها', page: 27),
      Chapter(title: 'وقف حمزة وهشام على الهمز', page: 27),
      Chapter(title: 'الإظهار والإدغام', page: 29),
      Chapter(title: 'ذكر دال إذ', page: 29),
      Chapter(title: 'ذكر دال قد', page: 29),
      Chapter(title: 'تاء التأنيث', page: 30),
      Chapter(title: 'ذكر لام هل وبل', page: 30),
      Chapter(title: 'باب اتفاقهم في إدغام ذال إذ', page: 31),
      Chapter(title: 'حروف قربت مخارجها', page: 31),
      Chapter(title: 'أحكام النون الساكنة والتنوين', page: 32),
      Chapter(title: 'الفتح والإمالة وبين اللفظين', page: 32),
      Chapter(title: 'مذهب الكسائي في إمالة هاء التأنيث في الوقف', page: 36),
      Chapter(title: 'مذاهبهم في الراءات', page: 36),
      Chapter(title: 'اللامات', page: 37),
      Chapter(title: 'الوقف على أواخر الكلم', page: 38),
      Chapter(title: 'الوقف على مرسوم الخط', page: 39),
      Chapter(title: 'مذاهبهم في ياءات الإضافة', page: 40),
      Chapter(title: 'ياءات الزوائد', page: 42),
      Chapter(title: 'فرش الحروف', page: 44),
      Chapter(title: 'سورة البقرة', page: 44),
      Chapter(title: 'آل عمران', page: 52),
      Chapter(title: 'النساء', page: 55),
      Chapter(title: 'المائدة', page: 57),
      Chapter(title: 'الأنعام', page: 58),
      Chapter(title: 'الأعراف', page: 62),
      Chapter(title: 'الأنفال', page: 64),
      Chapter(title: 'التوبة', page: 65),
      Chapter(title: 'يونس', page: 66),
      Chapter(title: 'هود', page: 68),
      Chapter(title: 'سورة يوسف', page: 69),
      Chapter(title: 'الرعد', page: 70),
      Chapter(title: 'إبراهيم', page: 71),
      Chapter(title: 'الحجر', page: 71),
      Chapter(title: 'النحل', page: 72),
      Chapter(title: 'الإسراء', page: 73),
      Chapter(title: 'الكهف', page: 74),
      Chapter(title: 'مريم', page: 76),
      Chapter(title: 'طه', page: 77),
      Chapter(title: 'الأنبياء', page: 78),
      Chapter(title: 'الحج', page: 79),
      Chapter(title: 'المؤمنون', page: 80),
      Chapter(title: 'النور', page: 80),
      Chapter(title: 'الفرقان', page: 81),
      Chapter(title: 'الشعراء', page: 82),
      Chapter(title: 'النمل', page: 82),
      Chapter(title: 'القصص', page: 83),
      Chapter(title: 'العنكبوت', page: 84),
      Chapter(title: 'ومن سورة الروم إلى سورة سبأ', page: 85),
      Chapter(title: 'سورة سبأ وفاطر', page: 86),
      Chapter(title: 'يس', page: 87),
      Chapter(title: 'الصافات', page: 87),
      Chapter(title: 'سورة ص', page: 88),
      Chapter(title: 'الزمر', page: 88),
      Chapter(title: 'المؤمن', page: 89),
      Chapter(title: 'فصلت', page: 89),
      Chapter(title: 'الشورى والزخرف والدخان', page: 90),
      Chapter(title: 'الجاثية والأحقاف', page: 91),
      Chapter(title: 'ومن سورة محمد إلى آخر سورة الفتح', page: 91),
      Chapter(title: 'سورة الزلزلة والعاديات', page: 92),
      Chapter(title: 'سورة الواقعة والحديد', page: 93),
      Chapter(title: 'ومن سورة المجادلة إلى سورة ق', page: 93),
      Chapter(title: 'سورة القيامة', page: 95),
      Chapter(title: 'سورة النبأ', page: 96),
      Chapter(title: 'سورة الطلاق', page: 96),
      Chapter(title: 'من سورة الملك إلى آخر القرآن', page: 97),
      Chapter(title: 'باب التكبير', page: 98),
      Chapter(
          title: 'باب مخارج الحروف وصفاتها التي يحتاج القارئ إليها', page: 99),
    ],
  ),
  Book(
    id: 'jazariyyah',
    title: 'متن المقدمة الجزرية',
    subtitle: 'المقدمة فيما على قارئ القرآن أن يعلمه — 12 صفحة',
    asset: 'assets/matn-jazariyyah-tuhfa.pdf',
    totalPages: 16,
    startPage: 1,
    firstPage: 1,
    lastPage: 11,
    isMushaf: false,
    chapters: <Chapter>[
      Chapter(title: 'المقدمة', page: 1),
      Chapter(title: 'باب مخارج الحروف', page: 1),
      Chapter(title: 'باب صفات الحروف', page: 2),
      Chapter(title: 'باب التجويد', page: 3),
      Chapter(title: 'باب في ذكر بعض التنبيهات', page: 4),
      Chapter(title: 'باب الراءات', page: 5),
      Chapter(title: 'باب اللامات وأحكامها', page: 5),
      Chapter(title: 'باب الضاد والظاء', page: 6),
      Chapter(title: 'باب النون والميم المشددتين والميم الساكنة', page: 7),
      Chapter(title: 'باب أحكام النون الساكنة والتنوين', page: 7),
      Chapter(title: 'باب المد', page: 7),
      Chapter(title: 'باب معرفة الوقف والابتداء', page: 8),
      Chapter(title: 'باب المقطوع والموصول', page: 8),
      Chapter(title: 'باب التاءات', page: 10),
      Chapter(title: 'باب همزة الوصل', page: 11),
      Chapter(title: 'باب الوقف على أواخر الكلم', page: 11),
    ],
  ),
  Book(
    id: 'tuhfa',
    title: 'تحفة الأطفال',
    subtitle: 'تحفة الأطفال والغلمان في تجويد القرآن — 4 صفحات',
    asset: 'assets/matn-jazariyyah-tuhfa.pdf',
    totalPages: 16,
    startPage: 13,
    firstPage: 13,
    lastPage: 16,
    isMushaf: false,
    chapters: <Chapter>[
      Chapter(title: 'المقدمة', page: 13),
      Chapter(title: 'أحكام النون الساكنة والتنوين', page: 13),
      Chapter(title: 'حكم النون والميم المشددتين', page: 13),
      Chapter(title: 'أحكام الميم الساكنة', page: 14),
      Chapter(title: 'أحكام لام (آل)، ولام (الفعل)', page: 14),
      Chapter(title: 'في المثلين، والمتقاربين، والمتجانسين', page: 14),
      Chapter(title: 'أقسام المد', page: 15),
      Chapter(title: 'أحكام المد', page: 15),
      Chapter(title: 'أقسام المد اللازم', page: 15),
      Chapter(title: 'الخاتمة', page: 16),
    ],
  ),
];

/// كل الكتب (مصاحف + متون) في قائمة واحدة للبحث بالمعرّف.
const List<Book> allBooks = <Book>[...mushafs, ...mutun];

/// قسم فرعي داخل مجموعة إمام (حمزة: مذهب أبي الفتح فارس
/// ومذهب أبي الحسن طاهر بن غلبون، وتحت كلٍّ خلف وخلاد).
class ImamSection {
  const ImamSection({required this.title, required this.bookIds});

  /// عنوان القسم الظاهر فوق رواياته.
  final String title;

  /// معرّفات روايات هذا القسم (بالترتيب المعتمد).
  final List<String> bookIds;

  List<Book> get books =>
      bookIds.map((id) => findBook(id)!).toList(growable: false);
}

/// مجموعة روايات لإمام واحد من أئمة القراءات العشر.
class ImamGroup {
  const ImamGroup({
    required this.name,
    required this.bookIds,
    this.sections = const <ImamSection>[],
  });

  /// اسم الإمام، مثل: نافع المدني.
  final String name;

  /// معرّفات الروايات التابعة له (بالترتيب المعتمد للعرض).
  /// عند وجود [sections] فهي روايات الأقسام كلها بنفس ترتيبها.
  final List<String> bookIds;

  /// أقسام فرعية بعناوين داخل المجموعة (حمزة والكسائي)؛
  /// فارغة لباقي الأئمة فتُعرض رواياتهم مباشرة.
  final List<ImamSection> sections;

  List<Book> get books =>
      bookIds.map((id) => findBook(id)!).toList(growable: false);
}

/// تجميع المصاحف الـ 25 على الأئمة العشرة. الاستثناء الوحيد: ورش عن
/// نافع من طريق الأصبهاني ليس في أي مجموعة؛ يبقى وحده في آخر القائمة.
const List<ImamGroup> imamGroups = <ImamGroup>[
  ImamGroup(name: 'نافع المدني', bookIds: <String>['qaloon', 'warsh']),
  ImamGroup(name: 'ابن كثير المكي', bookIds: <String>['albuzi', 'qunbol']),
  ImamGroup(
    name: 'أبو عمرو البصري',
    bookIds: <String>['dori-abi-amr', 'alsosi'],
  ),
  ImamGroup(name: 'ابن عامر الشامي', bookIds: <String>['hesham', 'thakwaan']),
  ImamGroup(name: 'عاصم الكوفي', bookIds: <String>['shuaba', 'hafs']),
  ImamGroup(
    name: 'حمزة الكوفي',
    bookIds: <String>['khalaf', 'khallad', 'khalaf-hasan', 'khallad-hasan'],
    sections: <ImamSection>[
      ImamSection(
        title: 'مذهب أبي الفتح فارس',
        bookIds: <String>['khalaf', 'khallad'],
      ),
      ImamSection(
        title: 'مذهب أبي الحسن طاهر بن غلبون',
        bookIds: <String>['khalaf-hasan', 'khallad-hasan'],
      ),
    ],
  ),
  ImamGroup(
    name: 'الكسائي الكوفي',
    bookIds: <String>['alhareth', 'dori-kisai', 'kisai2', 'dori-kisai2'],
    sections: <ImamSection>[
      ImamSection(
        title: 'المذهب الأول',
        bookIds: <String>['alhareth', 'dori-kisai'],
      ),
      ImamSection(
        title: 'المذهب الثاني',
        bookIds: <String>['kisai2', 'dori-kisai2'],
      ),
    ],
  ),
  ImamGroup(name: 'أبو جعفر المدني', bookIds: <String>['wardan', 'jammaz']),
  ImamGroup(name: 'يعقوب البصري', bookIds: <String>['ruwis', 'rawh']),
  ImamGroup(name: 'خلف العاشر', bookIds: <String>['edris', 'eshaq']),
];

/// ورش عن نافع من طريق الأصبهاني: رواية منفردة في آخر القائمة.
const String asbahaniId = 'warsh-asbahani';

/// أسماء بديلة لمعرّفات الكتب: مذهب أبي الفتح فارس معرّفاه
/// القديمين khalaf/khallad (حتى لا تضيع علامات واستئناف
/// الإصدارات السابقة)، ويُقبل اسماه الصريحان أيضًا في
/// الروابط/المحفوظات فيُحَلّان إلى الكتاب نفسه.
const Map<String, String> bookIdAliases = <String, String>{
  'khalaf-fath': 'khalaf',
  'khallad-fath': 'khallad',
  'kisai1': 'alhareth',
  'alhareth2': 'kisai2',
};

/// المعرّف المعتمد لكتاب (يحلّ الأسماء البديلة).
String canonicalBookId(String id) => bookIdAliases[id] ?? id;

Book? findBook(String id) {
  final canonical = canonicalBookId(id);
  for (final book in allBooks) {
    if (book.id == canonical) return book;
  }
  return null;
}
