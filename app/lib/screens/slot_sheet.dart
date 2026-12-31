import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../logic/routine_slots.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _maxSets = 10;
const _maxReps = 100;

const _holdStepSeconds = 5.0;
const _maxHoldSeconds = 600.0;
const _cardioStepSeconds = 60.0;
const _maxCardioSeconds = 180 * 60.0;

/// Sets and reps (or hold seconds, or minutes) for one exercise. Returns the
/// changed slot on Done, or null when closed.
Future<RoutineExercise?> showSlotSheet(BuildContext context, Exercise exercise, RoutineExercise slot) =>
    showGpSheet<RoutineExercise>(
      context,
      builder: (_) => _SlotSheet(exercise: exercise, slot: slot),
    );

class _SlotSheet extends StatefulWidget {
  final Exercise exercise;
  final RoutineExercise slot;
  const _SlotSheet({required this.exercise, required this.slot});

  @override
  State<_SlotSheet> createState() => _SlotSheetState();
}

class _SlotSheetState extends State<_SlotSheet> {
  late int _sets = widget.slot.sets;
  late int _repsMin = widget.slot.repsMin;
  late int _repsMax = widget.slot.repsMax;

  /// Hold or cardio time; for the other set types [RoutineExercise.start] is a weight and stays as it is.
  late double _seconds = widget.slot.start ?? (_isCardio ? defaultCardioSeconds : defaultHoldSeconds);

  bool get _isHold => widget.exercise.type == SetType.hold;
  bool get _isCardio => widget.exercise.type == SetType.timeDistance;
  bool get _isTimed => _isHold || _isCardio;

  // The rep range never turns around: moving one end past the other takes it along.
  void _raiseRepsMin() => setState(() {
    _repsMin++;
    if (_repsMin > _repsMax) _repsMax = _repsMin;
  });

  void _lowerRepsMax() => setState(() {
    _repsMax--;
    if (_repsMax < _repsMin) _repsMin = _repsMax;
  });

  void _done() {
    final changedSlot = RoutineExercise(
      widget.exercise.id,
      sets: _sets,
      repsMin: _repsMin,
      repsMax: _repsMax,
      start: _isTimed ? _seconds : widget.slot.start,
    );
    Navigator.pop(context, changedSlot);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(space4, 0, space4, space6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(widget.exercise.name, style: GpText.title.copyWith(color: context.gp.ink)),
            ),
            GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
          ],
        ),
        const _StepperLabel('Sets'),
        GpStepper(
          value: '$_sets',
          unit: _sets == 1 ? 'set' : 'sets',
          semantic: 'sets',
          onMinus: _sets > 1 ? () => setState(() => _sets--) : null,
          onPlus: _sets < _maxSets ? () => setState(() => _sets++) : null,
        ),
        ...switch (widget.exercise.type) {
          SetType.hold => _holdSteppers(),
          SetType.timeDistance => _cardioSteppers(),
          SetType.weightReps || SetType.repsOnly => _repSteppers(),
        },
        const SizedBox(height: space6),
        GpButton('Done', xl: true, onPressed: _done),
      ],
    ),
  );

  List<Widget> _holdSteppers() => [
    const _StepperLabel('Hold for'),
    GpStepper(
      value: '${_seconds.round()}',
      unit: 'seconds',
      semantic: 'seconds',
      onMinus: _seconds > _holdStepSeconds ? () => setState(() => _seconds -= _holdStepSeconds) : null,
      onPlus: _seconds < _maxHoldSeconds ? () => setState(() => _seconds += _holdStepSeconds) : null,
    ),
  ];

  List<Widget> _cardioSteppers() => [
    const _StepperLabel('Time'),
    GpStepper(
      value: '${(_seconds / 60).round()}',
      unit: 'min',
      semantic: 'minutes',
      onMinus: _seconds > _cardioStepSeconds ? () => setState(() => _seconds -= _cardioStepSeconds) : null,
      onPlus: _seconds < _maxCardioSeconds ? () => setState(() => _seconds += _cardioStepSeconds) : null,
    ),
  ];

  List<Widget> _repSteppers() => [
    const _StepperLabel('Reps, from'),
    GpStepper(
      value: '$_repsMin',
      unit: 'reps',
      semantic: 'fewest reps',
      onMinus: _repsMin > 1 ? () => setState(() => _repsMin--) : null,
      onPlus: _repsMin < _maxReps ? _raiseRepsMin : null,
    ),
    const _StepperLabel('Up to'),
    GpStepper(
      value: '$_repsMax',
      unit: 'reps',
      semantic: 'most reps',
      onMinus: _repsMax > 1 ? _lowerRepsMax : null,
      onPlus: _repsMax < _maxReps ? () => setState(() => _repsMax++) : null,
    ),
  ];
}

class _StepperLabel extends StatelessWidget {
  final String text;
  const _StepperLabel(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: space4, bottom: space2),
    child: Overline(text),
  );
}
