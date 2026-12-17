import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../logic/schedule.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'build_plan.dart';
import 'plan_editor.dart';
import 'plan_sheet.dart';

/// Pushes the "Add a plan" starter list.
Future<void> openAddPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _AddPlan()));

String _kitLabel(Kit k) => switch (k) { Kit.gym => 'Full gym', Kit.dumbbells => 'Dumbbells', Kit.none => 'No equipment' };

/// An existing plan made from a starter of the same family as [s], or null.
// shortcut: matches by the starter's name (or "Name 2"), so a renamed plan is not found; store the starter id on Plan to fix.
Plan? sameKindPlan(List<Plan> plans, Starter s, {Plan? except}) {
  Starter? starterOf(Plan p) {
    final base = p.name.replaceFirst(RegExp(r' \d+$'), '');
    return starters.where((x) => x.name == p.name).firstOrNull ?? starters.where((x) => x.name == base).firstOrNull;
  }

  return plans.where((p) => p != except && starterOf(p)?.family == s.family).firstOrNull;
}

class _AddPlan extends StatefulWidget {
  const _AddPlan();
  @override
  State<_AddPlan> createState() => _AddPlanState();
}

class _AddPlanState extends State<_AddPlan> {
  Starter? _open;

  void _add(Starter s) {
    final st = AppScope.read(context);
    final nav = Navigator.of(context);
    final p = st.addStarter(s);
    final old = sameKindPlan(st.plans, s, except: p);
    nav.pop();
    // This screen is gone after pop; the navigator's context sits above Train.
    if (old != null && st.active?.planId != old.id) {
      showGpSnack(nav.context, '${p.name} added', action: 'Remove ${old.name}', onAction: () async {
        if (await confirmRemovePlan(nav.context, old) && st.plans.contains(old)) st.removePlan(old);
      });
    } else {
      showGpSnack(nav.context, '${p.name} added',
          action: 'Set days', onAction: () => openPlanSheet(nav.context, p, focusWhen: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(s2, s2, s4, 0),
            child: Row(children: [
              GpIconButton(Icons.chevron_left, label: 'Back', onPressed: () => Navigator.pop(context)),
              const SizedBox(width: s2),
              Expanded(child: Text('ADD A PLAN', style: GpText.titleLg.copyWith(color: g.ink))),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.all(s4), children: [
              Text('Plans run side by side. Each one keeps its own days and its own next routine.',
                  style: GpText.body.copyWith(color: g.inkMuted)),
              const SizedBox(height: s4),
              _BigChoice(
                  icon: Icons.auto_awesome_outlined,
                  title: 'Build one for me',
                  sub: 'Answer five quick questions and get a plan that fits.',
                  onTap: () => openBuildPlan(context)),
              const SizedBox(height: s3),
              _BigChoice(
                  icon: Icons.edit_note,
                  title: 'Make my own',
                  sub: 'Choose your own routines and exercises.',
                  onTap: () => openPlanEditor(context)),
              const SizedBox(height: s6),
              const Overline('Or start from a starter'),
              const SizedBox(height: s3),
              for (final s in starters) ...[
                GpCard(
                  padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s2),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Semantics(
                      button: true,
                      expanded: _open == s,
                      child: InkWell(
                        onTap: () => setState(() => _open = _open == s ? null : s),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: tapGym),
                          child: Row(children: [
                            Icon(kitIcon(s.kit), color: g.ink),
                            const SizedBox(width: s3),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(s.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                Text('${s.who} · ${_kitLabel(s.kit)} · ${s.routines.length} routines',
                                    style: GpText.caption.copyWith(color: g.ink)),
                              ]),
                            ),
                            Icon(_open == s ? Icons.expand_less : Icons.expand_more, color: g.ink),
                          ]),
                        ),
                      ),
                    ),
                    if (_open == s) ...[
                      const SizedBox(height: s2),
                      Container(
                        decoration: BoxDecoration(color: g.surface2, borderRadius: BorderRadius.circular(rMd)),
                        padding: const EdgeInsets.symmetric(horizontal: s4, vertical: s2),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          for (final (name, exs) in s.routines)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: s1),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                Text(exs.map((e) => st.exercise(e.exerciseId).name).join(' · '),
                                    style: GpText.caption.copyWith(color: g.ink)),
                              ]),
                            ),
                        ]),
                      ),
                      const SizedBox(height: s3),
                      HintLine(
                        icon: Icons.track_changes,
                        target: true,
                        text: Text(
                            'Starts ${s.when == When.everyN ? everyNLabel(s.everyN).toLowerCase() : s.aim == null ? 'in order' : 'in order, about ${s.aim} a week'}. Change it any time.'),
                      ),
                      const SizedBox(height: s3),
                      GpButton('Add plan', block: true, onPressed: () => _add(s)),
                      const SizedBox(height: s2),
                    ],
                  ]),
                ),
                const SizedBox(height: s3),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Top-of-screen card: icon, title, one line, chevron.
class _BigChoice extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  const _BigChoice({required this.icon, required this.title, required this.sub, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      button: true,
      child: Material(
        color: g.surface,
        borderRadius: BorderRadius.circular(rLg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(rLg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: tapXl),
            child: Padding(
              padding: const EdgeInsets.all(s4),
              child: Row(children: [
                Icon(icon, color: g.ink, size: 28),
                const SizedBox(width: s3),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: GpText.titleSm.copyWith(color: g.ink)),
                    Text(sub, style: GpText.caption.copyWith(color: g.ink)),
                  ]),
                ),
                Icon(Icons.chevron_right, color: g.ink),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
