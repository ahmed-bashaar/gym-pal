import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Where the JSON lives. The app documents folder is covered by Android Auto Backup.
abstract class Storage {
  Future<String?> read();
  Future<void> write(String data);

  /// Keeps an unreadable file aside (gympal.bad-(millis).json) before starting empty.
  Future<void> backup(String data);
}

Storage defaultStorage() => kIsWeb ? MemoryStorage() : FileStorage();

class FileStorage implements Storage {
  static const _fileName = 'gympal.json';
  static const _keptPrefix = 'gympal.bad-';

  @override
  Future<String?> read() async {
    final file = await _documentsFile(_fileName);
    if (!await file.exists()) return null;
    // allowMalformed: bad bytes reach jsonDecode and load's catch instead of throwing here.
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }

  @override
  Future<void> write(String data) async {
    // Write then rename, so a crash mid-write never leaves a half file.
    final file = await _documentsFile(_fileName);
    final temporaryFile = File('${file.path}.tmp');
    await temporaryFile.writeAsString(data, flush: true);
    await temporaryFile.rename(file.path);
  }

  @override
  Future<void> backup(String data) async {
    if (await _isKept(data)) return; // read again at every launch until something is saved
    final keptFile = await _documentsFile('$_keptPrefix${DateTime.now().millisecondsSinceEpoch}.json');
    await keptFile.writeAsString(data, flush: true);
  }

  Future<bool> _isKept(String data) async {
    final directory = await getApplicationDocumentsDirectory();
    await for (final entry in directory.list()) {
      final isKeptFile = entry is File && entry.uri.pathSegments.last.startsWith(_keptPrefix);
      if (isKeptFile && await entry.readAsString() == data) return true;
    }
    return false;
  }

  Future<File> _documentsFile(String name) async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/$name');
  }
}

/// Web and tests: nothing outlives the app.
class MemoryStorage implements Storage {
  String? data;

  /// What [backup] was given last.
  String? bad;

  MemoryStorage([this.data]);

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;

  @override
  Future<void> backup(String data) async => bad = data;
}
