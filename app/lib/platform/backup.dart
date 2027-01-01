import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import '../data/day.dart';
import '../data/store.dart';

/// "gympal-2026-12-18.json"
String backupName(DateTime day) => 'gympal-${dayKey(day)}.json';

/// Android's and iOS's answer to a second window while the first is open.
const _pickerAlreadyOpenCodes = {'already_active', 'multiple_request'};

/// Opens the phone's save window on a backup of everything. True once the file is written; false when the
/// window was closed or already open.
Future<bool> saveBackup(AppState appState) async {
  final Uri? savedFile;
  try {
    savedFile = await FilePicker.saveFile(
      fileName: backupName(appState.today),
      bytes: utf8.encode(appState.backupJson()),
      mimeType: 'application/json',
    );
  } on PlatformException catch (error) {
    if (_pickerAlreadyOpenCodes.contains(error.code)) return false; // a double tap
    rethrow;
  }
  if (savedFile == null) return false;
  appState.markBackedUp();
  return true;
}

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
