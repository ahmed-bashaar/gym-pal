import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/day.dart';
import '../data/store.dart';

/// "gympal-2026-12-18.json"
String backupName(DateTime day) => 'gympal-${dayKey(day)}.json';

/// Writes the backup to a temp file and opens the share sheet. Returns the file
/// name, or null if the sheet was dismissed (nothing counts as backed up then).
Future<String?> shareBackup(AppState st) async {
  final name = backupName(st.today);
  final f = File('${(await getTemporaryDirectory()).path}/$name');
  await f.writeAsString(st.backupJson(), flush: true);
  final r = await SharePlus.instance.share(
    ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
      title: name,
    ),
  );
  if (r.status == ShareResultStatus.dismissed) return null;
  st.markBackedUp();
  return name;
}

/// Lets the user pick a file; returns its name and text, or null if cancelled.
/// Bytes that are not UTF-8 come back as text that fails to parse.
Future<(String, String)?> pickBackupFile() async {
  // Any type: some Android file managers label .json as octet-stream and grey it out.
  final f = await FilePicker.pickFile();
  if (f == null) return null;
  return (f.name, utf8.decode(await f.readAsBytes(), allowMalformed: true));
}
