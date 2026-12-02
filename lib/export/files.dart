import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Saves [bytes] where the user chooses. Returns the saved path or file name,
/// or null when the user cancelled.
Future<String?> saveBytes(String fileName, Uint8List bytes, {List<String>? allowedExtensions}) async {
  if (Platform.isAndroid || Platform.isIOS) {
    // On phones the picker writes the file itself.
    return FilePicker.platform.saveFile(fileName: fileName, bytes: bytes, allowedExtensions: allowedExtensions, type: FileType.any);
  }
  final path = await FilePicker.platform.saveFile(fileName: fileName, allowedExtensions: allowedExtensions, type: FileType.any);
  if (path == null) return null;
  await File(path).writeAsBytes(bytes, flush: true);
  return path;
}

/// Lets the user pick one file and returns its bytes, or null when cancelled.
Future<Uint8List?> pickBytes({List<String>? allowedExtensions}) async {
  final res = await FilePicker.platform.pickFiles(
    type: allowedExtensions == null ? FileType.any : FileType.custom,
    allowedExtensions: allowedExtensions,
    withData: true,
  );
  if (res == null || res.files.isEmpty) return null;
  final f = res.files.first;
  if (f.bytes != null) return f.bytes;
  final p = f.path;
  if (p == null) return null;
  return File(p).readAsBytes();
}

/// A file name that is safe on Windows and Android.
String safeName(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
