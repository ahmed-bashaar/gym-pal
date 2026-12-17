import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The workout screen's in-memory state (current exercise, rest end, draft,
/// running hold) in a tiny sidecar file, so a cold start after the system
/// kills the app returns to it. Memory only on web and in tests.
class SessionFile {
  Map<String, Object?>? _mem;
  Future<void> _last = Future.value();

  Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      return File('${(await getApplicationDocumentsDirectory()).path}/session.json');
    } catch (_) {
      return null; // no platform dir (tests): memory only
    }
  }

  Future<Map<String, Object?>?> read() async {
    if (_mem != null) return _mem;
    try {
      final f = await _file();
      if (f == null || !await f.exists()) return null;
      return _mem = (jsonDecode(await f.readAsString()) as Map).cast<String, Object?>();
    } catch (_) {
      return null; // unreadable: start from the workout's own data
    }
  }

  /// Writes are serialized so an older state never lands after a newer one.
  void write(Map<String, Object?> j) {
    _mem = j;
    _last = _last.then((_) async {
      try {
        await (await _file())?.writeAsString(jsonEncode(j));
      } catch (_) {
        // Not fatal: only screen state, the logged sets are in the main file.
      }
    });
  }
}

final sessionFile = SessionFile();
