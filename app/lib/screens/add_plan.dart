import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/starter_plans.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'build_plan.dart';
import 'plan_editor.dart';
import 'plan_sheet.dart';

/// Pushes the "Add a plan" starter list.
Future<void> openAddPlan(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const _AddPlan()));

/// An existing plan made from a starter of the same family as [starter], or null.
// shortcut: matches by the starter's name (or "Name 2"), so a renamed plan is not found; store the starter id on Plan to fix.
Plan? sameKindPlan(List<Plan> plans, Starter starter, {Plan? except}) =>
    plans.where((plan) => plan != except && _starterOf(plan)?.family == starter.family).firstOrNull;

Starter? _starterOf(Plan plan) => _starterNamed(plan.name) ?? _starterNamed(_withoutNumber(plan.name));

Starter? _starterNamed(String name) => starters.where((starter) => starter.name == name).firstOrNull;

/// "Full Body 2" is a second copy of "Full Body".
String _withoutNumber(String planName) => planName.replaceFirst(RegExp(r' \d+$'), '');

class _AddPlan extends StatefulWidget {
  const _AddPlan();

  @override
  State<_AddPlan> createState() => _AddPlanState();
}

class _AddPlanState extends State<_AddPlan> {
  Starter? _openStarter;

  void _toggle(Starter starter) => setState(() => _openStarter = _openStarter == starter ? null : starter);

  void _add(Starter starter) {
    final appState = AppScope.read(context);
    final navigator = Navigator.of(context);
    final added = appState.addStarter(starter);
    final oldPlan = sameKindPlan(appState.plans, starter, except: added);
    navigator.pop();

    // This screen is gone after pop; the navigator's context sits above Train.
    final trainContext = navigator.context;
    if (oldPlan != null && appState.active?.planId != oldPlan.id) {
      Future<void> removeOldPlan() async {
        final confirmed = await confirmRemovePlan(trainContext, oldPlan);
        if (confirmed && appState.plans.contains(oldPlan)) appState.removePlan(oldPlan);
      }

      showGpSnack(trainContext, '${added.name} added', action: 'Remove ${oldPlan.name}', onAction: removeOldPlan);
    } else {
      showGpSnack(
        trainContext,
        '${added.name} added',
        action: 'Set days',
        onAction: () => openPlanSheet(trainContext, added, focusWhen: true),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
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
                  child: Text('ADD A PLAN', style: GpText.titleLg.copyWith(color: context.gp.ink)),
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
                for (final starter in starters) ...[
                  _StarterCard(
                    starter: starter,
                    isOpen: starter == _openStarter,
                    onToggle: () => _toggle(starter),
                    onAdd: () => _add(starter),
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

/// Top-of-screen card: icon, title, chevron.
class _BigChoice extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  const _BigChoice({required this.icon, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return Semantics(
      button: true,
      child: Material(
        color: colors.surface,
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
                  Icon(icon, color: colors.ink, size: 28),
                  const SizedBox(width: space3),
                  Expanded(
                    child: Text(title, style: GpText.titleSm.copyWith(color: colors.ink)),
                  ),
                  Icon(Icons.chevron_right, color: colors.ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A starter plan; open, it lists the routines and offers Add plan.
class _StarterCard extends StatelessWidget {
  final Starter starter;
  final bool isOpen;
  final VoidCallback onToggle;
  final VoidCallback onAdd;
  const _StarterCard({required this.starter, required this.isOpen, required this.onToggle, required this.onAdd});

  @override
  Widget build(BuildContext context) => GpCard(
    padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          expanded: isOpen,
          child: InkWell(
            onTap: onToggle,
            child: _StarterTitle(starter: starter, isOpen: isOpen),
          ),
        ),
        if (isOpen) ...[
          const SizedBox(height: space2),
          _StarterRoutines(starter: starter),
          const SizedBox(height: space3),
          GpButton('Add plan', block: true, onPressed: onAdd),
          const SizedBox(height: space2),
        ],
      ],
    ),
  );
}

class _StarterTitle extends StatelessWidget {
  final Starter starter;
  final bool isOpen;
  const _StarterTitle({required this.starter, required this.isOpen});

  @override
  Widget build(BuildContext context) {
    final colors = context.gp;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: tapGym),
      child: Row(
        children: [
          Icon(kitIcon(starter.kit), color: colors.ink, semanticLabel: _kitLabel(starter.kit)),
          const SizedBox(width: space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(starter.name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                Text(starter.who, style: GpText.caption.copyWith(color: colors.ink)),
              ],
            ),
          ),
          Icon(isOpen ? Icons.expand_less : Icons.expand_more, color: colors.ink),
        ],
      ),
    );
  }
}

String _kitLabel(Kit kit) => switch (kit) {
  Kit.gym => 'Full gym',
  Kit.dumbbells => 'Dumbbells',
  Kit.none => 'No equipment',
};

/// Each routine's name with its exercises on one line.
class _StarterRoutines extends StatelessWidget {
  final Starter starter;
  const _StarterRoutines({required this.starter});

  @override
  Widget build(BuildContext context) {
    final appState = AppScope.of(context);
    final colors = context.gp;
    return Container(
      decoration: BoxDecoration(color: colors.surface2, borderRadius: BorderRadius.circular(radiusMd)),
      padding: const EdgeInsets.symmetric(horizontal: space4, vertical: space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (name, slots) in starter.routines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: space1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: GpText.bodyStrong.copyWith(color: colors.ink)),
                  Text(
                    slots.map((slot) => appState.exercise(slot.exerciseId).name).join(' · '),
                    style: GpText.caption.copyWith(color: colors.ink),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
