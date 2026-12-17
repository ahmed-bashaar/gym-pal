import 'package:material_ui/material_ui.dart';

import '../data/seed.dart';
import '../logic/plan_builder.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'plan_editor.dart';

/// Pushes the plan generator: five questions, then a plan to save or adjust.
Future<void> openBuildPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BuildPlanScreen()));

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

class BuildPlanScreen extends StatefulWidget {
  const BuildPlanScreen({super.key});
  @override
  State<BuildPlanScreen> createState() => _BuildPlanScreenState();
}

class _BuildPlanScreenState extends State<BuildPlanScreen> {
  static const _questions = 5;
  int _step = 0;
  late BuilderAnswers _a = AppScope.read(context).builderAnswers;

  DateTime? _answeredAt;

  void _answer(BuilderAnswers a) {
    // The next question's options land under the finger: a double tap's second tap is ignored for 1 s, like GpButton.
    final now = DateTime.now();
    if (_answeredAt != null && now.difference(_answeredAt!) < const Duration(seconds: 1)) return;
    _answeredAt = now;
    setState(() {
      _a = a;
      _step++;
      if (_step == _questions) AppScope.read(context).setBuilderAnswers(a);
    });
  }

  void _save(Starter s) {
    final st = AppScope.read(context);
    final nav = Navigator.of(context);
    final p = st.addStarter(s);
    nav.popUntil((r) => r.isFirst);
    showGpSnack(nav.context, '${p.name} added');
  }

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final draft = _step == _questions ? buildPlan(_a) : null;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step--);
      },
      child: Scaffold(
        backgroundColor: g.bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(s1, s2, s4, 0),
                child: Row(
                  children: [
                    GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.maybePop(context)),
                    if (draft == null) ...[const SizedBox(width: s2), Expanded(child: GpSteps(_step, _questions))],
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(s4, s4, s4, s6),
                  children: switch (_step) {
                    0 => _gear(g),
                    1 => _days(g),
                    2 => _minutes(g),
                    3 => _goal(g),
                    4 => _experience(g),
                    _ => _result(g, draft!),
                  },
                ),
              ),
              if (_step == 0)
                Padding(
                  padding: const EdgeInsets.fromLTRB(s4, 0, s4, s4),
                  child: GpButton('Continue', xl: true, onPressed: () => _answer(_a)),
                ),
              if (draft != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(s4, s2, s4, s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: GpButton(
                              'Adjust it',
                              kind: BtnKind.secondary,
                              block: true,
                              onPressed: () => openPlanEditor(context, draft: draft),
                            ),
                          ),
                          const SizedBox(width: s3),
                          Expanded(
                            child: GpButton(
                              'Start over',
                              kind: BtnKind.ghost,
                              block: true,
                              onPressed: () => setState(() => _step = 0),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: s2),
                      GpButton('Save plan', xl: true, onPressed: () => _save(draft)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _head(Gp g, String title, String sub) => [
    ExcludeSemantics(child: Overline('Question ${_step + 1} of $_questions')), // GpSteps already says it
    const SizedBox(height: s2),
    Text(title.toUpperCase(), style: GpText.titleLg.copyWith(color: g.ink)),
    const SizedBox(height: s2),
    Text(sub, style: GpText.body.copyWith(color: g.inkMuted)),
    const SizedBox(height: s4),
  ];

  List<Widget> _gear(Gp g) => [
    ..._head(g, 'What can you use?', 'Tick everything you have. We only pick exercises you can do.'),
    for (final gear in Gear.values)
      GpOption(
        _gearLabels[gear]!,
        check: true,
        selected: _a.gear.contains(gear),
        onTap: () => setState(
          () => _a = _a.copyWith(gear: _a.gear.contains(gear) ? ({..._a.gear}..remove(gear)) : {..._a.gear, gear}),
        ),
      ),
    GpOption(
      'Nothing, bodyweight only',
      check: true,
      selected: _a.gear.isEmpty,
      onTap: () => setState(() => _a = _a.copyWith(gear: {})),
    ),
  ];

  List<Widget> _days(Gp g) => [
    ..._head(g, 'How many days a week?', 'Pick what you can keep up. You can change it later.'),
    for (final d in [2, 3, 4, 5, 6])
      GpOption(
        '$d days',
        sub: switch (d) {
          2 || 3 => 'Whole body each time',
          4 => 'Upper body and lower body',
          5 => 'Upper, lower, then push, pull and legs',
          _ => 'Push, pull and legs, twice',
        },
        selected: _a.daysPerWeek == d,
        onTap: () => _answer(_a.copyWith(daysPerWeek: d)),
      ),
  ];

  List<Widget> _minutes(Gp g) => [
    ..._head(g, 'How long is each workout?', 'Pick what fits on a normal day.'),
    for (final m in BuilderAnswers.minutesChoices)
      GpOption(
        m == 75 ? '75 min or more' : '$m min',
        selected: _a.sessionMinutes == m,
        onTap: () => _answer(_a.copyWith(sessionMinutes: m)),
      ),
  ];

  List<Widget> _goal(Gp g) => [
    ..._head(g, 'What do you want most?', 'This sets how many sets and reps you do.'),
    for (final (goal, title, sub) in [
      (Goal.strength, 'Build strength', 'Heavier weights, fewer reps'),
      (Goal.muscle, 'Build muscle', 'Moderate weights, more reps'),
      (Goal.fitness, 'Get fitter', 'Lighter weights, plus some cardio'),
    ])
      GpOption(
        title,
        sub: sub,
        selected: _a.goal == goal,
        onTap: () => _answer(_a.copyWith(goal: goal)),
      ),
  ];

  List<Widget> _experience(Gp g) => [
    ..._head(g, 'Have you lifted before?', 'New lifters get the easiest exercises to learn.'),
    for (final (e, title, sub) in [
      (Experience.newbie, 'New to lifting', 'Or it’s been a long time'),
      (Experience.experienced, 'Lifted before', 'You know the main lifts'),
    ])
      GpOption(
        title,
        sub: sub,
        selected: _a.experience == e,
        onTap: () => _answer(_a.copyWith(experience: e)),
      ),
  ];

  List<Widget> _result(Gp g, Starter s) {
    final st = AppScope.of(context);
    return [
      const Overline('Your plan'),
      const SizedBox(height: s2),
      Text(s.name.toUpperCase(), style: GpText.titleLg.copyWith(color: g.ink)),
      const SizedBox(height: s2),
      Align(alignment: Alignment.centerLeft, child: GpBadge('In order, about ${s.aim} a week')),
      const SizedBox(height: s3),
      Text(
        '${s.who}. Do the routines in order; skip a day and the next one just waits.',
        style: GpText.body.copyWith(color: g.inkMuted),
      ),
      const SizedBox(height: s4),
      for (final (i, (name, exs)) in s.routines.indexed) ...[
        GpCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(name, style: GpText.title.copyWith(color: g.ink)),
                  ),
                  if (i == 0) const GpBadge('Next'),
                ],
              ),
              const SizedBox(height: s2),
              for (final e in exs)
                Builder(
                  builder: (context) {
                    final ex = st.exercise(e.exerciseId);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: s1),
                      child: Row(
                        children: [
                          exerciseThumb(context, ex),
                          Expanded(
                            child: Text(ex.name, style: GpText.body.copyWith(color: g.ink)),
                          ),
                          const SizedBox(width: s2),
                          Text(slotLabel(ex, e), style: GpText.label.copyWith(color: g.inkMuted)),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: s3),
      ],
    ];
  }
}
