import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Rules for the rep and manager PINs: six digits, five wrong tries lock the PIN
/// for fifteen minutes. The PIN itself is stored only as a salted hash.
const int pinLength = 6;
const int maxPinFailures = 5;
const Duration pinLockTime = Duration(minutes: 15);

/// Arabic-Indic and Persian digits become Western digits, so a PIN typed on an
/// Arabic keyboard is the same PIN.
String normalizeDigits(String s) {
  final out = StringBuffer();
  for (final r in s.trim().runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      out.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      out.writeCharCode(0x30 + r - 0x06F0);
    } else {
      out.writeCharCode(r);
    }
  }
  return out.toString();
}

/// null when [pin] is exactly six digits.
String? checkPinFormat(String pin) => RegExp(r'^\d{6}$').hasMatch(normalizeDigits(pin)) ? null : 'format';

String _salt() {
  final r = Random.secure();
  return [for (var i = 0; i < 16; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

String _hash(String pin, String salt) => sha256.convert(utf8.encode('$salt:${normalizeDigits(pin)}')).toString();

/// One PIN with its wrong-try counter and lock. Used for each rep and for the manager.
class PinSlot {
  PinSlot({this.stored = '', this.failures = 0, this.failedTotal = 0, this.lockedUntil, this.setAt});

  /// "salt$hash", or empty when no PIN is set.
  String stored;

  /// Wrong tries since the last good one or the last lock.
  int failures;

  /// Wrong tries ever, kept for the manager to read.
  int failedTotal;
  DateTime? lockedUntil;
  DateTime? setAt;

  bool get isSet => stored.isNotEmpty;

  bool isLocked(DateTime now) => lockedUntil != null && now.isBefore(lockedUntil!);

  void set(String pin, DateTime now) {
    final salt = _salt();
    stored = '$salt\$${_hash(pin, salt)}';
    failures = 0;
    lockedUntil = null;
    setAt = now;
  }

  void unlock() {
    failures = 0;
    lockedUntil = null;
  }

  /// 'ok', 'wrong', 'locked' (also while a lock runs, even with the right PIN)
  /// or 'noPin'.
  String attempt(String pin, DateTime now) {
    if (!isSet) return 'noPin';
    if (isLocked(now)) return 'locked';
    if (lockedUntil != null) unlock();
    final at = stored.indexOf('\$');
    final good = at > 0 && _hash(pin, stored.substring(0, at)) == stored.substring(at + 1);
    if (good) {
      failures = 0;
      return 'ok';
    }
    failures++;
    failedTotal++;
    if (failures >= maxPinFailures) {
      lockedUntil = now.add(pinLockTime);
      failures = 0;
      return 'locked';
    }
    return 'wrong';
  }

  Map<String, dynamic> toJson() => {
        'stored': stored,
        'failures': failures,
        'failedTotal': failedTotal,
        'lockedUntil': lockedUntil?.toIso8601String(),
        'setAt': setAt?.toIso8601String(),
      };

  factory PinSlot.fromJson(Object? j) {
    if (j is! Map) return PinSlot();
    return PinSlot(
      stored: '${j['stored'] ?? ''}',
      failures: (j['failures'] as num?)?.toInt() ?? 0,
      failedTotal: (j['failedTotal'] as num?)?.toInt() ?? 0,
      lockedUntil: DateTime.tryParse('${j['lockedUntil']}'),
      setAt: DateTime.tryParse('${j['setAt']}'),
    );
  }
}
