import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/models/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the language defaults to Arabic and is kept in the saved settings', () async {
    final store = Store(MemoryRepository());
    await store.load();
    expect(store.lang, 'ar');
    await store.setLanguage('en');
    expect(store.lang, 'en');
    final back = AppSettings.fromJson(store.data.settings.toJson());
    expect(back.lang, 'en');
    await store.setLanguage('xx');
    expect(store.lang, 'ar');
  });
}
