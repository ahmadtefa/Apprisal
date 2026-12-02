@Tags(['mockups'])
library;

import 'dart:io';

import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/repository.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/design.dart';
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

/// Fills an evaluation up to [score] of 500, so the mockups show real numbers.
Evaluation scoredFor(Employee emp, int year, int quarter, int score, {bool signed = false}) {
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
    createdAt: DateTime(year, 3, 1),
    updatedAt: DateTime(year, 3, 20),
  );
  var left = score;
  for (final line in template.allLines) {
    if (left <= 0) break;
    final entry = e.entry(line.key);
    if (line.kind == LineKind.percent) {
      final v = left >= line.max ? line.max : left;
      entry.input = v;
      entry.target = 100;
      left -= v;
    } else if (line.kind == LineKind.bands) {
      final bands = List<ScoreBand>.from(line.bands)..sort((a, b) => b.score.compareTo(a.score));
      for (final b in bands) {
        if (b.score <= left) {
          entry.input = b.atLeast;
          left -= b.score;
          break;
        }
      }
    } else if (line.kind == LineKind.toggle) {
      if (line.max <= left) {
        entry.flag = true;
        left -= line.max;
      } else {
        entry.flag = false;
      }
    } else {
      final v = left >= line.max ? line.max : left;
      entry.manager = v;
      entry.self = (v - 1) < 0 ? 0 : v - 1;
      left -= v;
    }
  }
  if (signed) {
    e.status = 'signed';
    e.managerName = 'أحمد القليتى';
    e.managerSignedAt = DateTime(year, 3, 25, 11, 30);
    e.employeeSignature = emp.name;
    e.employeeSignedAt = DateTime(year, 3, 26, 9, 10);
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
    scoredFor(reps[0], 2026, 1, 452, signed: true),
    scoredFor(reps[1], 2026, 1, 398, signed: true),
    scoredFor(reps[2], 2026, 1, 331),
    scoredFor(reps[3], 2026, 1, 286),
    scoredFor(reps[0], 2025, 4, 410, signed: true),
  ];
  return AppData(employees: reps, evaluations: evaluations, settings: AppSettings.defaults(), audit: []);
}

Future<Store> pumpStore() async {
  final store = Store(MemoryRepository(seedData()));
  await store.load();
  return store;
}

Widget wrap(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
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
    await tester.pumpWidget(wrap(HomeScreen(store: store)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home-1280.png'));
  });

  testWidgets('home at 360 (Android)', (tester) async {
    await setSize(tester, const Size(360, 800));
    final store = await pumpStore();
    await tester.pumpWidget(wrap(HomeScreen(store: store)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(HomeScreen), matchesGoldenFile('goldens/home-360.png'));
  });

  testWidgets('evaluation mid-fill at 1280', (tester) async {
    await setSize(tester, const Size(1280, 1400));
    final store = await pumpStore();
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 1);
    e.status = 'draft';
    e.managerSignedAt = null;
    await tester.pumpWidget(wrap(EvaluationScreen(store: store, evaluation: e)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationScreen), matchesGoldenFile('goldens/evaluation-1280.png'));
  });

  testWidgets('evaluation mid-fill at 360', (tester) async {
    await setSize(tester, const Size(360, 900));
    final store = await pumpStore();
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 1);
    e.status = 'draft';
    e.managerSignedAt = null;
    await tester.pumpWidget(wrap(EvaluationScreen(store: store, evaluation: e)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationScreen), matchesGoldenFile('goldens/evaluation-360.png'));
  });

  testWidgets('summary at 1280', (tester) async {
    await setSize(tester, const Size(900, 700));
    final store = await pumpStore();
    final e = store.data.evaluations.firstWhere((x) => x.employeeId == 'p1' && x.quarter == 1);
    await tester.pumpWidget(wrap(Scaffold(body: SingleChildScrollView(child: EvaluationSummary(evaluation: e, settings: store.settings)))));
    await tester.pumpAndSettle();
    await expectLater(find.byType(EvaluationSummary), matchesGoldenFile('goldens/summary-1280.png'));
  });
}
