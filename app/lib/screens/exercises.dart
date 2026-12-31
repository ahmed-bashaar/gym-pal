import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../logic/best_set.dart';
import '../logic/day_labels.dart';
import '../logic/exercise_history.dart';
import '../logic/exercise_labels.dart';
import '../logic/set_text.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'create_exercise.dart';
import 'exercise_detail.dart';
import 'settings.dart';

/// The Exercises tab: search and area chips over the whole library.
class ExercisesScreen extends StatefulWidget {
  const ExercisesScreen({super.key});

  @override
  State<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends State<ExercisesScreen> {
  String _searchText = '';
  Area? _area;

  /// Exercises in the selected area whose name holds the search text, by name.
  List<Exercise> _matches(AppState appState) {
    final query = _searchText.trim().toLowerCase();
    final allByName = appState.exercises.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return [
      for (final exercise in allByName)
        if ((_area == null || exercise.area == _area) && exercise.name.toLowerCase().contains(query)) exercise,
    ];
  }

  /// Lives here, not in [_NoMatch]: that one is gone as soon as the new exercise matches the search.
  Future<void> _createExercise() async {
    final exercise = await showCreateExercise(context, _searchText.trim(), area: _area);
    if (exercise != null && mounted) showGpSnack(context, '${exercise.name} added');
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(space4, space2, space4, space6),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('EXERCISES', style: GpText.titleLg.copyWith(color: context.gp.ink)),
              ),
              GpIconButton(Icons.settings_outlined, label: 'Settings', onPressed: () => openSettings(context)),
            ],
          ),
          const SizedBox(height: space2),
          _SearchField(
            exerciseCount: appState.exercises.length,
            onChanged: (text) => setState(() => _searchText = text),
          ),
          const SizedBox(height: space3),
          Wrap(
            spacing: space2,
            runSpacing: space2,
            children: [
              for (final area in Area.values)
                _AreaChip(
                  label: areaLabel[area]!,
                  selected: _area == area,
                  onTap: () => setState(() => _area = _area == area ? null : area),
                ),
            ],
          ),
          ..._results(appState),
        ],
      ),
    );
  }

  List<Widget> _results(AppState appState) {
    final matches = [for (final exercise in _matches(appState)) _ListedExercise(exercise, appState)];
    final doneBefore = matches.where((listed) => listed.isDone).toList();
    final notDone = matches.where((listed) => !listed.isDone).toList();
    final searchText = _searchText.trim();
    final area = _area;

    if (matches.isEmpty) return [_NoMatch(searchText: searchText, onCreate: _createExercise)];

    final isBrowsing = searchText.isEmpty && area == null;
    if (isBrowsing) {
      return [
        if (doneBefore.isNotEmpty) _ExerciseGroup('Done before', doneBefore),
        if (notDone.isNotEmpty) _ExerciseGroup('All, A–Z', notDone),
      ];
    }
    final title = area == null ? 'Results' : areaLabel[area]!;
    return [
      _ExerciseGroup('$title · ${matches.length}', [...doneBefore, ...notDone]),
    ];
  }
}

/// An exercise with the line under its name in the list: "Best 80 kg × 8 · Fri" (null when never done).
class _ListedExercise {
  final Exercise exercise;
  final String? bestText;

  _ListedExercise(this.exercise, AppState appState) : bestText = _bestText(exercise, appState);

  bool get isDone => bestText != null;

  static String? _bestText(Exercise exercise, AppState appState) {
    final sessions = history(exercise.id, appState.workouts);
    if (sessions.isEmpty) return null;

    final best = bestSet(exercise, sessions.expand((session) => session.$2.logged));
    final (lastWorkout, _) = sessions.first;
    final lastDay = historyDay(parseDay(lastWorkout.localDate), appState.today);
    return 'Best ${formatSet(exercise, best, appState.units)} · $lastDay';
  }
}

class _SearchField extends StatelessWidget {
  final int exerciseCount;
  final ValueChanged<String> onChanged;

  const _SearchField({required this.exerciseCount, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    OutlineInputBorder border(Color color, {required double width}) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusMd),
      borderSide: BorderSide(color: color, width: width),
    );
    return TextField(
      onChanged: onChanged,
      style: GpText.body.copyWith(color: colors.ink),
      decoration: InputDecoration(
        hintText: 'Search $exerciseCount exercises',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: colors.surface,
        enabledBorder: border(colors.lineStrong, width: 1.5),
        focusedBorder: border(colors.focus, width: 2),
      ),
    );
  }
}

/// Body area chip: outlined, ink fill when selected (single select).
class _AreaChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _AreaChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radiusSm),
        child: Container(
          constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
          padding: const EdgeInsets.symmetric(horizontal: space3),
          decoration: BoxDecoration(
            color: selected ? colors.ink : null,
            borderRadius: BorderRadius.circular(radiusSm),
            border: Border.all(color: colors.ink, width: 1.5),
          ),
          // widthFactor keeps the chip its own width (a plain alignment would fill the row).
          child: Align(
            widthFactor: 1,
            child: Text(label, style: GpText.label.copyWith(color: selected ? colors.bg : colors.ink)),
          ),
        ),
      ),
    );
  }
}

class _ExerciseGroup extends StatelessWidget {
  final String title;
  final List<_ListedExercise> exercises;

  const _ExerciseGroup(this.title, this.exercises);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(padding: const EdgeInsets.fromLTRB(0, space4, 0, space2), child: Overline(title)),
      RowGroup(rows: [for (final listed in exercises) _ExerciseRow(listed)]),
    ],
  );
}

class _ExerciseRow extends StatelessWidget {
  final _ListedExercise listed;

  const _ExerciseRow(this.listed);

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final exercise = listed.exercise;
    return InkWell(
      onTap: () => showExerciseDetail(context, exercise.id),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
          child: Row(
            children: [
              Icon(_exerciseIcon(exercise), color: colors.ink, semanticLabel: equipmentLabel[exercise.equipment]),
              const SizedBox(width: space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(exercise.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                    if (listed.bestText != null)
                      Text(listed.bestText!, style: GpText.caption.copyWith(color: colors.inkMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A timer for timed exercises, else the equipment.
IconData _exerciseIcon(Exercise exercise) {
  final isTimed = exercise.type == SetType.hold || exercise.type == SetType.timeDistance;
  if (isTimed) return Icons.timer_outlined;
  return switch (exercise.equipment) {
    Equipment.barbell => Icons.fitness_center,
    Equipment.dumbbell || Equipment.kettlebell => Icons.sports_gymnastics,
    Equipment.cable => Icons.cable,
    Equipment.machine => Icons.precision_manufacturing_outlined,
    Equipment.bodyweight => Icons.accessibility_new,
  };
}

/// Empty result; offers to create what was typed.
class _NoMatch extends StatelessWidget {
  final String searchText;
  final VoidCallback onCreate;

  const _NoMatch({required this.searchText, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: space12),
      child: Column(
        children: [
          Icon(Icons.search, size: 32, color: colors.inkMuted),
          const SizedBox(height: space3),
          Text('No match', style: GpText.title.copyWith(color: colors.ink)),
          if (searchText.isNotEmpty) ...[
            const SizedBox(height: space4),
            GpButton('Create “$searchText”', kind: BtnKind.secondary, icon: Icons.add, onPressed: onCreate),
          ],
        ],
      ),
    );
  }
}
