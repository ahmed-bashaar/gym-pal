import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// The starter that setup suggests for [days] a week with [kit].
Starter setupStarter(int days, Kit kit) {
  final name = switch (kit) {
    Kit.gym => {2: 'Full Body 2 days', 4: 'Upper / Lower'}[days] ?? 'Full Body',
    Kit.dumbbells => 'Dumbbell full body',
    Kit.none => 'Bodyweight',
  };
  return starters.firstWhere((s) => s.name == name);
}

/// Adds the suggested plan, in order, aiming for [days] a week.
void applySetup(BuildContext context, int days, Kit kit) {
  final st = AppScope.read(context);
  final p = st.addStarter(setupStarter(days, kit));
  if (p.weeklyAim != days) st.setWhen(p, When.inOrder, aim: days);
}

/// First-run setup: two auto-advancing questions, then the suggested plan.
class SetupScreen extends StatefulWidget {
  /// "Skip, I'll log my own": no plan, straight to Train.
  final VoidCallback onSkip;
  const SetupScreen({super.key, required this.onSkip});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _step = 0;
  int? _days;
  Kit? _kit;

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _step--);
      },
      child: Scaffold(
        backgroundColor: g.bg,
        body: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(s1, s2, s4, 0),
              child: Row(children: [
                if (_step > 0)
                  GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => setState(() => _step--))
                else
                  const SizedBox(width: tapMin, height: tapMin),
                if (_step < 2) ...[
                  const SizedBox(width: s2),
                  Expanded(child: _Steps(_step)),
                ],
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(s4, s4, s4, s6),
                children: switch (_step) {
                  0 => _q1(g),
                  1 => _q2(g),
                  _ => _result(g),
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(s4, 0, s4, s4),
              child: _step == 2
                  ? GpButton('Start using it', xl: true, onPressed: () => applySetup(context, _days!, _kit!))
                  : _step == 0
                      ? GpButton('Skip, I’ll log my own', kind: BtnKind.ghost, block: true, onPressed: widget.onSkip)
                      : const SizedBox.shrink(),
            ),
          ]),
        ),
      ),
    );
  }

  List<Widget> _head(Gp g, String over, String title, String sub) => [
        Overline(over),
        const SizedBox(height: s2),
        Text(title.toUpperCase(), style: GpText.titleLg.copyWith(color: g.ink)),
        const SizedBox(height: s2),
        Text(sub, style: GpText.body.copyWith(color: g.inkMuted)),
        const SizedBox(height: s4),
      ];

  List<Widget> _q1(Gp g) => [
        ..._head(g, 'Question 1 of 2', 'How many days a week?', 'Pick what you can keep up. You can change it later.'),
        for (final (d, sub) in [(2, 'Full body, A and B'), (3, 'Full body, A and B alternating'), (4, 'Upper body / lower body')])
          _Option('$d days', sub, selected: _days == d, onTap: () => setState(() {
                _days = d;
                _step = 1;
              })),
      ];

  List<Widget> _q2(Gp g) => [
        ..._head(g, 'Question 2 of 2', 'Where do you train?', 'We only suggest exercises you have the kit for.'),
        for (final (k, title, sub) in [
          (Kit.gym, 'Full gym', 'Barbells, racks, machines'),
          (Kit.dumbbells, 'Dumbbells only', 'Home or hotel gym'),
          (Kit.none, 'No equipment', 'Bodyweight anywhere'),
        ])
          _Option(title, sub, selected: _kit == k, onTap: () => setState(() {
                _kit = k;
                _step = 2;
              })),
      ];

  List<Widget> _result(Gp g) {
    final st = AppScope.of(context);
    final s = setupStarter(_days!, _kit!);
    return [
      const Overline('Your plan'),
      const SizedBox(height: s2),
      Text(s.name.toUpperCase(), style: GpText.titleLg.copyWith(color: g.ink)),
      const SizedBox(height: s2),
      Align(alignment: Alignment.centerLeft, child: GpBadge('In order, about $_days a week')),
      const SizedBox(height: s3),
      Text(s.who, style: GpText.body.copyWith(color: g.inkMuted)),
      const SizedBox(height: s4),
      for (final (i, (name, exs)) in s.routines.indexed) ...[
        GpCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(name, style: GpText.title.copyWith(color: g.ink))),
              if (i == 0) const GpBadge('Next'),
            ]),
            const SizedBox(height: s2),
            Text(exs.map((e) => st.exercise(e.exerciseId).name).join(' · '), style: GpText.body.copyWith(color: g.inkMuted)),
          ]),
        ),
        const SizedBox(height: s3),
      ],
      const SizedBox(height: s2),
      Row(children: [
        Expanded(child: Text('Units', style: GpText.body.copyWith(color: g.inkMuted))),
        for (final u in ['kg', 'lb'])
          Semantics(
            button: true,
            selected: st.units == u,
            child: InkWell(
              onTap: () => AppScope.read(context).setUnits(u),
              borderRadius: BorderRadius.circular(rMd),
              child: Container(
                constraints: const BoxConstraints(minWidth: tapMin, minHeight: tapMin),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: s3),
                decoration: BoxDecoration(color: st.units == u ? g.ink : g.surface2, borderRadius: BorderRadius.circular(rMd)),
                child: Text(u, style: GpText.label.copyWith(color: st.units == u ? g.bg : g.ink)),
              ),
            ),
          ),
      ]),
    ];
  }
}

/// Two short bars: done/current filled with ink.
class _Steps extends StatelessWidget {
  final int step;
  const _Steps(this.step);

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      label: 'Question ${step + 1} of 2',
      child: Row(children: [
        for (var i = 0; i < 2; i++) ...[
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: i <= step ? g.ink : g.lineStrong, borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: s2),
        ],
      ]),
    );
  }
}

/// Setup answer (gp-option): outlined; selected fills with ink.
class _Option extends StatelessWidget {
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  const _Option(this.title, this.sub, {required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    final fg = selected ? g.bg : g.ink;
    return Padding(
      padding: const EdgeInsets.only(bottom: s3),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? g.ink : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(rMd),
            side: BorderSide(color: selected ? g.ink : g.lineStrong, width: 2),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(rMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tapGym, minWidth: double.infinity),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s3),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: GpText.label.copyWith(color: fg)),
                  const SizedBox(height: 2),
                  Text(sub, style: GpText.caption.copyWith(color: fg)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
