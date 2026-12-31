// شواهد الشاطبية للكلمات الملونة — تجربة الجزء الأول من مصحف ورش
// (صفحات 1–21، طلب يوسف 2026-12-29). البيانات في
// assets/shawahid/juz1-warsh.json: كل موضع ملون بدليله من
// الشاطبية متحققًا منه من شرح الوافي، والشرح في حقل مستقل
// لزرار «إظهار الشرح». المواضع غير المؤكدة بلا شاهد مُدّعى.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'sharh.dart';

/// روايات القراءات السبع في الشاطبية (حتى الكسائي) — لها شواهد
/// من الشاطبية. ما عداها (أبو جعفر، يعقوب، خلف العاشر، ورش
/// الأصبهاني) لا شواهد له من الشاطبية، فيختفي الزرار تمامًا
/// (طلب يوسف 2026-12-29، تُضاف مستقبلًا من مصادرها).
const Set<String> shawahidRiwayat = {
  'qaloon', 'warsh', // نافع
  'albuzi', 'qunbol', // ابن كثير
  'dori-abi-amr', 'alsosi', // أبو عمرو
  'hesham', 'thakwaan', // ابن عامر
  'shuaba', // عاصم
  'khalaf', 'khallad', // حمزة — مذهب أبي الفتح فارس
  'khalaf-hasan', 'khallad-hasan', // حمزة — مذهب أبي الحسن
  'alhareth', 'dori-kisai', // الكسائي — المذهب الأول
  'kisai2', 'dori-kisai2', // الكسائي — المذهب الثاني
};

/// شواهد المذاهب الجديدة من بيانات أصلها: مذهبا حمزة من
/// بيانات خلف/خلاد، ومذهبا الكسائي من بيانات أبي الحارث
/// (أصلهما) — لا من الدوري الذي له بياناته وحده.
const Map<String, String> shawahidDataAliases = <String, String>{
  'khalaf-hasan': 'khalaf',
  'khallad-hasan': 'khallad',
  'kisai2': 'alhareth',
  'dori-kisai2': 'dori-kisai',
};

/// معرّف بيانات الشواهد لكتاب (يحلّ أسماء المذاهب البديلة).
String shawahidDataId(String bookId) =>
    shawahidDataAliases[bookId] ?? bookId;

