import 'dart:math';

final Random _rnd = Random.secure();

/// A short unique id for a record. Time first so ids sort roughly by creation,
/// then random so two devices cannot mint the same id in the same millisecond.
String newId() {
  final ms = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final a = _rnd.nextInt(2147483647).toRadixString(36);
  final b = _rnd.nextInt(2147483647).toRadixString(36);
  return '$ms-$a$b';
}
