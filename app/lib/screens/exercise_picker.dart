import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../logic/exercise_history.dart';
import '../logic/exercise_labels.dart';
import '../logic/exercise_search.dart';
import '../logic/set_text.dart';
import '../ui/app_scope.dart';
import '../ui/muscle_thumb.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'create_exercise.dart';

/// Multi-select exercise picker. Returns exercise ids, or null when closed.
Future<List<String>?> showExercisePicker(BuildContext context) =>
    showGpSheet<List<String>>(context, full: true, builder: (_) => const _ExercisePicker());

class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker();

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  /// Both kept here: the field itself is dropped when it scrolls out of the list.
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();

  Area? _area;
  bool _isAskingSetType = false;
  final _pickedIds = <String>[];

  String get _searchText => _searchController.text.trim();

  @override
  void initState() {
    super.initState();
    // Not autofocus: that would open the keyboard again each time the field scrolls back into the list.
    WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _search() => setState(() => _isAskingSetType = false);

  void _toggle(String exerciseId) => setState(() {
    final wasPicked = _pickedIds.remove(exerciseId);
    if (!wasPicked) _pickedIds.add(exerciseId);
  });

  void _createAndClose(SetType type) {
    final exercise = AppScope.read(context).addCustomExercise(_searchText, type, areaForNewExercise(type, _area));
    Navigator.pop(context, [..._pickedIds, exercise.id]);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Padding(padding: EdgeInsets.fromLTRB(space4, 0, space2, space2), child: SheetTitleRow('Add exercises')),
      Expanded(
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: space4),
              child: _SearchField(controller: _searchController, focusNode: _searchFocus, onChanged: _search),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(space4, space3, space4, 0),
              child: _AreaChips(selected: _area, onChanged: (area) => setState(() => _area = area)),
            ),
            ..._results(AppScope.of(context)),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(space4),
        child: GpButton(
          _pickedIds.isEmpty ? 'Add' : 'Add (${_pickedIds.length})',
          xl: true,
          onPressed: _pickedIds.isEmpty ? null : () => Navigator.pop(context, [..._pickedIds]),
        ),
      ),
    ],
  );

  List<Widget> _results(AppState appState) {
    final newName = _searchText;
    final matches = searchExercises(appState.exercises.values, newName, area: _area);
    final recentIds = _recentExerciseIds(appState);

    _ExerciseRow row(Exercise exercise) =>
        _ExerciseRow(exercise, isPicked: _pickedIds.contains(exercise.id), onToggle: () => _toggle(exercise.id));

    final isBrowsing = newName.isEmpty && _area == null;
    if (isBrowsing && recentIds.isNotEmpty) {
      return [
        const _ListHeading('Recent'),
        for (final id in recentIds) row(appState.exercise(id)),
        const _ListHeading('All exercises'),
        for (final exercise in matches)
          if (!recentIds.contains(exercise.id)) row(exercise),
      ];
    }
    return [
      for (final exercise in matches) row(exercise),
      if (matches.isEmpty && newName.isNotEmpty) ...[
        _CreateRow(name: newName, onTap: () => setState(() => _isAskingSetType = true)),
        if (_isAskingSetType)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: space4),
            child: SetTypeQuestion(onPicked: _createAndClose),
          ),
      ],
    ];
  }
}

const _maxRecent = 8;

/// Exercises from finished workouts, newest first.
List<String> _recentExerciseIds(AppState appState) {
  final newestFirst = [...appState.workouts]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  final recentIds = <String>{
    for (final workout in newestFirst)
      for (final workoutExercise in workout.exercises)
        if (appState.exercises.containsKey(workoutExercise.exerciseId)) workoutExercise.exerciseId,
  };
  return recentIds.take(_maxRecent).toList();
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;

  const _SearchField({required this.controller, required this.focusNode, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(radiusMd), borderSide: BorderSide.none);
    return TextField(
      controller: controller,
      focusNode: focusNode,
      onChanged: (_) => onChanged(),
      style: GpText.body.copyWith(color: colors.ink),
      decoration: InputDecoration(
        hintText: 'Search exercises',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: colors.surface2,
        border: border,
        focusedBorder: border,
      ),
    );
  }
}

/// One chip per body area; tapping the selected one clears it.
class _AreaChips extends StatelessWidget {
  final Area? selected;
  final ValueChanged<Area?> onChanged;

  const _AreaChips({required this.selected, required this.onChanged});

  @override
  // The sheet's Column centres a narrow Wrap; keep the chips flush left like the search field.
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Wrap(
      spacing: space2,
      runSpacing: space2,
      children: [
        for (final area in Area.values)
          ChoiceChip(
            label: Text(areaLabel[area]!),
            selected: area == selected,
            materialTapTargetSize: MaterialTapTargetSize.padded,
            onSelected: (isSelected) => onChanged(isSelected ? area : null),
          ),
      ],
    ),
  );
}

class _ListHeading extends StatelessWidget {
  final String text;

  const _ListHeading(this.text);

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(space4, space4, space4, space2), child: Overline(text));
}

/// Muscle picture, name, the first set of last time and a check box. The whole row toggles.
class _ExerciseRow extends StatelessWidget {
  final Exercise exercise;
  final bool isPicked;
  final VoidCallback onToggle;

  const _ExerciseRow(this.exercise, {required this.isPicked, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final lastSession = history(exercise.id, appState.workouts).firstOrNull?.$2;
    final row = InkWell(
      onTap: onToggle,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
          child: Row(
            children: [
              ExcludeSemantics(child: FocusThumb.exercise(exercise.id, size: 44)),
              const SizedBox(width: space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(exercise.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                    if (lastSession != null)
                      Text(
                        formatSet(exercise, lastSession.logged.first, appState.units),
                        style: GpText.caption.copyWith(color: colors.inkMuted),
                      ),
                  ],
                ),
              ),
              Checkbox(value: isPicked, onChanged: (_) => onToggle()),
            ],
          ),
        ),
      ),
    );
    // One check box named after the exercise for screen readers.
    return MergeSemantics(child: row);
  }
}

class _CreateRow extends StatelessWidget {
  final String name;
  final VoidCallback onTap;

  const _CreateRow({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = context.gp.accentInk;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: tapGym),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
          child: Row(
            children: [
              Icon(Icons.add, color: color),
              const SizedBox(width: space2),
              Expanded(
                child: Text('Create "$name"', style: GpText.label.copyWith(color: color)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