/// مصادر بيانات الشواهد الجاهزة والمدققة من شرح الوافي:
/// bookId -> (asset, أول صفحة, آخر صفحة). تُضاف الأجزاء/الروايات
/// هنا كلما اكتمل تدقيقها؛ الزرار لا يظهر إلا حيث توجد بيانات.
const Map<String, List<(String, int, int)>> shawahidSources = {
  'albuzi': [('assets/shawahid/juz1-albuzi.json', 1, 21), ('assets/shawahid/juz2-albuzi.json', 22, 41), ('assets/shawahid/juz3-albuzi.json', 42, 61), ('assets/shawahid/juz4-albuzi.json', 62, 81), ('assets/shawahid/juz5-albuzi.json', 82, 101), ('assets/shawahid/juz6-albuzi.json', 102, 121), ('assets/shawahid/juz7-albuzi.json', 122, 141), ('assets/shawahid/juz8-albuzi.json', 142, 161), ('assets/shawahid/juz9-albuzi.json', 162, 181), ('assets/shawahid/juz10-albuzi.json', 182, 201), ('assets/shawahid/juz11-albuzi.json', 202, 221), ('assets/shawahid/juz12-albuzi.json', 222, 241), ('assets/shawahid/juz13-albuzi.json', 242, 261), ('assets/shawahid/juz14-albuzi.json', 262, 281), ('assets/shawahid/juz15-albuzi.json', 282, 301), ('assets/shawahid/juz16-albuzi.json', 302, 321), ('assets/shawahid/juz17-albuzi.json', 322, 341), ('assets/shawahid/juz18-albuzi.json', 342, 361), ('assets/shawahid/juz19-albuzi.json', 362, 381), ('assets/shawahid/juz20-albuzi.json', 382, 401), ('assets/shawahid/juz21-albuzi.json', 402, 421), ('assets/shawahid/juz22-albuzi.json', 422, 441), ('assets/shawahid/juz23-albuzi.json', 442, 461), ('assets/shawahid/juz24-albuzi.json', 462, 481), ('assets/shawahid/juz25-albuzi.json', 482, 501), ('assets/shawahid/juz26-albuzi.json', 502, 521), ('assets/shawahid/juz27-albuzi.json', 522, 541), ('assets/shawahid/juz28-albuzi.json', 542, 561), ('assets/shawahid/juz29-albuzi.json', 562, 581), ('assets/shawahid/juz30-albuzi.json', 582, 604)],
  'alhareth': [('assets/shawahid/juz1-alhareth.json', 1, 21), ('assets/shawahid/juz2-alhareth.json', 22, 41), ('assets/shawahid/juz3-alhareth.json', 42, 61), ('assets/shawahid/juz4-alhareth.json', 62, 81), ('assets/shawahid/juz5-alhareth.json', 82, 101), ('assets/shawahid/juz6-alhareth.json', 102, 121), ('assets/shawahid/juz7-alhareth.json', 122, 141), ('assets/shawahid/juz8-alhareth.json', 142, 161), ('assets/shawahid/juz9-alhareth.json', 162, 181), ('assets/shawahid/juz10-alhareth.json', 182, 201), ('assets/shawahid/juz11-alhareth.json', 202, 221), ('assets/shawahid/juz12-alhareth.json', 222, 241), ('assets/shawahid/juz13-alhareth.json', 242, 261), ('assets/shawahid/juz14-alhareth.json', 262, 281), ('assets/shawahid/juz15-alhareth.json', 282, 301), ('assets/shawahid/juz16-alhareth.json', 302, 321), ('assets/shawahid/juz17-alhareth.json', 322, 341), ('assets/shawahid/juz18-alhareth.json', 342, 361), ('assets/shawahid/juz19-alhareth.json', 362, 381), ('assets/shawahid/juz20-alhareth.json', 382, 401), ('assets/shawahid/juz21-alhareth.json', 402, 421), ('assets/shawahid/juz22-alhareth.json', 422, 441), ('assets/shawahid/juz23-alhareth.json', 442, 461), ('assets/shawahid/juz24-alhareth.json', 462, 481), ('assets/shawahid/juz25-alhareth.json', 482, 501), ('assets/shawahid/juz26-alhareth.json', 502, 521), ('assets/shawahid/juz27-alhareth.json', 522, 541), ('assets/shawahid/juz28-alhareth.json', 542, 561), ('assets/shawahid/juz29-alhareth.json', 562, 581), ('assets/shawahid/juz30-alhareth.json', 582, 604)],
  'alsosi': [('assets/shawahid/juz1-alsosi.json', 1, 21), ('assets/shawahid/juz2-alsosi.json', 22, 41), ('assets/shawahid/juz3-alsosi.json', 42, 61), ('assets/shawahid/juz4-alsosi.json', 62, 81), ('assets/shawahid/juz5-alsosi.json', 82, 101), ('assets/shawahid/juz6-alsosi.json', 102, 121), ('assets/shawahid/juz7-alsosi.json', 122, 141), ('assets/shawahid/juz8-alsosi.json', 142, 161), ('assets/shawahid/juz9-alsosi.json', 162, 181), ('assets/shawahid/juz10-alsosi.json', 182, 201), ('assets/shawahid/juz11-alsosi.json', 202, 221), ('assets/shawahid/juz12-alsosi.json', 222, 241), ('assets/shawahid/juz13-alsosi.json', 242, 261), ('assets/shawahid/juz14-alsosi.json', 262, 281), ('assets/shawahid/juz15-alsosi.json', 282, 301), ('assets/shawahid/juz16-alsosi.json', 302, 321), ('assets/shawahid/juz17-alsosi.json', 322, 341), ('assets/shawahid/juz18-alsosi.json', 342, 361), ('assets/shawahid/juz19-alsosi.json', 362, 381), ('assets/shawahid/juz20-alsosi.json', 382, 401), ('assets/shawahid/juz21-alsosi.json', 402, 421), ('assets/shawahid/juz22-alsosi.json', 422, 441), ('assets/shawahid/juz23-alsosi.json', 442, 461), ('assets/shawahid/juz24-alsosi.json', 462, 481), ('assets/shawahid/juz25-alsosi.json', 482, 501), ('assets/shawahid/juz26-alsosi.json', 502, 521), ('assets/shawahid/juz27-alsosi.json', 522, 541), ('assets/shawahid/juz28-alsosi.json', 542, 561), ('assets/shawahid/juz29-alsosi.json', 562, 581), ('assets/shawahid/juz30-alsosi.json', 582, 604)],
  'dori-abi-amr': [('assets/shawahid/juz1-dori-abi-amr.json', 1, 21), ('assets/shawahid/juz2-dori-abi-amr.json', 22, 41), ('assets/shawahid/juz3-dori-abi-amr.json', 42, 61), ('assets/shawahid/juz4-dori-abi-amr.json', 62, 81), ('assets/shawahid/juz5-dori-abi-amr.json', 82, 101), ('assets/shawahid/juz6-dori-abi-amr.json', 102, 121), ('assets/shawahid/juz7-dori-abi-amr.json', 122, 141), ('assets/shawahid/juz8-dori-abi-amr.json', 142, 161), ('assets/shawahid/juz9-dori-abi-amr.json', 162, 181), ('assets/shawahid/juz10-dori-abi-amr.json', 182, 201), ('assets/shawahid/juz11-dori-abi-amr.json', 202, 221), ('assets/shawahid/juz12-dori-abi-amr.json', 222, 241), ('assets/shawahid/juz13-dori-abi-amr.json', 242, 261), ('assets/shawahid/juz14-dori-abi-amr.json', 262, 281), ('assets/shawahid/juz15-dori-abi-amr.json', 282, 301), ('assets/shawahid/juz16-dori-abi-amr.json', 302, 321), ('assets/shawahid/juz17-dori-abi-amr.json', 322, 341), ('assets/shawahid/juz18-dori-abi-amr.json', 342, 361), ('assets/shawahid/juz19-dori-abi-amr.json', 362, 381), ('assets/shawahid/juz20-dori-abi-amr.json', 382, 401), ('assets/shawahid/juz21-dori-abi-amr.json', 402, 421), ('assets/shawahid/juz22-dori-abi-amr.json', 422, 441), ('assets/shawahid/juz23-dori-abi-amr.json', 442, 461), ('assets/shawahid/juz24-dori-abi-amr.json', 462, 481), ('assets/shawahid/juz25-dori-abi-amr.json', 482, 501), ('assets/shawahid/juz26-dori-abi-amr.json', 502, 521), ('assets/shawahid/juz27-dori-abi-amr.json', 522, 541), ('assets/shawahid/juz28-dori-abi-amr.json', 542, 561), ('assets/shawahid/juz29-dori-abi-amr.json', 562, 581), ('assets/shawahid/juz30-dori-abi-amr.json', 582, 604)],
  'dori-kisai': [('assets/shawahid/juz1-dori-kisai.json', 1, 21), ('assets/shawahid/juz2-dori-kisai.json', 22, 41), ('assets/shawahid/juz3-dori-kisai.json', 42, 61), ('assets/shawahid/juz4-dori-kisai.json', 62, 81), ('assets/shawahid/juz5-dori-kisai.json', 82, 101), ('assets/shawahid/juz6-dori-kisai.json', 102, 121), ('assets/shawahid/juz7-dori-kisai.json', 122, 141), ('assets/shawahid/juz8-dori-kisai.json', 142, 161), ('assets/shawahid/juz9-dori-kisai.json', 162, 181), ('assets/shawahid/juz10-dori-kisai.json', 182, 201), ('assets/shawahid/juz11-dori-kisai.json', 202, 221), ('assets/shawahid/juz12-dori-kisai.json', 222, 241), ('assets/shawahid/juz13-dori-kisai.json', 242, 261), ('assets/shawahid/juz14-dori-kisai.json', 262, 281), ('assets/shawahid/juz15-dori-kisai.json', 282, 301), ('assets/shawahid/juz16-dori-kisai.json', 302, 321), ('assets/shawahid/juz17-dori-kisai.json', 322, 341), ('assets/shawahid/juz18-dori-kisai.json', 342, 361), ('assets/shawahid/juz19-dori-kisai.json', 362, 381), ('assets/shawahid/juz20-dori-kisai.json', 382, 401), ('assets/shawahid/juz21-dori-kisai.json', 402, 421), ('assets/shawahid/juz22-dori-kisai.json', 422, 441), ('assets/shawahid/juz23-dori-kisai.json', 442, 461), ('assets/shawahid/juz24-dori-kisai.json', 462, 481), ('assets/shawahid/juz25-dori-kisai.json', 482, 501), ('assets/shawahid/juz26-dori-kisai.json', 502, 521), ('assets/shawahid/juz27-dori-kisai.json', 522, 541), ('assets/shawahid/juz28-dori-kisai.json', 542, 561), ('assets/shawahid/juz29-dori-kisai.json', 562, 581), ('assets/shawahid/juz30-dori-kisai.json', 582, 604)],
  'hesham': [('assets/shawahid/juz1-hesham.json', 1, 21), ('assets/shawahid/juz2-hesham.json', 22, 41), ('assets/shawahid/juz3-hesham.json', 42, 61), ('assets/shawahid/juz4-hesham.json', 62, 81), ('assets/shawahid/juz5-hesham.json', 82, 101), ('assets/shawahid/juz6-hesham.json', 102, 121), ('assets/shawahid/juz7-hesham.json', 122, 141), ('assets/shawahid/juz8-hesham.json', 142, 161), ('assets/shawahid/juz9-hesham.json', 162, 181), ('assets/shawahid/juz10-hesham.json', 182, 201), ('assets/shawahid/juz11-hesham.json', 202, 221), ('assets/shawahid/juz12-hesham.json', 222, 241), ('assets/shawahid/juz13-hesham.json', 242, 261), ('assets/shawahid/juz14-hesham.json', 262, 281), ('assets/shawahid/juz15-hesham.json', 282, 301), ('assets/shawahid/juz16-hesham.json', 302, 321), ('assets/shawahid/juz17-hesham.json', 322, 341), ('assets/shawahid/juz18-hesham.json', 342, 361), ('assets/shawahid/juz19-hesham.json', 362, 381), ('assets/shawahid/juz20-hesham.json', 382, 401), ('assets/shawahid/juz21-hesham.json', 402, 421), ('assets/shawahid/juz22-hesham.json', 422, 441), ('assets/shawahid/juz23-hesham.json', 442, 461), ('assets/shawahid/juz24-hesham.json', 462, 481), ('assets/shawahid/juz25-hesham.json', 482, 501), ('assets/shawahid/juz26-hesham.json', 502, 521), ('assets/shawahid/juz27-hesham.json', 522, 541), ('assets/shawahid/juz28-hesham.json', 542, 561), ('assets/shawahid/juz29-hesham.json', 562, 581), ('assets/shawahid/juz30-hesham.json', 582, 604)],
  'khalaf': [('assets/shawahid/juz1-khalaf.json', 1, 21), ('assets/shawahid/juz2-khalaf.json', 22, 41), ('assets/shawahid/juz3-khalaf.json', 42, 61), ('assets/shawahid/juz4-khalaf.json', 62, 81), ('assets/shawahid/juz5-khalaf.json', 82, 101), ('assets/shawahid/juz6-khalaf.json', 102, 121), ('assets/shawahid/juz7-khalaf.json', 122, 141), ('assets/shawahid/juz8-khalaf.json', 142, 161), ('assets/shawahid/juz9-khalaf.json', 162, 181), ('assets/shawahid/juz10-khalaf.json', 182, 201), ('assets/shawahid/juz11-khalaf.json', 202, 221), ('assets/shawahid/juz12-khalaf.json', 222, 241), ('assets/shawahid/juz13-khalaf.json', 242, 261), ('assets/shawahid/juz14-khalaf.json', 262, 281), ('assets/shawahid/juz15-khalaf.json', 282, 301), ('assets/shawahid/juz16-khalaf.json', 302, 321), ('assets/shawahid/juz17-khalaf.json', 322, 341), ('assets/shawahid/juz18-khalaf.json', 342, 361), ('assets/shawahid/juz19-khalaf.json', 362, 381), ('assets/shawahid/juz20-khalaf.json', 382, 401), ('assets/shawahid/juz21-khalaf.json', 402, 421), ('assets/shawahid/juz22-khalaf.json', 422, 441), ('assets/shawahid/juz23-khalaf.json', 442, 461), ('assets/shawahid/juz24-khalaf.json', 462, 481), ('assets/shawahid/juz25-khalaf.json', 482, 501), ('assets/shawahid/juz26-khalaf.json', 502, 521), ('assets/shawahid/juz27-khalaf.json', 522, 541), ('assets/shawahid/juz28-khalaf.json', 542, 561), ('assets/shawahid/juz29-khalaf.json', 562, 581), ('assets/shawahid/juz30-khalaf.json', 582, 604)],
  'khallad': [('assets/shawahid/juz1-khallad.json', 1, 21), ('assets/shawahid/juz2-khallad.json', 22, 41), ('assets/shawahid/juz3-khallad.json', 42, 61), ('assets/shawahid/juz4-khallad.json', 62, 81), ('assets/shawahid/juz5-khallad.json', 82, 101), ('assets/shawahid/juz6-khallad.json', 102, 121), ('assets/shawahid/juz7-khallad.json', 122, 141), ('assets/shawahid/juz8-khallad.json', 142, 161), ('assets/shawahid/juz9-khallad.json', 162, 181), ('assets/shawahid/juz10-khallad.json', 182, 201), ('assets/shawahid/juz11-khallad.json', 202, 221), ('assets/shawahid/juz12-khallad.json', 222, 241), ('assets/shawahid/juz13-khallad.json', 242, 261), ('assets/shawahid/juz14-khallad.json', 262, 281), ('assets/shawahid/juz15-khallad.json', 282, 301), ('assets/shawahid/juz16-khallad.json', 302, 321), ('assets/shawahid/juz17-khallad.json', 322, 341), ('assets/shawahid/juz18-khallad.json', 342, 361), ('assets/shawahid/juz19-khallad.json', 362, 381), ('assets/shawahid/juz20-khallad.json', 382, 401), ('assets/shawahid/juz21-khallad.json', 402, 421), ('assets/shawahid/juz22-khallad.json', 422, 441), ('assets/shawahid/juz23-khallad.json', 442, 461), ('assets/shawahid/juz24-khallad.json', 462, 481), ('assets/shawahid/juz25-khallad.json', 482, 501), ('assets/shawahid/juz26-khallad.json', 502, 521), ('assets/shawahid/juz27-khallad.json', 522, 541), ('assets/shawahid/juz28-khallad.json', 542, 561), ('assets/shawahid/juz29-khallad.json', 562, 581), ('assets/shawahid/juz30-khallad.json', 582, 604)],
  'qaloon': [('assets/shawahid/juz1-qaloon.json', 1, 21), ('assets/shawahid/juz2-qaloon.json', 22, 41), ('assets/shawahid/juz3-qaloon.json', 42, 61), ('assets/shawahid/juz4-qaloon.json', 62, 81), ('assets/shawahid/juz5-qaloon.json', 82, 101), ('assets/shawahid/juz6-qaloon.json', 102, 121), ('assets/shawahid/juz7-qaloon.json', 122, 141), ('assets/shawahid/juz8-qaloon.json', 142, 161), ('assets/shawahid/juz9-qaloon.json', 162, 181), ('assets/shawahid/juz10-qaloon.json', 182, 201), ('assets/shawahid/juz11-qaloon.json', 202, 221), ('assets/shawahid/juz12-qaloon.json', 222, 241), ('assets/shawahid/juz13-qaloon.json', 242, 261), ('assets/shawahid/juz14-qaloon.json', 262, 281), ('assets/shawahid/juz15-qaloon.json', 282, 301), ('assets/shawahid/juz16-qaloon.json', 302, 321), ('assets/shawahid/juz17-qaloon.json', 322, 341), ('assets/shawahid/juz18-qaloon.json', 342, 361), ('assets/shawahid/juz19-qaloon.json', 362, 381), ('assets/shawahid/juz20-qaloon.json', 382, 401), ('assets/shawahid/juz21-qaloon.json', 402, 421), ('assets/shawahid/juz22-qaloon.json', 422, 441), ('assets/shawahid/juz23-qaloon.json', 442, 461), ('assets/shawahid/juz24-qaloon.json', 462, 481), ('assets/shawahid/juz25-qaloon.json', 482, 501), ('assets/shawahid/juz26-qaloon.json', 502, 521), ('assets/shawahid/juz27-qaloon.json', 522, 541), ('assets/shawahid/juz28-qaloon.json', 542, 561), ('assets/shawahid/juz29-qaloon.json', 562, 581), ('assets/shawahid/juz30-qaloon.json', 582, 604)],
  'qunbol': [('assets/shawahid/juz1-qunbol.json', 1, 21), ('assets/shawahid/juz2-qunbol.json', 22, 41), ('assets/shawahid/juz3-qunbol.json', 42, 61), ('assets/shawahid/juz4-qunbol.json', 62, 81), ('assets/shawahid/juz5-qunbol.json', 82, 101), ('assets/shawahid/juz6-qunbol.json', 102, 121), ('assets/shawahid/juz7-qunbol.json', 122, 141), ('assets/shawahid/juz8-qunbol.json', 142, 161), ('assets/shawahid/juz9-qunbol.json', 162, 181), ('assets/shawahid/juz10-qunbol.json', 182, 201), ('assets/shawahid/juz11-qunbol.json', 202, 221), ('assets/shawahid/juz12-qunbol.json', 222, 241), ('assets/shawahid/juz13-qunbol.json', 242, 261), ('assets/shawahid/juz14-qunbol.json', 262, 281), ('assets/shawahid/juz15-qunbol.json', 282, 301), ('assets/shawahid/juz16-qunbol.json', 302, 321), ('assets/shawahid/juz17-qunbol.json', 322, 341), ('assets/shawahid/juz18-qunbol.json', 342, 361), ('assets/shawahid/juz19-qunbol.json', 362, 381), ('assets/shawahid/juz20-qunbol.json', 382, 401), ('assets/shawahid/juz21-qunbol.json', 402, 421), ('assets/shawahid/juz22-qunbol.json', 422, 441), ('assets/shawahid/juz23-qunbol.json', 442, 461), ('assets/shawahid/juz24-qunbol.json', 462, 481), ('assets/shawahid/juz25-qunbol.json', 482, 501), ('assets/shawahid/juz26-qunbol.json', 502, 521), ('assets/shawahid/juz27-qunbol.json', 522, 541), ('assets/shawahid/juz28-qunbol.json', 542, 561), ('assets/shawahid/juz29-qunbol.json', 562, 581), ('assets/shawahid/juz30-qunbol.json', 582, 604)],
  'shuaba': [('assets/shawahid/juz1-shuaba.json', 1, 21), ('assets/shawahid/juz2-shuaba.json', 22, 41), ('assets/shawahid/juz3-shuaba.json', 42, 61), ('assets/shawahid/juz4-shuaba.json', 62, 81), ('assets/shawahid/juz5-shuaba.json', 82, 101), ('assets/shawahid/juz6-shuaba.json', 102, 121), ('assets/shawahid/juz7-shuaba.json', 122, 141), ('assets/shawahid/juz8-shuaba.json', 142, 161), ('assets/shawahid/juz9-shuaba.json', 162, 181), ('assets/shawahid/juz10-shuaba.json', 182, 201), ('assets/shawahid/juz11-shuaba.json', 202, 221), ('assets/shawahid/juz12-shuaba.json', 222, 241), ('assets/shawahid/juz13-shuaba.json', 242, 261), ('assets/shawahid/juz14-shuaba.json', 262, 281), ('assets/shawahid/juz15-shuaba.json', 282, 301), ('assets/shawahid/juz16-shuaba.json', 302, 321), ('assets/shawahid/juz17-shuaba.json', 322, 341), ('assets/shawahid/juz18-shuaba.json', 342, 361), ('assets/shawahid/juz19-shuaba.json', 362, 381), ('assets/shawahid/juz20-shuaba.json', 382, 401), ('assets/shawahid/juz21-shuaba.json', 402, 421), ('assets/shawahid/juz22-shuaba.json', 422, 441), ('assets/shawahid/juz23-shuaba.json', 442, 461), ('assets/shawahid/juz24-shuaba.json', 462, 481), ('assets/shawahid/juz25-shuaba.json', 482, 501), ('assets/shawahid/juz26-shuaba.json', 502, 521), ('assets/shawahid/juz27-shuaba.json', 522, 541), ('assets/shawahid/juz28-shuaba.json', 542, 561), ('assets/shawahid/juz29-shuaba.json', 562, 581), ('assets/shawahid/juz30-shuaba.json', 582, 604)],
  'thakwaan': [('assets/shawahid/juz1-thakwaan.json', 1, 21), ('assets/shawahid/juz2-thakwaan.json', 22, 41), ('assets/shawahid/juz3-thakwaan.json', 42, 61), ('assets/shawahid/juz4-thakwaan.json', 62, 81), ('assets/shawahid/juz5-thakwaan.json', 82, 101), ('assets/shawahid/juz6-thakwaan.json', 102, 121), ('assets/shawahid/juz7-thakwaan.json', 122, 141), ('assets/shawahid/juz8-thakwaan.json', 142, 161), ('assets/shawahid/juz9-thakwaan.json', 162, 181), ('assets/shawahid/juz10-thakwaan.json', 182, 201), ('assets/shawahid/juz11-thakwaan.json', 202, 221), ('assets/shawahid/juz12-thakwaan.json', 222, 241), ('assets/shawahid/juz13-thakwaan.json', 242, 261), ('assets/shawahid/juz14-thakwaan.json', 262, 281), ('assets/shawahid/juz15-thakwaan.json', 282, 301), ('assets/shawahid/juz16-thakwaan.json', 302, 321), ('assets/shawahid/juz17-thakwaan.json', 322, 341), ('assets/shawahid/juz18-thakwaan.json', 342, 361), ('assets/shawahid/juz19-thakwaan.json', 362, 381), ('assets/shawahid/juz20-thakwaan.json', 382, 401), ('assets/shawahid/juz21-thakwaan.json', 402, 421), ('assets/shawahid/juz22-thakwaan.json', 422, 441), ('assets/shawahid/juz23-thakwaan.json', 442, 461), ('assets/shawahid/juz24-thakwaan.json', 462, 481), ('assets/shawahid/juz25-thakwaan.json', 482, 501), ('assets/shawahid/juz26-thakwaan.json', 502, 521), ('assets/shawahid/juz27-thakwaan.json', 522, 541), ('assets/shawahid/juz28-thakwaan.json', 542, 561), ('assets/shawahid/juz29-thakwaan.json', 562, 581), ('assets/shawahid/juz30-thakwaan.json', 582, 604)],
  'warsh': [('assets/shawahid/juz1-warsh.json', 1, 21), ('assets/shawahid/juz2-warsh.json', 22, 41), ('assets/shawahid/juz3-warsh.json', 42, 61), ('assets/shawahid/juz4-warsh.json', 62, 81), ('assets/shawahid/juz5-warsh.json', 82, 101), ('assets/shawahid/juz6-warsh.json', 102, 121), ('assets/shawahid/juz7-warsh.json', 122, 141), ('assets/shawahid/juz8-warsh.json', 142, 161), ('assets/shawahid/juz9-warsh.json', 162, 181), ('assets/shawahid/juz10-warsh.json', 182, 201), ('assets/shawahid/juz11-warsh.json', 202, 221), ('assets/shawahid/juz12-warsh.json', 222, 241), ('assets/shawahid/juz13-warsh.json', 242, 261), ('assets/shawahid/juz14-warsh.json', 262, 281), ('assets/shawahid/juz15-warsh.json', 282, 301), ('assets/shawahid/juz16-warsh.json', 302, 321), ('assets/shawahid/juz17-warsh.json', 322, 341), ('assets/shawahid/juz18-warsh.json', 342, 361), ('assets/shawahid/juz19-warsh.json', 362, 381), ('assets/shawahid/juz20-warsh.json', 382, 401), ('assets/shawahid/juz21-warsh.json', 402, 421), ('assets/shawahid/juz22-warsh.json', 422, 441), ('assets/shawahid/juz23-warsh.json', 442, 461), ('assets/shawahid/juz24-warsh.json', 462, 481), ('assets/shawahid/juz25-warsh.json', 482, 501), ('assets/shawahid/juz26-warsh.json', 502, 521), ('assets/shawahid/juz27-warsh.json', 522, 541), ('assets/shawahid/juz28-warsh.json', 542, 561), ('assets/shawahid/juz29-warsh.json', 562, 581), ('assets/shawahid/juz30-warsh.json', 582, 604)],
};

