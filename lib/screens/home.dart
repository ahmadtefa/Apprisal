import 'package:flutter/material.dart';

import '../data/store.dart';
import '../design.dart';
import 'alerts_screen.dart';
import 'employees_screen.dart';
import 'evaluations_screen.dart';
import 'ranking_screen.dart';
import 'sheets_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, this.initialYear, this.initialQuarter});

  final Store store;
  final int? initialYear;
  final int? initialQuarter;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _year = widget.initialYear ?? DateTime.now().year;
  late int _quarter = widget.initialQuarter ?? ((DateTime.now().month - 1) ~/ 3) + 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: T.s4,
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(T.rSm)),
                child: const Icon(Icons.assessment_outlined, size: 20, color: Colors.white),
              ),
              const SizedBox(width: T.s3),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Apprisal', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  Text('تقييم أداء مندوبي المبيعات', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                ],
              ),
            ],
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'التقييمات'),
              Tab(text: 'المندوبون'),
              Tab(text: 'الترتيب'),
              Tab(text: 'التنبيهات'),
              Tab(text: 'الشيتات'),
              Tab(text: 'الإعدادات'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            EvaluationsScreen(
              store: widget.store,
              year: _year,
              quarter: _quarter,
              onPeriodChanged: (y, q) => setState(() {
                _year = y;
                _quarter = q;
              }),
            ),
            EmployeesScreen(store: widget.store),
            RankingScreen(store: widget.store, year: _year, quarter: _quarter),
            AlertsScreen(store: widget.store),
            SheetsScreen(store: widget.store),
            SettingsScreen(store: widget.store),
          ],
        ),
      ),
    );
  }
}
