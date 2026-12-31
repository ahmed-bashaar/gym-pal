import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../main.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'build_plan.dart';
import 'plan_editor.dart';
import 'plan_sheet.dart';

/// Pushes the "Add a plan" starter list.
Future<void> openAddPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _AddPlan()));

String _kitLabel(Kit k) => switch (k) {
  Kit.gym => 'Full gym',
  Kit.dumbbells => 'Dumbbells',
  Kit.none => 'No equipment',
};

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
      showGpSnack(
        nav.context,
        '${p.name} added',
        action: 'Remove ${old.name}',
        onAction: () async {
          if (await confirmRemovePlan(nav.context, old) && st.plans.contains(old)) st.removePlan(old);
        },
      );
    } else {
      showGpSnack(
        nav.context,
        '${p.name} added',
        action: 'Set days',
        onAction: () => openPlanSheet(nav.context, p, focusWhen: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final g = context.gp;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(space2, space2, space4, 0),
              child: Row(
                children: [
                  GpIconButton(Icons.arrow_back, label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: space2),
                  Expanded(
                    child: Text('ADD A PLAN', style: GpText.titleLg.copyWith(color: g.ink)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(space4),
                children: [
                  _BigChoice(icon: Icons.checklist, title: 'Build one for me', onTap: () => openBuildPlan(context)),
                  const SizedBox(height: space3),
                  _BigChoice(icon: Icons.edit_note, title: 'Make my own', onTap: () => openPlanEditor(context)),
                  const SizedBox(height: space6),
                  const Overline('Starter plans'),
                  const SizedBox(height: space3),
                  for (final s in starters) ...[
                    GpCard(
                      padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            button: true,
                            expanded: _open == s,
                            child: InkWell(
                              onTap: () => setState(() => _open = _open == s ? null : s),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(minHeight: tapGym),
                                child: Row(
                                  children: [
                                    Icon(kitIcon(s.kit), color: g.ink, semanticLabel: _kitLabel(s.kit)),
                                    const SizedBox(width: space3),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(s.name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                          Text(s.who, style: GpText.caption.copyWith(color: g.ink)),
                                        ],
                                      ),
                                    ),
                                    Icon(_open == s ? Icons.expand_less : Icons.expand_more, color: g.ink),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_open == s) ...[
                            const SizedBox(height: space2),
                            Container(
                              decoration: BoxDecoration(
                                color: g.surface2,
                                borderRadius: BorderRadius.circular(radiusMd),
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (final (name, exs) in s.routines)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(vertical: space1),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(name, style: GpText.bodyStrong.copyWith(color: g.ink)),
                                          Text(
                                            exs.map((e) => st.exercise(e.exerciseId).name).join(' · '),
                                            style: GpText.caption.copyWith(color: g.ink),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: space3),
                            GpButton('Add plan', block: true, onPressed: () => _add(s)),
                            const SizedBox(height: space2),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: space3),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top-of-screen card: icon, title, chevron.
class _BigChoice extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _BigChoice({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = context.gp;
    return Semantics(
      button: true,
      child: Material(
        color: g.surface,
        borderRadius: BorderRadius.circular(radiusLg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radiusLg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: tapXl),
            child: Padding(
              padding: const EdgeInsets.all(space4),
              child: Row(
                children: [
                  Icon(icon, color: g.ink, size: 28),
                  const SizedBox(width: space3),
                  Expanded(
                    child: Text(title, style: GpText.titleSm.copyWith(color: g.ink)),
                  ),
                  Icon(Icons.chevron_right, color: g.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
