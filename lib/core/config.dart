/// Typed runtime configuration, read from exactly one place.
///
/// `fbi_config.json` lives in the app support directory and is gitignored.
/// A missing or invalid file returns null; callers show the explicit
/// `DATA UNAVAILABLE` state instead of guessing a shard path.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FbiConfig {
  const FbiConfig({required this.ssdPath});

  static const fileName = 'fbi_config.json';

  /// Absolute path to the shard directory. Never guessed.
  final String ssdPath;

  /// Loads and validates config, or returns null when absent/invalid.
  static Future<FbiConfig?> tryLoad() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, fileName));
      if (!await file.exists()) return null;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return null;
      final path = decoded['ssd_path']?.toString().trim() ?? '';
      if (path.isEmpty) return null;
      return FbiConfig(ssdPath: path);
    } catch (_) {
      return null;
    }
  }
}