/// هل تظهر «الشواهد» لهذا الكتاب وهذه الصفحة؟
bool shawahidAvailable(String bookId, int page) =>
    shawahidRiwayat.contains(bookId) &&
    (shawahidSources[shawahidDataId(bookId)] ?? const [])
        .any((src) => page >= src.$2 && page <= src.$3);

class ShawahidBayt {
  const ShawahidBayt({required this.n, required this.text});

  final int n;
  final String text;

  factory ShawahidBayt.fromJson(Map<String, dynamic> json) => ShawahidBayt(
        n: json['n'] as int,
        text: json['text'] as String,
      );
}

class ShawahidEntry {
  const ShawahidEntry({
    required this.page,
    required this.verse,
    required this.word,
    required this.colorMeaning,
    required this.bab,
    required this.bayts,
    required this.sharh,
    required this.verified,
    this.fathOnly = false,
  });

  final int page;
  final String verse;
  final String word;
  final String colorMeaning;
  final String? bab;
  final List<ShawahidBayt> bayts;
  final String sharh;
  final bool verified;

  /// موضع خاص بمذهب أبي الفتح فارس وحده (سكت ميم الجمع قبل
  /// الهمزة: ساكن مفصول، بيت 227، ولا نقل إليها). بيانات
  /// خلف مشتركة مع خلف أبي الحسن، فتُخفى عنه هذه المواضع.
  final bool fathOnly;

