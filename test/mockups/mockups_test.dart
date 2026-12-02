@Tags(['mockups'])
library;

import 'dart:io';

import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/repository.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/design.dart';
import 'package:apprisal/i18n.dart';
import 'package:apprisal/models/employee.dart';
import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:apprisal/screens/evaluation_screen.dart';
import 'package:apprisal/screens/home.dart';
import 'package:apprisal/screens/summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

Future<void> loadFonts() async {
  final loader = FontLoader('IBMPlexSansArabic');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/IBMPlexSansArabic-$weight.ttf'));
  }
  await loader.load();
  // Flutter's test runner leaves the icon font out, so icons would be boxes.
  final iconPath = Platform.environment['MATERIAL_ICONS_FONT'];
  if (iconPath != null && File(iconPath).existsSync()) {
    final icons = FontLoader('MaterialIcons');
    icons.addFont(Future.value(ByteData.sublistView(File(iconPath).readAsBytesSync())));
    await icons.load();
  }
}

/// Fills an evaluation by section: [fr] is the share of each section's marks the rep
/// earns, with a little spread between lines so the numbers look like a real form.
/// Only the first [limit] lines are filled, so a draft can be mid-way.
Evaluation scoredBy(
  Employee emp,
  int year,
  int quarter,
  Map<String, double> fr, {
  bool signed = false,
  int limit = 1000,
}) {
  final template = ScoreTemplate.standard();
  final e = Evaluation(
    id: 'e-${emp.id}-$year-$quarter',
    employeeId: emp.id,
    employeeName: emp.name,
    region: emp.region,
    department: emp.department,
    year: year,
    quarter: quarter,
    template: template,
    createdAt: DateTime(year, quarter * 3, 1),
    updatedAt: DateTime(year, quarter * 3, 20),
  );
  var n = 0;
  for (final section in template.sections) {
    final f = fr[section.key] ?? 0.7;
    for (final group in section.groups) {
      for (final line in group.lines) {
        if (n++ >= limit) continue;
        final entry = e.entry(line.key);
        switch (line.kind) {
          case LineKind.percent:
            entry.target = 2000000;
            entry.input = (2000000 * f).roundToDouble();
          case LineKind.bands:
            entry.input = f > 0.8 ? line.bands.first.atLeast : (f > 0.55 ? line.bands[1].atLeast : 2);
          case LineKind.toggle:
            entry.flag = f > (line.key.contains('turnkey') ? 0.85 : 0.6);
          case LineKind.score:
            final wobble = (n % 3 == 0) ? -1 : (n % 5 == 0 ? 1 : 0);
            final v = ((line.max * f).round() + wobble).clamp(0, line.max);
            entry.manager = v;
            entry.self = (v + (n % 2 == 0 ? 1 : 0)).clamp(0, line.max);
        }
      }
    }
  }
  if (signed) {
    e.status = 'signed';
    e.managerName = 'أحمد القليتى';
    e.managerSignedAt = DateTime(year, quarter * 3, 25, 11, 30);
    e.employeeSignature = emp.name;
    e.employeeSignedAt = DateTime(year, quarter * 3, 26, 9, 10);
  }
  return e;
}

AppData seedData() {
  final now = DateTime(2026, 3, 1);
  final reps = [
    Employee(id: 'p1', name: 'محمد سعيد', region: 'القاهرة', department: 'المبيعات', createdAt: now, updatedAt: now),
    Employee(id: 'p2', name: 'سامي عبد الله', region: 'الجيزة', department: 'المبيعات', createdAt: now, updatedAt: now),
    Employee(id: 'p3', name: 'هشام فتحي', region: 'الإسكندرية', department: 'المبيعات', createdAt: now, updatedAt: now),
    Employee(id: 'p4', name: 'كريم مصطفى', region: 'المنصورة', department: 'المبيعات', createdAt: now, updatedAt: now),
    Employee(id: 'p5', name: 'أيمن رشاد', region: 'أسيوط', department: 'المبيعات', createdAt: now, updatedAt: now),
  ];
  final evaluations = [
    // This quarter (Q4 2026).
    scoredBy(reps[0], 2026, 4, {'sales': 0.86, 'core': 0.9, 'personal': 0.75, 'functional': 0.6}, limit: 34),
    scoredBy(reps[1], 2026, 4, {'sales': 0.7, 'core': 0.82, 'personal': 0.9, 'functional': 0.68}, signed: true),
    scoredBy(reps[2], 2026, 4, {'sales': 0.5, 'core': 0.6, 'personal': 0.7, 'functional': 0.55}, limit: 12),
    // Last quarter (Q3 2026), all signed.
    scoredBy(reps[0], 2026, 3, {'sales': 0.78, 'core': 0.86, 'personal': 0.8, 'functional': 0.72}, signed: true),
    scoredBy(reps[1], 2026, 3, {'sales': 0.64, 'core': 0.78, 'personal': 0.85, 'functional': 0.6}, signed: true),
    scoredBy(reps[2], 2026, 3, {'sales': 0.55, 'core': 0.66, 'personal': 0.62, 'functional': 0.5}, signed: true),
    scoredBy(reps[3], 2026, 3, {'sales': 0.9, 'core': 0.94, 'personal': 0.88, 'functional': 0.84}, signed: true),
  ];
  return AppData(employees: reps, evaluations: evaluations, settings: AppSettings.defaults(), audit: []);
}

