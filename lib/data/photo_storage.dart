import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Stores bag photos inside the app documents directory.
class PhotoStorage {
  static Future<Directory> _dir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'photos'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  static String _newName(String ext) =>
      'coffee_${DateTime.now().microsecondsSinceEpoch}$ext';

  /// Copies a picked file into app storage and returns the new path.
  static Future<String> importFile(String sourcePath) async {
    final dir = await _dir();
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final target = p.join(dir.path, _newName(ext));
    await File(sourcePath).copy(target);
    return target;
  }

  static Future<String> saveBytes(Uint8List bytes, {String ext = '.jpg'}) async {
    final dir = await _dir();
    final target = p.join(dir.path, _newName(ext));
    await File(target).writeAsBytes(bytes);
    return target;
  }

  /// Downloads a remote image (e.g. Open Food Facts front picture).
  /// Returns null on any failure: a photo is never essential.
  static Future<String?> download(String url) async {
    try {
      final res = await http
          .get(Uri.parse(url), headers: {'User-Agent': 'CoffeeBeansLog/1.0'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      final ext = p.extension(Uri.parse(url).path);
      return saveBytes(res.bodyBytes, ext: ext.isEmpty ? '.jpg' : ext);
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String? path) async {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }
}