  bool get uncertain => !verified || bayts.isEmpty;

  /// لون الكلمة كما في المصحف حسب دليل الألوان أسفل الصفحة.
  Color get color => switch (colorMeaning) {
        'الحرف المخالف لحفص' ||
        'الكلمة المخالفة لحفص' =>
          const Color(0xFFC2188B),
        'هاء الضمير المخالفة لحفص' => const Color(0xFF1A3FA0),
        'الإمالة' => const Color(0xFFC62828),
        'السكت' => const Color(0xFF0097B7),
        'إشمام الصاد صوت الزاي' => const Color(0xFFEF7D00),
        'الإدغام' => const Color(0xFF1A3FA0),
        'التقليل' => const Color(0xFFC62828),
        'مد البدل' => const Color(0xFF0097B7),
        'الراءات المرققة' => const Color(0xFF2E7D32),
        'اللامات المغلظة' => const Color(0xFF1976D2),
        'صلة ميم الجمع' => const Color(0xFFEF7D00),
        'مد اللين' => const Color(0xFF808000),
        // سماوي كما في مصحف البزي (وَلَا تَيَمَّمُوا ص45).
        'تشديد التاءات' => const Color(0xFF0097B7),
        // الإظهار غير ملون في المصحف ولا لون له في دليله
        // (طسم أول الشعراء/القصص عند حمزة: س م سوداوان،
        // والأحمر إمالة الطاء) فلونه أسود النص نفسه، لا
        // أزرق الإدغام الذي يعني الحكم المقابل.
        'الإظهار' => const Color(0xFF212121),
        'إمالة هاء التأنيث وقفًا' => const Color(0xFF2E7D32),
        _ => const Color(0xFF0B6B4F),
      };

