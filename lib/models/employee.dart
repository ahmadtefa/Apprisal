import '../security/pin.dart';

/// A sales rep. Employees are never hard-deleted once they have an evaluation;
/// they are deactivated, so their history stays readable.
class Employee {
  Employee({
    required this.id,
    required this.name,
    this.region = '',
    this.department = '',
    this.active = true,
    PinSlot? pin,
    required this.createdAt,
    required this.updatedAt,
  }) : pin = pin ?? PinSlot();

  final String id;
  String name;
  String region;
  String department;
  bool active;

  /// This rep's PIN. Never written to an export file.
  PinSlot pin;
  DateTime createdAt;
  DateTime updatedAt;

  Map<String, dynamic> toJson({bool withPin = true}) => {
        'id': id,
        'name': name,
        'region': region,
        'department': department,
        'active': active,
        if (withPin) 'pin': pin.toJson(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        region: '${j['region'] ?? ''}',
        department: '${j['department'] ?? ''}',
        active: j['active'] != false,
        pin: PinSlot.fromJson(j['pin']),
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
        updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.now(),
      );
}
