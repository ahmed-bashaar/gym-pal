import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Remembers that first-run setup was finished or skipped, in a tiny file of
/// its own (memory only on web), so setup never comes back once seen.
class FirstRun {
  bool? _done;
  FirstRun([this._done]);

  Future<File?> _file() async {
    if (kIsWeb) return null;
    try {
      return File('${(await getApplicationDocumentsDirectory()).path}/setup_done');
    } catch (_) {
      return null; // no platform dir (tests): memory only
    }
  }

  Future<bool> isDone() async {
    if (_done != null) return _done!;
    final f = await _file();
    return _done = f != null && await f.exists();
  }

  /// After Reset all data: setup shows again.
  Future<void> clear() async {
    _done = false;
    try {
      final f = await _file();
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {
      // Not fatal: the flag is already false in memory for this run.
    }
  }

  Future<void> markDone() async {
    if (_done == true) return;
    _done = true;
    try {
      await (await _file())?.writeAsString('done');
    } catch (_) {
      // Not fatal: setup also counts as done once any plan or workout exists.
    }
  }
}

/// Tests swap this for `FirstRun(false)`.
FirstRun firstRun = FirstRun();
