import 'package:material_ui/material_ui.dart';

import '../data/builder_exercises.dart';
import '../logic/builder_answers.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

// The plan builder's five questions. Each function returns the children of the
// one ListView all steps share, so options stay separate list items.

/// One answer to a single-choice question.
class _Choice<T> {
  final T value;
  final String title;
  final String? sub;
  const _Choice(this.value, this.title, [this.sub]);
}

const _gearLabels = {
  Gear.barbell: 'Barbell',
  Gear.rack: 'Squat rack',
  Gear.bench: 'Bench',
  Gear.dumbbells: 'Dumbbells',
  Gear.kettlebells: 'Kettlebells',
  Gear.cable: 'Cable machine',
  Gear.machines: 'Other machines',
  Gear.pullupBar: 'Pull-up or dip bars', // usually one station; dips are experienced-only picks
};

const _daysChoices = [
  _Choice(2, '2 days', 'Full body'),
  _Choice(3, '3 days', 'Full body'),
  _Choice(4, '4 days', 'Upper / Lower'),
  _Choice(5, '5 days', 'Upper / Lower, Push / Pull / Legs'),
  _Choice(6, '6 days', 'Push / Pull / Legs, twice'),
];

final _minutesChoices = [
  for (final minutes in BuilderAnswers.minutesChoices)
    _Choice(minutes, minutes == BuilderAnswers.minutesChoices.last ? '$minutes min or more' : '$minutes min'),
];

const _goalChoices = [
  _Choice(Goal.strength, 'Build strength', 'Heavy, few reps'),
  _Choice(Goal.muscle, 'Build muscle', 'Medium weight, more reps'),
  _Choice(Goal.fitness, 'Get fitter', 'Light, with cardio'),
];

const _experienceChoices = [
  _Choice(Experience.newbie, 'New to lifting', 'Or out of practice'),
  _Choice(Experience.experienced, 'Lifted before'),
];

List<Widget> gearQuestion(
  BuildContext context, {
  required Set<Gear> selected,
  required ValueChanged<Gear> onToggle,
  required VoidCallback onClear,
}) => [
  ..._heading(context, 'What can you use?', sub: 'Tick all that apply'),
  for (final gear in Gear.values)
    GpOption(_gearLabels[gear]!, check: true, selected: selected.contains(gear), onTap: () => onToggle(gear)),
  GpOption('Nothing, bodyweight only', check: true, selected: selected.isEmpty, onTap: onClear),
];

List<Widget> daysQuestion(BuildContext context, {required int selected, required ValueChanged<int> onPicked}) =>
    _singleChoice(context, 'How many days a week?', _daysChoices, selected, onPicked);

List<Widget> minutesQuestion(BuildContext context, {required int selected, required ValueChanged<int> onPicked}) =>
    _singleChoice(context, 'How long is each workout?', _minutesChoices, selected, onPicked);

List<Widget> goalQuestion(BuildContext context, {required Goal selected, required ValueChanged<Goal> onPicked}) =>
    _singleChoice(context, 'What do you want most?', _goalChoices, selected, onPicked);

List<Widget> experienceQuestion(
  BuildContext context, {
  required Experience selected,
  required ValueChanged<Experience> onPicked,
}) => _singleChoice(context, 'Have you lifted before?', _experienceChoices, selected, onPicked);

List<Widget> _singleChoice<T>(
  BuildContext context,
  String title,
  List<_Choice<T>> choices,
  T selected,
  ValueChanged<T> onPicked,
) => [
  ..._heading(context, title),
  for (final choice in choices)
    GpOption(choice.title, sub: choice.sub, selected: choice.value == selected, onTap: () => onPicked(choice.value)),
];

List<Widget> _heading(BuildContext context, String title, {String? sub}) {
  final colors = context.gp;
  return [
    Text(title.toUpperCase(), style: GpText.titleLg.copyWith(color: colors.ink)),
    if (sub != null) ...[
      const SizedBox(height: space2),
      Text(sub, style: GpText.body.copyWith(color: colors.inkMuted)),
    ],
    const SizedBox(height: space4),
  ];
}
