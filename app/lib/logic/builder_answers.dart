import '../data/builder_exercises.dart';

enum Goal { strength, muscle, fitness }

enum Experience { newbie, experienced }

/// The plan builder's questions. Stored as the last answers (see AppState.builderAnswers).
class BuilderAnswers {
  /// Empty = no equipment.
  final Set<Gear> gear;

  /// [minDaysPerWeek] to [maxDaysPerWeek].
  final int daysPerWeek;

  /// One of [minutesChoices].
  final int sessionMinutes;
  final Goal goal;
  final Experience experience;

  const BuilderAnswers({
    required this.gear,
    required this.daysPerWeek,
    required this.sessionMinutes,
    required this.goal,
    required this.experience,
  });

  static const minDaysPerWeek = 2;
  static const maxDaysPerWeek = 6;

  /// 75 stands for 75 and more.
  static const minutesChoices = [30, 45, 60, 75];

  static const defaults = BuilderAnswers(
    gear: {...Gear.values},
    daysPerWeek: 3,
    sessionMinutes: 45,
    goal: Goal.muscle,
    experience: Experience.newbie,
  );

  BuilderAnswers copyWith({
    Set<Gear>? gear,
    int? daysPerWeek,
    int? sessionMinutes,
    Goal? goal,
    Experience? experience,
  }) => BuilderAnswers(
    gear: gear ?? this.gear,
    daysPerWeek: daysPerWeek ?? this.daysPerWeek,
    sessionMinutes: sessionMinutes ?? this.sessionMinutes,
    goal: goal ?? this.goal,
    experience: experience ?? this.experience,
  );

  Map<String, Object?> toJson() => {
    'gear': [
      for (final item in Gear.values)
        if (gear.contains(item)) item.name,
    ],
    'daysPerWeek': daysPerWeek,
    'sessionMinutes': sessionMinutes,
    'goal': goal.name,
    'experience': experience.name,
  };

  /// Never throws: anything missing or odd falls back to [defaults].
  factory BuilderAnswers.fromJson(Object? json) {
    if (json is! Map) return defaults;
    final gearNames = json['gear'];
    final days = json['daysPerWeek'];
    final minutes = json['sessionMinutes'];
    return BuilderAnswers(
      gear: gearNames is List ? {for (final name in gearNames) ?Gear.values.asNameMap()[name]} : defaults.gear,
      daysPerWeek: days is num ? days.toInt().clamp(minDaysPerWeek, maxDaysPerWeek) : defaults.daysPerWeek,
      sessionMinutes: minutes is num && minutesChoices.contains(minutes) ? minutes.toInt() : defaults.sessionMinutes,
      goal: Goal.values.asNameMap()[json['goal']] ?? defaults.goal,
      experience: Experience.values.asNameMap()[json['experience']] ?? defaults.experience,
    );
  }
}
