import 'repository.dart';

/// An in-memory store for tests and for the first run before a file exists.
class MemoryRepository implements Repository {
  MemoryRepository([AppData? initial]) : _data = initial ?? AppData.empty();

  AppData _data;
  int saves = 0;

  @override
  Future<AppData> load() async => _data;

  @override
  Future<void> save(AppData data) async {
    _data = data;
    saves++;
  }
}