Future<Store> pumpStore() async {
  final store = Store(MemoryRepository(seedData()));
  await store.load();
  return store;
}

Widget wrap(Widget child, {bool dark = false}) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
      builder: (context, widget) => Directionality(textDirection: TextDirection.rtl, child: widget ?? const SizedBox.shrink()),
    );

Future<void> setSize(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    await loadFonts();
  });

  testWidgets('home at 1280 (Windows)', (tester) async {
    await setSize(tester, const Size(1280, 900));
    final store = await pumpStore();
    await tester.pumpWidget(wrap(HomeScreen(store: store, initialYear: 2026, initialQuarter: 4)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home-1280.png'));
  });

  testWidgets('home at 360 (Android)', (tester) async {
    await setSize(tester, const Size(360, 800));
    final store = await pumpStore();
    await tester.pumpWidget(wrap(HomeScreen(store: store, initialYear: 2026, initialQuarter: 4)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home-360.png'));
  });

  testWidgets('evaluation mid-fill at 1280', (tester) async {
    await setSize(tester, const Size(1280, 1400));
    final store = await pumpStore();
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 4);
    await tester.pumpWidget(wrap(EvaluationScreen(store: store, evaluation: e)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationScreen), matchesGoldenFile('goldens/evaluation-1280.png'));
  });

  testWidgets('evaluation mid-fill at 360', (tester) async {
    await setSize(tester, const Size(360, 900));
    final store = await pumpStore();
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 4);
    await tester.pumpWidget(wrap(EvaluationScreen(store: store, evaluation: e)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationScreen), matchesGoldenFile('goldens/evaluation-360.png'));
  });

  for (final w in [900, 360]) {
    testWidgets('summary at $w', (tester) async {
      await setSize(tester, Size(w.toDouble(), 700));
      final store = await pumpStore();
      final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p2' && x.quarter == 4);
      await tester.pumpWidget(wrap(Scaffold(body: SingleChildScrollView(child: EvaluationSummary(evaluation: e, settings: store.settings)))));
      await tester.pumpAndSettle();
      await expectLater(find.byType(EvaluationSummary), matchesGoldenFile('goldens/summary-$w.png'));
    });
  }

  testWidgets('home dark at 360', (tester) async {
    await setSize(tester, const Size(360, 800));
    final store = await pumpStore();
    await tester.pumpWidget(wrap(HomeScreen(store: store, initialYear: 2026, initialQuarter: 4), dark: true));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home-dark-360.png'));
  });

  Widget wrapEn(Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        home: AppLocale(lang: Lang.en, child: Directionality(textDirection: TextDirection.ltr, child: child)),
        builder: (context, widget) => AppLocale(lang: Lang.en, child: Directionality(textDirection: TextDirection.ltr, child: widget ?? const SizedBox.shrink())),
      );

  testWidgets('English home at 1280', (tester) async {
    await setSize(tester, const Size(1280, 900));
    final store = await pumpStore();
    await store.setLanguage('en');
    await tester.pumpWidget(wrapEn(HomeScreen(store: store, initialYear: 2026, initialQuarter: 4)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/en-home-1280.png'));
  });

  testWidgets('English evaluation at 1280', (tester) async {
    await setSize(tester, const Size(1280, 1400));
    final store = await pumpStore();
    await store.setLanguage('en');
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 4);
    await tester.pumpWidget(wrapEn(EvaluationScreen(store: store, evaluation: e)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationScreen), matchesGoldenFile('goldens/en-evaluation-1280.png'));
  });
}
