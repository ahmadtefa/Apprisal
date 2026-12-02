import '../models/sheets.dart';

/// Day limits for the alerts. Each list is the three levels, lowest first.
/// A level is reached when the days are equal to or above its limit (the bound
/// is inclusive). The limits live in settings, not in code.
class AlertRules {
  const AlertRules({this.offerDays = const [14, 21, 30], this.accountDays = const [30, 60, 90]});

  /// Days an offer may wait for an answer.
  final List<int> offerDays;

  /// Days an account may go without a done visit.
  final List<int> accountDays;

  /// Why these limits are refused, or null when they are fine: three whole
  /// numbers, at least 1, each larger than the one before.
  static String? check(List<int> days) {
    if (days.length != 3) return 'count';
    for (var i = 0; i < 3; i++) {
      if (days[i] < 1) return 'min';
      if (i > 0 && days[i] <= days[i - 1]) return 'order';
    }
    return null;
  }

  Map<String, dynamic> toJson() => {'offerDays': offerDays, 'accountDays': accountDays};

  factory AlertRules.fromJson(Map<String, dynamic>? j) {
    List<int> read(Object? v, List<int> fallback) {
      if (v is! List) return fallback;
      final out = [for (final e in v) if (e is num) e.toInt()];
      return check(out) == null ? out : fallback;
    }

    return AlertRules(offerDays: read(j?['offerDays'], const [14, 21, 30]), accountDays: read(j?['accountDays'], const [30, 60, 90]));
  }
}

enum AlertKind { staleOffer, unvisitedAccount }

class AlertItem {
  const AlertItem({required this.kind, required this.level, required this.repId, required this.refId, required this.title, required this.days});

  final AlertKind kind;

  /// 1 to 3.
  final int level;
  final String repId;

  /// The opportunity id or the account id.
  final String refId;
  final String title;

  /// Days waiting, or null for an account nobody has visited.
  final int? days;
}

int _level(int days, List<int> limits) {
  var level = 0;
  for (var i = 0; i < limits.length; i++) {
    if (days >= limits[i]) level = i + 1;
  }
  return level;
}

int _daysBetween(DateTime from, DateTime to) {
  final a = DateTime(from.year, from.month, from.day);
  final b = DateTime(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Every alert for [today], worst first. [repId] limits it to one rep.
/// An offer with no date is never an alert (its age is unknown). An offer with
/// an answer (an actual amount or an actual date) is closed. A deleted record
/// is ignored. A future date counts as 0 days.
List<AlertItem> buildAlerts(SheetsData sheets, AlertRules rules, DateTime today, {String? repId}) {
  final out = <AlertItem>[];
  for (final o in sheets.opportunities) {
    if (o.deleted || !o.offer || o.offerDate == null) continue;
    if (o.actualAmount > 0 || o.actualDate != null) continue;
    if (repId != null && o.repId != repId) continue;
    final days = _daysBetween(o.offerDate!, today).clamp(0, 1000000);
    final level = _level(days, rules.offerDays);
    if (level == 0) continue;
    final name = o.accountId.isNotEmpty && sheets.accountName(o.accountId).isNotEmpty ? sheets.accountName(o.accountId) : o.customer;
    out.add(AlertItem(kind: AlertKind.staleOffer, level: level, repId: o.repId, refId: o.id, title: name, days: days));
  }
  for (final a in sheets.accounts) {
    if (a.deleted || a.repId.isEmpty) continue;
    if (repId != null && a.repId != repId) continue;
    DateTime? last;
    for (final v in sheets.visits) {
      if (v.deleted || v.accountId != a.id || v.done != true) continue;
      if (last == null || v.date.isAfter(last)) last = v.date;
    }
    if (last == null) {
      out.add(AlertItem(kind: AlertKind.unvisitedAccount, level: 3, repId: a.repId, refId: a.id, title: a.name, days: null));
      continue;
    }
    final days = _daysBetween(last, today).clamp(0, 1000000);
    final level = _level(days, rules.accountDays);
    if (level == 0) continue;
    out.add(AlertItem(kind: AlertKind.unvisitedAccount, level: level, repId: a.repId, refId: a.id, title: a.name, days: days));
  }
  out.sort((x, y) {
    final byLevel = y.level.compareTo(x.level);
    if (byLevel != 0) return byLevel;
    return (y.days ?? 1 << 30).compareTo(x.days ?? 1 << 30);
  });
  return out;
}

/// Competition ranking: equal scores share a position and the next position
/// skips (1, 2, 2, 4). [scores] must already be sorted best first.
List<int> competitionRanks(List<num> scores) {
  final out = <int>[];
  for (var i = 0; i < scores.length; i++) {
    out.add(i > 0 && scores[i] == scores[i - 1] ? out[i - 1] : i + 1);
  }
  return out;
}