  /// صف مدمج [صفحة، آية، كلمة، معنى اللون، [أرقام الأبيات]]
  /// يُحَلّ نص الأبيات وشرحها من الوافي المضمّن في التطبيق.
  factory ShawahidEntry.fromRow(List<dynamic> row, SharhBook wafi) {
    final baytNs = (row[4] as List).cast<int>();
    final bayts = <ShawahidBayt>[];
    final seenBlocks = <String>{};
    final sharhParts = <String>[];
    String? bab;
    for (final n in baytNs) {
      final b = wafi.baytByNumber(n);
      if (b == null) continue;
      bab ??= b.c;
      bayts.add(ShawahidBayt(n: b.n, text: b.t));
      for (final ref in b.refs) {
        if (seenBlocks.add(ref)) {
          final block = wafi.blocks[ref];
          if (block != null) sharhParts.add(block.text);
        }
      }
    }
    return ShawahidEntry(
      page: row[0] as int,
      verse: row[1] as String? ?? '',
      word: row[2] as String,
      colorMeaning: row[3] as String? ?? '',
      bab: bab,
      bayts: bayts,
      sharh: sharhParts.join('\n\n'),
      verified: baytNs.isNotEmpty && bayts.length == baytNs.length,
      fathOnly: row.length > 5 && row[5] == 'mim-jam-fath',
    );
  }
}

