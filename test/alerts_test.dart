import 'package:apprisal/alerts/alerts.dart';
import 'package:apprisal/i18n.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/sheets.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 30);
DateTime _ago(int days) => _today.subtract(Duration(days: days));

Opportunity _offer(String id, {DateTime? date, String rep = 'r1', num actual = 0, DateTime? actualDate, bool offer = true, bool deleted = false}) => Opportunity(
      id: id,
      repId: rep,
      customer: 'عميل $id',
      offer: offer,
      offerDate: date,
      actualAmount: actual,
      actualDate: actualDate,
      deleted: deleted,
      updatedAt: _today,
    );

void main() {
  const rules = AlertRules();

  test('an offer reaches a level when its days equal the limit, and not before', () {
    final s = SheetsData(opportunities: [
      _offer('a', date: _ago(13)),
      _offer('b', date: _ago(14)),
      _offer('c', date: _ago(21)),
      _offer('d', date: _ago(30)),
      _offer('e', date: _ago(45)),
      _offer('f', date: _ago(3)),
    ]);
    final alerts = buildAlerts(s, rules, _today);
    final byId = {for (final a in alerts) a.refId: a.level};
    expect(byId.containsKey('a'), isFalse);
    expect(byId.containsKey('f'), isFalse);
    expect(byId['b'], 1);
    expect(byId['c'], 2);
    expect(byId['d'], 3);
    expect(byId['e'], 3);
    expect(alerts.length, 4);
    expect(alerts.first.level, 3);
  });

  test('answered, undated, deleted and non-offer rows are never alerts', () {
    final s = SheetsData(opportunities: [
      _offer('paid', date: _ago(40), actual: 500),
      _offer('dated', date: _ago(40), actualDate: _ago(2)),
      _offer('nodate'),
      _offer('gone', date: _ago(40), deleted: true),
      _offer('notoffer', date: _ago(40), offer: false),
      _offer('future', date: _today.add(const Duration(days: 5))),
    ]);
    expect(buildAlerts(s, rules, _today), isEmpty);
  });

  test('an answered offer leaves the alerts, a rep sees only her own', () {
    final s = SheetsData(opportunities: [_offer('x', date: _ago(30)), _offer('y', date: _ago(30), rep: 'r2')]);
    expect(buildAlerts(s, rules, _today).length, 2);
    expect(buildAlerts(s, rules, _today, repId: 'r2').map((a) => a.refId), ['y']);
    s.opportunities.first.actualAmount = 100;
    expect(buildAlerts(s, rules, _today).map((a) => a.refId), ['y']);
  });

  test('an account with no done visit for the limit is alerted, one never visited is level 3', () {
    Account acc(String id) => Account(id: id, name: 'حساب $id', repId: 'r1', updatedAt: _today);
    Visit visit(String acct, int ago, {bool? done = true}) => Visit(id: '$acct$ago', repId: 'r1', date: _ago(ago), accountId: acct, done: done, updatedAt: _today);
    final s = SheetsData(
      accounts: [acc('a1'), acc('a2'), acc('a3'), acc('a4')],
      visits: [visit('a1', 10), visit('a1', 100, done: true), visit('a2', 45), visit('a3', 20, done: false), visit('a3', 95)],
    );
    final byId = {for (final a in buildAlerts(s, rules, _today)) a.refId: a};
    expect(byId.containsKey('a1'), isFalse);
    expect(byId['a2']!.level, 1);
    expect(byId['a3']!.level, 3);
    expect(byId['a4']!.level, 3);
    expect(byId['a4']!.days, isNull);
  });

  test('limits must be three whole numbers, at least 1 and rising', () {
    expect(AlertRules.check([14, 21, 30]), isNull);
    expect(AlertRules.check([0, 21, 30]), 'min');
    expect(AlertRules.check([-1, 21, 30]), 'min');
    expect(AlertRules.check([21, 14, 30]), 'order');
    expect(AlertRules.check([14, 14, 30]), 'order');
    expect(AlertRules.check([14, 21]), 'count');
  });

  test('limits survive a save and a bad stored value falls back to the defaults', () {
    final s = AppSettings.defaults()..alertRules = const AlertRules(offerDays: [7, 10, 20], accountDays: [15, 30, 60]);
    final back = AppSettings.fromJson(s.toJson());
    expect(back.alertRules.offerDays, [7, 10, 20]);
    expect(back.alertRules.accountDays, [15, 30, 60]);
    final bad = AlertRules.fromJson({'offerDays': [0, 5, 3], 'accountDays': 'x'});
    expect(bad.offerDays, [14, 21, 30]);
    expect(bad.accountDays, [30, 60, 90]);
  });

  test('equal scores share a position and the next one skips', () {
    expect(competitionRanks([92, 85, 85, 70]), [1, 2, 2, 4]);
    expect(competitionRanks([90, 90, 90]), [1, 1, 1]);
    expect(competitionRanks([]), <int>[]);
  });

  test('Arabic and English hold the same keys', () {
    expect(S.en.keys.toSet(), S.ar.keys.toSet());
  });
}
