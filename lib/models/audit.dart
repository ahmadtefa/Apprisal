/// One line in the trail: who did what, and when.
class AuditEntry {
  AuditEntry({required this.at, required this.action, required this.detail, this.by = ''});

  final DateTime at;
  final String action;
  final String detail;
  final String by;

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'action': action,
        'detail': detail,
        'by': by,
      };

  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
        at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
        action: '${j['action'] ?? ''}',
        detail: '${j['detail'] ?? ''}',
        by: '${j['by'] ?? ''}',
      );
}
