#!/usr/bin/env bash
# تجهيز مشروع مصحف للرفع على GitHub والبناء السحابي.
# الاستخدام:
#   chmod +x setup.sh
#   ./setup.sh
set -e
cd "$(dirname "$0")"

if ! command -v git >/dev/null 2>&1; then
  echo "git غير مثبت. ثبّت git أولاً."
  exit 1
fi

git init -q 2>/dev/null || true
git add -A
git commit -m "Mushaf app — first version" 2>/dev/null || echo "لا توجد تغييرات جديدة للـ commit."

echo ""
echo "تم تجهيز المشروع. الخطوات التالية:"
echo "1) أنشئ مستودعاً جديداً على GitHub (مثلاً: mushaf-app)"
echo "2) اربطه وارفع الكود:"
echo "   git remote add origin https://github.com/<اسمك>/mushaf-app.git"
echo "   git branch -M main"
echo "   git push -u origin main"
echo "3) من GitHub افتح: Actions ← Build iOS IPA ← Run workflow"
echo "4) بعد انتهاء البناء حمّل ملف Mushaf-ipa من Artifacts"
echo "5) ثبّته على الآيفون بـ Sideloadly (راجع README.md)"
