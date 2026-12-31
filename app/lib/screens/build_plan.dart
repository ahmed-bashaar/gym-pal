import 'package:material_ui/material_ui.dart';

import '../data/builder_exercises.dart';
import '../data/starter_plans.dart';
import '../logic/builder_answers.dart';
import '../logic/plan_builder.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'build_plan_questions.dart';
import 'built_plan.dart';
import 'plan_editor.dart';

/// Pushes the plan generator: five questions, then a plan to save or adjust.
Future<void> openBuildPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BuildPlanScreen()));

enum _Step { gear, daysPerWeek, sessionMinutes, goal, experience, builtPlan }

/// Every step but the last is a question.
final _questionCount = _Step.builtPlan.index;

const _doubleTapWindow = Duration(seconds: 1);

class BuildPlanScreen extends StatefulWidget {
  const BuildPlanScreen({super.key});

  @override
  State<BuildPlanScreen> createState() => _BuildPlanScreenState();
}

class _BuildPlanScreenState extends State<BuildPlanScreen> {
  _Step _step = _Step.values.first;
  late BuilderAnswers _answers = AppScope.read(context).builderAnswers;
  DateTime? _answeredAt;

  /// Keeps [answers] and goes on to the next step.
  void _answer(BuilderAnswers answers) {
    // The next question's options land under the finger: a double tap's second tap is ignored for 1 s, like GpButton.
    final now = DateTime.now();
    final lastAnsweredAt = _answeredAt;
    if (lastAnsweredAt != null && now.difference(lastAnsweredAt) < _doubleTapWindow) return;
    _answeredAt = now;

    setState(() {
      _answers = answers;
      _step = _Step.values[_step.index + 1];
    });
    if (_step == _Step.builtPlan) AppScope.read(context).setBuilderAnswers(answers);
  }

  /// Ticking gear stays on the question; Continue answers it.
  void _toggleGear(Gear gear) {
    final current = _answers.gear;
    _setGear(current.contains(gear) ? current.difference({gear}) : {...current, gear});
  }

  void _setGear(Set<Gear> gear) => setState(() => _answers = _answers.copyWith(gear: gear));

  void _goBack() => setState(() => _step = _Step.values[_step.index - 1]);

  void _startOver() => setState(() => _step = _Step.values.first);

  void _save(Starter draft) {
    final navigator = Navigator.of(context);
    final plan = AppScope.read(context).addStarter(draft);
    navigator.popUntil((route) => route.isFirst);
    showGpSnack(navigator.context, '${plan.name} added');
  }

  @override
  Widget build(BuildContext context) {
    final draft = _step == _Step.builtPlan ? buildPlan(_answers) : null;
    return PopScope(
      canPop: _step == _Step.values.first,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _goBack();
      },
      child: Scaffold(
        backgroundColor: context.gp.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(space1, space2, space4, 0),
                child: Row(
                  children: [
                    GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.maybePop(context)),
                    if (draft == null) ...[
                      const SizedBox(width: space2),
                      Expanded(child: GpSteps(_step.index, _questionCount)),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(space4, space4, space4, space6),
                  children: draft == null ? _question() : builtPlanSections(context, draft),
                ),
              ),
              if (_step == _Step.gear)
                Padding(
                  padding: const EdgeInsets.fromLTRB(space4, 0, space4, space4),
                  child: GpButton('Continue', xl: true, onPressed: () => _answer(_answers)),
                ),
              if (draft != null)
                _BuiltPlanActions(
                  onAdjust: () => openPlanEditor(context, draft: draft),
                  onStartOver: _startOver,
                  onSave: () => _save(draft),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _question() => switch (_step) {
    _Step.gear => gearQuestion(context, selected: _answers.gear, onToggle: _toggleGear, onClear: () => _setGear({})),
    _Step.daysPerWeek => daysQuestion(
      context,
      selected: _answers.daysPerWeek,
      onPicked: (days) => _answer(_answers.copyWith(daysPerWeek: days)),
    ),
    _Step.sessionMinutes => minutesQuestion(
      context,
      selected: _answers.sessionMinutes,
      onPicked: (minutes) => _answer(_answers.copyWith(sessionMinutes: minutes)),
    ),
    _Step.goal => goalQuestion(
      context,
      selected: _answers.goal,
      onPicked: (goal) => _answer(_answers.copyWith(goal: goal)),
    ),
    _Step.experience => experienceQuestion(
      context,
      selected: _answers.experience,
      onPicked: (experience) => _answer(_answers.copyWith(experience: experience)),
    ),
    _Step.builtPlan => const [],
  };
}

class _BuiltPlanActions extends StatelessWidget {
  final VoidCallback onAdjust;
  final VoidCallback onStartOver;
  final VoidCallback onSave;
  const _BuiltPlanActions({required this.onAdjust, required this.onStartOver, required this.onSave});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(space4, space2, space4, space4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: GpButton('Adjust it', kind: BtnKind.secondary, block: true, onPressed: onAdjust),
            ),
            const SizedBox(width: space3),
            Expanded(
              child: GpButton('Start over', kind: BtnKind.ghost, block: true, onPressed: onStartOver),
            ),
          ],
        ),
        const SizedBox(height: space2),
        GpButton('Save plan', xl: true, onPressed: onSave),
      ],
    ),
  );
}
