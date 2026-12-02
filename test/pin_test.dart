import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/repository.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/i18n.dart';
import 'package:apprisal/models/employee.dart';
import 'package:apprisal/security/pin.dart';
import 'package:flutter_test/flutter_test.dart';

Future<(Store, Employee, Employee)> _setup() async {
  final store = Store(MemoryRepository());
  await store.load();
  store.data.settings.managerName = 'المدير';
  final a = await store.addEmployee(name: 'مندوب 1');
  final b = await store.addEmployee(name: 'مندوب 2');
  return (store, a, b);
}

void main() {
  test('a PIN is six digits, Arabic digits count as the same digits', () {
    expect(checkPinFormat('123456'), isNull);
    expect(checkPinFormat('١٢٣٤٥٦'), isNull);
    expect(checkPinFormat('12345'), 'format');
    expect(checkPinFormat('1234567'), 'format');
    expect(checkPinFormat('12a456'), 'format');
    final slot = PinSlot()..set('١٢٣٤٥٦', DateTime(2026, 1, 1));
    expect(slot.attempt('123456', DateTime(2026, 1, 1)), 'ok');
  });

  test('the stored PIN is a salted hash: never the PIN, different each time', () {
    final a = PinSlot()..set('123456', DateTime(2026, 1, 1));
    final b = PinSlot()..set('123456', DateTime(2026, 1, 1));
    expect(a.stored.contains('123456'), isFalse);
    expect(a.stored, isNot(b.stored));
  });

  test('five wrong tries lock for 15 minutes, the right PIN is refused during the lock, then works', () {
    final t0 = DateTime(2026, 1, 1, 10);
    final slot = PinSlot()..set('123456', t0);
    for (var i = 0; i < 4; i++) {
      expect(slot.attempt('000000', t0), 'wrong');
    }
    expect(slot.attempt('000000', t0), 'locked');
    expect(slot.attempt('123456', t0.add(const Duration(minutes: 14))), 'locked');
    expect(slot.attempt('123456', t0.add(const Duration(minutes: 15, seconds: 1))), 'ok');
    expect(slot.failedTotal, 5);
    expect(slot.failures, 0);
  });

  test('no PIN set means no sign-in is asked and the device is the manager', () async {
    final (store, _, _) = await _setup();
    expect(store.gateRequired, isFalse);
    expect(store.isManager, isTrue);
    expect(store.signedIn, isTrue);
  });

  test('rep PINs need the manager PIN first, and then the gate closes', () async {
    final (store, a, _) = await _setup();
    expect(await store.setRepPin(a.id, '123456'), 'needManagerPin');
    expect(await store.setManagerPin('111111'), isNull);
    expect(store.gateRequired, isTrue);
    expect(await store.setRepPin(a.id, '12345'), 'format');
    expect(await store.setRepPin(a.id, '222222'), isNull);
    store.logout();
    expect(store.signedIn, isFalse);
    expect(store.isManager, isFalse);
  });

  test('a rep signs in with her PIN, sees only herself, and cannot reach manager actions', () async {
    final (store, a, b) = await _setup();
    await store.setManagerPin('111111');
    await store.setRepPin(a.id, '222222');
    await store.setRepPin(b.id, '333333');
    store.logout();
    expect(await store.loginRep(a.id, '333333'), 'wrong');
    expect(await store.loginRep(a.id, '222222'), 'ok');
    expect(store.isManager, isFalse);
    expect(store.employees.map((e) => e.name), ['مندوب 1']);
    await expectLater(store.setRepPin(b.id, '444444'), throwsA(isA<PermissionDenied>()));
    await expectLater(store.unlockRep(b.id), throwsA(isA<PermissionDenied>()));
    await expectLater(store.addEmployee(name: 'x'), throwsA(isA<PermissionDenied>()));
    await expectLater(store.saveSettings(store.settings.copy()), throwsA(isA<PermissionDenied>()));
    await expectLater(store.ensureEvaluation(b, 2026, 1), throwsA(isA<PermissionDenied>()));
    await expectLater(store.importJson('{}'), throwsA(isA<PermissionDenied>()));
    expect((await store.ensureEvaluation(a, 2026, 1)).employeeId, a.id);
    expect(await store.loginRep(b.id, '333333'), 'ok');
    expect(store.employees.map((e) => e.name), ['مندوب 2']);
  });

  test('the manager signs in with the manager PIN, sees every rep, and a rep PIN is not the manager PIN', () async {
    final (store, a, _) = await _setup();
    await store.setManagerPin('111111');
    await store.setRepPin(a.id, '222222');
    store.logout();
    expect(await store.loginManager('222222'), 'wrong');
    expect(await store.loginManager('111111'), 'ok');
    expect(store.isManager, isTrue);
    expect(store.employees.length, 2);
  });

  test('a rep locked out stays locked until the manager unlocks her, and the log never holds a PIN', () async {
    final (store, a, _) = await _setup();
    await store.setManagerPin('111111');
    await store.setRepPin(a.id, '222222');
    store.logout();
    for (var i = 0; i < 5; i++) {
      await store.loginRep(a.id, '999999');
    }
    expect(await store.loginRep(a.id, '222222'), 'locked');
    expect(await store.loginManager('111111'), 'ok');
    await store.unlockRep(a.id);
    expect(await store.loginRep(a.id, '222222'), 'ok');
    final log = store.data.audit.map((e) => '${e.action} ${e.detail}').join('\n');
    for (final pin in ['111111', '222222', '999999']) {
      expect(log.contains(pin), isFalse);
    }
    expect(log.contains('محاولة دخول فاشلة'), isTrue);
    expect(log.contains('تعيين رقم سري لمندوب'), isTrue);
  });

  test('changing a PIN kills the old one at once, and the change is logged with the manager name', () async {
    final (store, a, _) = await _setup();
    await store.setManagerPin('111111');
    await store.setRepPin(a.id, '222222');
    await store.setRepPin(a.id, '555555');
    store.logout();
    expect(await store.loginRep(a.id, '222222'), 'wrong');
    expect(await store.loginRep(a.id, '555555'), 'ok');
    expect(store.data.audit.any((e) => e.detail.contains('المدير')), isTrue);
  });

  test('no PIN is written to an export file, and an import never wipes the PINs on this device', () async {
    final (store, a, _) = await _setup();
    await store.setManagerPin('111111');
    await store.setRepPin(a.id, '222222');
    final text = store.exportJson();
    expect(text.contains('stored'), isFalse);
    expect(text.contains(a.pin.stored), isFalse);
    // The file as another device would send it: the same rep, newer, without a PIN.
    final incoming = AppData.fromJson(store.data.toJson(forExport: true));
    for (final e in incoming.employees) {
      e.updatedAt = DateTime.now().add(const Duration(days: 1));
    }
    expect(store.data.employeeById(a.id)!.pin.isSet, isTrue);
    expect(mergeInto(store.data, incoming).changed, isTrue);
    expect(store.data.employeeById(a.id)!.pin.isSet, isTrue);
    expect(await store.loginRep(a.id, '222222'), 'ok');
  });

  test('PINs survive a save and a reload', () async {
    final store = Store(MemoryRepository());
    await store.load();
    await store.setManagerPin('111111');
    final again = Store(MemoryRepository(AppData.fromJson(store.data.toJson())));
    await again.load();
    expect(again.gateRequired, isTrue);
    expect(await again.loginManager('111111'), 'ok');
  });

  test('the new words exist in both languages', () {
    for (final k in ['login.title', 'pin.set', 'pin.err.format', 'login.err.locked', 'tab.sheets']) {
      expect(S.ar.containsKey(k), isTrue);
      expect(S.en.containsKey(k), isTrue);
    }
  });
}
