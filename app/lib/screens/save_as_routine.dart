import 'package:material_ui/material_ui.dart';

import '../data/day.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

const _daysInWeek = 7;
const _maxDaysBetween = 7;
const _whenLabels = {When.inOrder: 'In order', When.setDays: 'On set days', When.everyN: 'Every few days'};

/// Save as routine (Finish and Session detail): picks a plan on the "Add to"
/// sheet (skipped with no plans: "My routines") and saves the workout from
/// [getWorkout] there. A past workout that has a plan keeps counting in it.
/// Returns false when the sheet was closed.
Future<bool> saveAsRoutineFlow(BuildContext context, AppState appState, Workout? Function() getWorkout) async {
  var choice = const _PlanChoice.newPlan('My routines');
  if (appState.plans.isNotEmpty) {
    final picked = await showGpSheet<_PlanChoice>(context, builder: (_) => const _AddToSheet());
    if (picked == null || !context.mounted) return false;
    choice = picked;
  }

  final workout = getWorkout();
  if (workout == null) return true;

  final plan = choice.existingPlan ?? _createPlan(appState, choice);
  appState.saveAsRoutine(
    workout,
    plan,
    '${plan.name} routine ${plan.routineIds.length + 1}',
    claim: appState.plan(workout.planId) == null,
  );
  return true;
}

Plan _createPlan(AppState appState, _PlanChoice choice) {
  final plan = appState.createPlan(choice.newPlanName);
  if (choice.when != When.inOrder) {
    appState.setWhen(plan, choice.when, days: choice.days, everyN: choice.everyN);
  }
  return plan;
}

/// Where the routine goes: an existing plan, or a new one with this name and schedule.
class _PlanChoice {
  final Plan? existingPlan;
  final String newPlanName;
  final When when;

  /// Weekday mask, as [Plan.days].
  final int days;
  final int everyN;

  const _PlanChoice.existing(Plan this.existingPlan) : newPlanName = '', when = When.inOrder, days = 0, everyN = 2;

  const _PlanChoice.newPlan(this.newPlanName, {this.when = When.inOrder, this.days = 0, this.everyN = 2})
    : existingPlan = null;
}

/// "Add to plan": pops a picked plan, or a new plan's name and When.
class _AddToSheet extends StatefulWidget {
  const _AddToSheet();

  @override
  State<_AddToSheet> createState() => _AddToSheetState();
}

class _AddToSheetState extends State<_AddToSheet> {
  Plan? _pickedPlan;
  bool _isNewPlan = false;

  final _nameController = TextEditingController();
  When _when = When.inOrder;
  int _days = 0;
  int _everyN = 2;

  String get _newPlanName => _nameController.text.trim();

  /// Null until the sheet has all it needs.
  _PlanChoice? get _choice {
    final pickedPlan = _pickedPlan;
    if (pickedPlan != null) return _PlanChoice.existing(pickedPlan);

    final isScheduleMissing = _when == When.setDays && _days == 0;
    if (!_isNewPlan || _newPlanName.isEmpty || isScheduleMissing) return null;
    return _PlanChoice.newPlan(_newPlanName, when: _when, days: _days, everyN: _everyN);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _pickPlan(Plan plan) => setState(() {
    _pickedPlan = plan;
    _isNewPlan = false;
  });

  void _pickNewPlan() => setState(() {
    _pickedPlan = null;
    _isNewPlan = true;
  });

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    final choice = _choice;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(space4, 0, space4, space4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Add to plan', style: GpText.title.copyWith(color: colors.ink)),
                ),
                GpIconButton(Icons.close, label: 'Close', onPressed: () => Navigator.pop(context)),
              ],
            ),
            const SizedBox(height: space3),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
              child: Column(
                children: [
                  for (final plan in appState.plans) ...[
                    _PlanOption(
                      isSelected: _pickedPlan == plan,
                      icon: kitIcon(plan.kit),
                      title: plan.name,
                      subtitle: 'After ${appState.routines[plan.routineIds.last]!.name}',
                      onTap: () => _pickPlan(plan),
                    ),
                    Divider(height: 1, color: colors.line),
                  ],
                  _PlanOption(isSelected: _isNewPlan, icon: Icons.add, title: 'New plan…', onTap: _pickNewPlan),
                  if (_isNewPlan) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(space3, 0, space3, space3),
                      child: TextField(
                        controller: _nameController,
                        autofocus: true,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(labelText: 'Plan name'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(space3, 0, space3, space3),
                      child: _buildSchedule(appState.weekFirstDay),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: space4),
            GpButton('Save routine', xl: true, onPressed: choice == null ? null : () => Navigator.pop(context, choice)),
          ],
        ),
      ),
    );
  }

  Widget _buildSchedule(int weekFirstDay) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Overline('When'),
      const SizedBox(height: space2),
      Wrap(
        spacing: space1,
        runSpacing: space1,
        children: [
          for (final when in When.values)
            _Toggle(_whenLabels[when]!, isOn: when == _when, onTap: () => setState(() => _when = when)),
        ],
      ),
      if (_when == When.setDays) ...[
        const SizedBox(height: space2),
        Wrap(
          spacing: space1,
          runSpacing: space1,
          children: [for (var i = 0; i < _daysInWeek; i++) _buildDayToggle((weekFirstDay + i) % _daysInWeek)],
        ),
      ],
      if (_when == When.everyN) ...[
        const SizedBox(height: space2),
        GpStepper(
          value: '$_everyN',
          unit: _everyN == 1 ? 'day' : 'days',
          semantic: 'days between workouts',
          onMinus: _everyN > 1 ? () => setState(() => _everyN--) : null,
          onPlus: _everyN < _maxDaysBetween ? () => setState(() => _everyN++) : null,
        ),
      ],
    ],
  );

  Widget _buildDayToggle(int weekday) {
    final dayBit = 1 << weekday;
    return _Toggle(weekdayShort[weekday], isOn: _days & dayBit != 0, onTap: () => setState(() => _days ^= dayBit));
  }
}

/// One radio row of the plan list.
class _PlanOption extends StatelessWidget {
  final bool isSelected;
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _PlanOption({
    required this.isSelected,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    final subtitle = this.subtitle;

    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: isSelected,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: tapGym),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: space3, vertical: space2),
            child: Row(
              children: [
                Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: colors.ink),
                const SizedBox(width: space3),
                Icon(icon, color: colors.ink, size: 20),
                const SizedBox(width: space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                      if (subtitle != null) Text(subtitle, style: GpText.caption.copyWith(color: colors.inkMuted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A 48dp toggle; on = ink fill.
class _Toggle extends StatelessWidget {
  final String label;
  final bool isOn;
  final VoidCallback onTap;

  const _Toggle(this.label, {required this.isOn, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;

    return Semantics(
      button: true,
      selected: isOn,
      child: Material(
        color: isOn ? colors.ink : colors.surface,
        borderRadius: BorderRadius.circular(radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radiusSm),
          child: Container(
            constraints: const BoxConstraints(minHeight: tapMin, minWidth: tapMin),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: space3),
            // A check mark too, so selection is never fill colour alone.
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isOn) ...[Icon(Icons.check, size: 18, color: colors.bg), const SizedBox(width: space1)],
                Flexible(
                  child: Text(label, style: GpText.label.copyWith(color: isOn ? colors.bg : colors.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
