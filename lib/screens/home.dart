import 'package:flutter/material.dart';

import '../data/store.dart';
import '../design.dart';
import '../i18n.dart';
import 'alerts_screen.dart';
import 'employees_screen.dart';
import 'lang_button.dart';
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
    final manager = widget.store.isManager;
    final repId = widget.store.session?.repId;
    final tabs = <(String, Widget)>[
      (
        context.t('tab.evaluations'),
        EvaluationsScreen(
          store: widget.store,
          year: _year,
          quarter: _quarter,
          onPeriodChanged: (y, q) => setState(() {
            _year = y;
            _quarter = q;
          }),
        )
      ),
      if (manager) (context.t('tab.employees'), EmployeesScreen(store: widget.store)),
      (context.t('tab.ranking'), RankingScreen(store: widget.store, year: _year, quarter: _quarter)),
      (context.t('tab.alerts'), AlertsScreen(store: widget.store, repId: manager ? null : repId)),
      (context.t('tab.sheets'), SheetsScreen(store: widget.store)),
      if (manager) (context.t('tab.settings'), SettingsScreen(store: widget.store)),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: T.s4,
          actions: [
            LangButton(store: widget.store),
            if (widget.store.gateRequired)
              IconButton(
                key: const Key('logout'),
                tooltip: context.t('login.logout'),
                icon: const Icon(Icons.logout),
                onPressed: widget.store.logout,
              ),
          ],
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
                  Text(context.t('app.tagline'), style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                ],
              ),
            ],
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final t in tabs) Tab(text: t.$1)],
          ),
        ),
        body: TabBarView(children: [for (final t in tabs) t.$2]),
      ),
    );
  }
}
