import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Stores bag photos inside the app documents directory.
class PhotoStorage {
  /// Where photos live; replaced in tests.
  @visibleForTesting
  static Future<Directory> Function() documentsDirectory = getApplicationDocumentsDirectory;

  /// HTTP client for [download]; replaced in tests.
  @visibleForTesting
  static http.Client Function() httpClient = http.Client.new;

  static Future<Directory> _dir() async {
    final docs = await documentsDirectory();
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
    final client = httpClient();
    try {
      final res = await client
          .get(Uri.parse(url), headers: {'User-Agent': 'Remembrew/1.0'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      final ext = p.extension(Uri.parse(url).path);
      return saveBytes(res.bodyBytes, ext: ext.isEmpty ? '.jpg' : ext);
    } catch (_) {
      return null;
    } finally {
      client.close();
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