final Map<String, List<ShawahidEntry>> _cache = {};

Future<List<ShawahidEntry>> _loadSource(String asset) async {
  final cached = _cache[asset];
  if (cached != null) return cached;
  final wafi = await loadSharh('shatibiyyah');
  final raw = await rootBundle.loadString(asset);
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final entries = [
    for (final row in decoded['entries'] as List)
      ShawahidEntry.fromRow(row as List<dynamic>, wafi),
  ];
  return _cache[asset] = entries;
}

/// كل مواضع رواية من مصادرها المدققة. مواضع أبي الفتح
/// الخاصة (سكت ميم الجمع) لا تظهر إلا في مصحفه هو.
Future<List<ShawahidEntry>> loadShawahid(String bookId) async {
  final entries = <ShawahidEntry>[];
  for (final src in shawahidSources[shawahidDataId(bookId)] ??
      const <(String, int, int)>[]) {
    entries.addAll((await _loadSource(src.$1))
        .where((e) => bookId == 'khalaf' || !e.fathOnly));
  }
  return entries;
}

/// مواضع صفحة واحدة بترتيب ورودها — يحمّل ملف الجزء الذي فيه
/// الصفحة فقط، لا كل أجزاء الرواية.
Future<List<ShawahidEntry>> shawahidForPage(String bookId, int page) async {
  for (final src in shawahidSources[shawahidDataId(bookId)] ??
      const <(String, int, int)>[]) {
    if (page >= src.$2 && page <= src.$3) {
      final all = await _loadSource(src.$1);
      return [
        for (final e in all)
          if (e.page == page && (bookId == 'khalaf' || !e.fathOnly)) e
      ];
    }
  }
  return const [];
}
