import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

final sessionFile = SessionFile();

/// The workout screen's in-memory state (current exercise, rest end, draft,
/// running hold) in a tiny sidecar file, so a cold start after the system
/// kills the app returns to it. Memory only on web and in tests.
class SessionFile {
  Map<String, Object?>? _session;
  Future<void> _lastWrite = Future.value();

  Future<Map<String, Object?>?> read() async {
    if (_session != null) return _session;
    try {
      final file = await _file();
      if (file == null || !await file.exists()) return null;
      final json = jsonDecode(await file.readAsString()) as Map;
      _session = json.cast<String, Object?>();
      return _session;
    } catch (_) {
      return null; // unreadable: start from the workout's own data
    }
  }

  /// Writes are serialized so an older state never lands after a newer one.
  void write(Map<String, Object?> session) {
    _session = session;
    _lastWrite = _lastWrite.then((_) async {
      try {
        final file = await _file();
        await file?.writeAsString(jsonEncode(session));
      } catch (_) {
        // Not fatal: only screen state, the logged sets are in the main file.
      }
    });
  }

  Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      final directory = await getApplicationDocumentsDirectory();
      return File('${directory.path}/session.json');
    } catch (_) {
      return null; // no platform dir (tests): memory only
    }
  }
}
