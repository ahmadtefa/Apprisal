import 'package:flutter/widgets.dart';

import 'i18n.dart';

/// English display names for the built-in scoring template. A label the shop
/// renamed is not in this table, so it is shown exactly as typed.
const Map<String, String> templateEn = {
  'المبيعات': 'Sales',
  'تحقيق المستهدف': 'Target achievement',
  'نسبة تحقيق المستهدف': 'Target achievement percentage',
  'اكتب نسبة التحقيق في الربع (١٠٠ = المستهدف كامل). الدرجة = النسبة من ١٠٠.':
      'Enter the achievement percentage for the quarter (100 = full target). The score is the percentage out of 100.',
  'عدد العملاء المباع لهم': 'Number of customers sold to',
  'عدد العملاء': 'Number of customers',
  '٦ عملاء أو أكثر = الدرجة كاملة، ٤ إلى ٥ = نصف الدرجة، أقل من ٤ = صفر.':
      '6 customers or more = full score, 4 to 5 = half the score, fewer than 4 = zero.',
  'عدد الأصناف المباعة': 'Number of items sold',
  'عدد الأصناف': 'Number of items',
  '٥ أصناف أو أكثر = كاملة، ٢ إلى ٤ = ٢٥، صنف واحد = ١٠، ولا صنف = صفر.':
      '5 items or more = full score, 2 to 4 = 25, one item = 10, no items = zero.',
  'المبيعات لمجموعات كبرى أو عملاء Class A': 'Sales to major groups or Class A customers',
  'المبيعات لمجموعات كبرى / عملاء Class A': 'Sales to major groups / Class A customers',
  'الدرجة كاملة أو صفر.': 'Full score or zero.',
  'المبيعات تجهيز لعملاء turn key': 'Turn-key fit-out sales to customers',
  'الكفاءات الأساسية': 'Core competencies',
  'الإلمام بالوظيفة': 'Job knowledge',
  'معرفة المنتجات': 'Product knowledge',
  'معرفة الأسعار والسياسات': 'Knowledge of prices and policies',
  'معرفة إجراءات البيع والأنظمة': 'Knowledge of sales procedures and systems',
  'تطبيق المعرفة في الميدان': 'Applying knowledge in the field',
  'التركيز والاهتمام بالعملاء': 'Customer focus and care',
  'فهم احتياجات العميل': 'Understanding customer needs',
  'المتابعة بعد البيع': 'After-sales follow-up',
  'التعامل مع الشكاوى': 'Handling complaints',
  'بناء علاقات طويلة الأمد': 'Building long-term relationships',
  'المساهمة في نجاح الفريق': 'Contribution to team success',
  'التعاون مع الزملاء': 'Cooperation with colleagues',
  'مشاركة المعلومات': 'Sharing information',
  'دعم أهداف الفريق': 'Supporting team goals',
  'تقبل الملاحظات': 'Accepting feedback',
  'مهارات التواصل': 'Communication skills',
  'وضوح العرض': 'Clarity of presentation',
  'حسن الإصغاء': 'Good listening',
  'كتابة التقارير والرسائل': 'Writing reports and messages',
  'الإقناع والتفاوض': 'Persuasion and negotiation',
  'إتقان العمل': 'Work mastery',
  'الدقة': 'Accuracy',
  'جودة الأداء': 'Quality of performance',
  'إنجاز المهام في وقتها': 'Finishing tasks on time',
  'استخدام أدوات العمل بشكل صحيح': 'Using work tools correctly',
  'الكفاءات الشخصية': 'Personal competencies',
  'الإنضباط والإلتزام بالمواعيد': 'Discipline and punctuality',
  'الحضور في الموعد': 'Arriving on time',
  'الالتزام بجدول الزيارات': 'Keeping to the visit schedule',
  'الانتظام في الحضور': 'Regular attendance',
  'تسليم التقارير في موعدها': 'Handing in reports on time',
  'القدرة على التكيف والمرونة': 'Adaptability and flexibility',
  'التكيف مع تغيّر الخطة': 'Adapting to plan changes',
  'العمل تحت الضغط': 'Working under pressure',
  'قبول المهام الجديدة': 'Accepting new tasks',
  'تعلّم الأنظمة الجديدة': 'Learning new systems',
  'الكفاءات الوظيفية': 'Functional competencies',
  'التخطيط والتنظيم': 'Planning and organizing',
  'تخطيط الزيارات': 'Planning visits',
  'تنظيم خط السير والوقت': 'Organizing route and time',
  'متابعة تحقيق المستهدف': 'Tracking target achievement',
  'ترتيب أولويات العملاء': 'Prioritizing customers',
  'السلوك المهني': 'Professional conduct',
  'المظهر العام': 'General appearance',
  'الأمانة والنزاهة': 'Honesty and integrity',
  'احترام سياسات الشركة': 'Respecting company policies',
  'احترام العملاء والزملاء': 'Respecting customers and colleagues',
  'الإبداع': 'Creativity',
  'أفكار جديدة للبيع': 'New ideas for selling',
  'حل المشكلات بطرق جديدة': 'Solving problems in new ways',
  'فتح عملاء وأسواق جديدة': 'Opening new customers and markets',
};

/// The text to show for a template label or hint: the English name when the
/// language is English and the text is one of the built-in ones.
String tpl(BuildContext context, String text) {
  if (context.lang == Lang.en) return templateEn[text] ?? text;
  // Western digits everywhere, as decided: the stored hints use Arabic-Indic ones.
  const indic = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in text.split('')) {
    final i = indic.indexOf(ch);
    b.write(i < 0 ? ch : '$i');
  }
  return b.toString();
}
