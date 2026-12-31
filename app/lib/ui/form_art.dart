import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'svg_path.dart';

/// One exercise's form frames: start, (middle,) end.
class FormArt {
  final Size size;
  final List<FormFrame> frames;

  FormArt(this.size, this.frames);

  factory FormArt.fromJson(Map<String, dynamic> json) =>
      FormArt(_sizeFromJson(json), [for (final frame in json['frames'] as List) FormFrame.fromJson(frame)]);
}

/// One position of an exercise: the person, and the kit they use (may be empty).
class FormFrame {
  final Path figure;
  final Path kit;

  FormFrame({required this.figure, required this.kit});

  factory FormFrame.fromJson(Map<String, dynamic> json) =>
      FormFrame(figure: parsePathData(json['figure'] as String), kit: parsePathData(json['kit'] as String? ?? ''));
}

/// Front + back muscle map, one path per layer key.
class MuscleArt {
  final Size size;
  final Map<String, Path> layers;

  MuscleArt(this.size, this.layers);

  factory MuscleArt.fromJson(Map<String, dynamic> json) => MuscleArt(_sizeFromJson(json), {
    for (final MapEntry(key: layer, value: pathData) in (json['layers'] as Map).entries)
      layer as String: parsePathData(pathData as String),
  });
}

Size _sizeFromJson(Map<String, dynamic> json) => Size((json['w'] as num).toDouble(), (json['h'] as num).toDouble());

const _muscleFile = 'muscles';

/// The art of an exercise, or null when it has none (custom exercises).
Future<FormArt?> loadFormArt(String exerciseId) => _load(exerciseId, FormArt.fromJson);

Future<MuscleArt?> loadMuscleArt() => _load(_muscleFile, MuscleArt.fromJson);

// Loads already finished, so widgets can draw them on their first frame.
bool isFormArtLoaded(String exerciseId) => _loaded.containsKey(exerciseId);
FormArt? loadedFormArt(String exerciseId) => _loaded[exerciseId] as FormArt?;
MuscleArt? get loadedMuscleArt => _loaded[_muscleFile] as MuscleArt?;

/// Started loads and finished ones, by file name. Null art means the file is missing or broken.
final _loads = <String, Future<Object?>>{};
final _loaded = <String, Object?>{};

typedef _ArtParser<T> = T Function(Map<String, dynamic> json);

Future<T?> _load<T>(String file, _ArtParser<T> parse) async {
  final art = await _loads.putIfAbsent(file, () => _read(file, parse));
  return art as T?;
}

Future<Object?> _read<T>(String file, _ArtParser<T> parse) async {
  T? art;
  try {
    final data = await rootBundle.load('assets/form/$file.json');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    art = parse(jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>);
  } catch (_) {
    // No art (custom exercise) or a broken file: show nothing.
  }
  _loaded[file] = art;
  return art;
}
