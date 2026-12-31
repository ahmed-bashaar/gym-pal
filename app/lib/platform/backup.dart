import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/day.dart';
import '../data/store.dart';

/// "gympal-2026-12-18.json"
String backupName(DateTime day) => 'gympal-${dayKey(day)}.json';

/// Counts the share sheets opened: a double tap opens two, and only the last one's answer is real.
int _shareCount = 0;

/// Writes the backup to a temp file and opens the share sheet. Returns the file
/// name, or null if the sheet was dismissed (nothing counts as backed up then).
Future<String?> shareBackup(AppState appState) async {
  final shareNumber = ++_shareCount;
  final name = backupName(appState.today);
  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}/$name');
  await file.writeAsString(appState.backupJson(), flush: true);

  final backup = XFile(file.path, mimeType: 'application/json');
  final result = await SharePlus.instance.share(ShareParams(files: [backup], title: name));
  if (result.status == ShareResultStatus.dismissed || shareNumber != _shareCount) return null;
  appState.markBackedUp();
  return name;
}

/// Android's and iOS's answer to a second pick while the first is open.
const _pickerAlreadyOpenCodes = {'already_active', 'multiple_request'};

/// Far above years of training; a video picked by mistake would not fit in memory.
const _maxBackupBytes = 50 * 1024 * 1024;

/// The file the user picked to restore from.
typedef PickedBackup = (String name, String text);

/// Lets the user pick a file; null if cancelled.
/// Bytes that are not UTF-8 come back as text that fails to parse.
Future<PickedBackup?> pickBackupFile() async {
  // Any type: some Android file managers label .json as octet-stream and grey it out.
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile();
  } on PlatformException catch (error) {
    if (_pickerAlreadyOpenCodes.contains(error.code)) return null; // a double tap
    rethrow;
  }
  if (file == null) return null;
  final byteCount = await file.length();
  if (byteCount != null && byteCount > _maxBackupBytes) throw FormatException('Too big for a backup: $byteCount bytes');
  return (file.name, utf8.decode(await file.readAsBytes(), allowMalformed: true));
}
