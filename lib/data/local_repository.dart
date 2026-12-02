import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'repository.dart';

/// The local store: one JSON document in the app's own data folder.
///
/// A write goes to a temporary file and is renamed over the real one, so a
/// power cut in the middle of a save leaves the previous file intact instead of
/// a half-written one.
class LocalRepository implements Repository {
  LocalRepository({this.fileName = 'apprisal-data.json'});

  final String fileName;
  File? _file;

  Future<File> _resolve() async {
    final existing = _file;
    if (existing != null) return existing;
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    final f = File('${dir.path}${Platform.pathSeparator}$fileName');
    _file = f;
    return f;
  }

  @override
  Future<AppData> load() async {
    final f = await _resolve();
    if (!await f.exists()) return AppData.empty();
    final text = await f.readAsString();
    if (text.trim().isEmpty) return AppData.empty();
    final decoded = jsonDecode(text);
    if (decoded is! Map) return AppData.empty();
    return AppData.fromJson(decoded.cast<String, dynamic>());
  }

  @override
  Future<void> save(AppData data) async {
    final f = await _resolve();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
    if (await f.exists()) await f.delete();
    await tmp.rename(f.path);
  }

  /// Where the data file lives, shown in settings so a shop can copy it.
  Future<String> path() async => (await _resolve()).path;
}
