import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/screens/create_exercise.dart';
import 'package:gym_pal/screens/exercise_detail.dart';
import 'package:gym_pal/screens/exercise_picker.dart';
import 'package:gym_pal/screens/finish.dart';
import 'package:gym_pal/screens/plan_sheet.dart';
import 'package:gym_pal/screens/routine_picker.dart';
import 'package:gym_pal/screens/save_as_routine.dart';
import 'package:gym_pal/screens/slot_sheet.dart';
import 'package:gym_pal/screens/swap_sheet.dart';
import 'package:gym_pal/ui/app_scope.dart';
import 'package:gym_pal/ui/keypad.dart';
import 'package:gym_pal/ui/name_dialog.dart';
import 'package:gym_pal/ui/theme.dart';
import 'package:gym_pal/ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// A phone with system bars: [insets] are the parts of the screen they cover, [keyboard] the keyboard's height.
class _Phone {
  final String name;
  final Size size;
  final EdgeInsets insets;
  final double keyboard;
  final double textScale;

  const _Phone(this.name, this.size, this.insets, {this.keyboard = 0, this.textScale = 1});

  Rect get safeArea {
    final screen = Offset.zero & size;
    final covered = insets.copyWith(bottom: keyboard > insets.bottom ? keyboard : insets.bottom);
    return covered.deflateRect(screen);
  }
}

const _phones = [
  _Phone('Android, three buttons', Size(400, 850), EdgeInsets.only(top: 24, bottom: 48)),
  _Phone('Android on its side', Size(740, 360), EdgeInsets.only(top: 24, right: 48)),
  _Phone('iPhone on its side', Size(844, 390), EdgeInsets.only(left: 47, right: 47, bottom: 21)),
  _Phone('small phone, large text', Size(320, 568), EdgeInsets.only(top: 24, bottom: 48), textScale: 2),
  _Phone('keyboard open', Size(400, 850), EdgeInsets.only(top: 24, bottom: 48), keyboard: 300),
  _Phone('keyboard open on its side', Size(740, 360), EdgeInsets.only(top: 24, right: 48), keyboard: 180),
];

typedef _OpenModal = void Function(BuildContext context, AppState appState);

final _modals = <String, _OpenModal>{
  'keypad': (context, _) => showKeypad(context, 'Weight', 80, 'kg', decimal: true),
  'exercise detail': (context, _) => showExerciseDetail(context, 'bench-press'),
  'exercise picker': (context, _) => showExercisePicker(context),
  'create exercise': (context, _) => showCreateExercise(context, 'Sled push'),
  'swap': (context, appState) => showSwapSheet(context, appState.active!.exercises.first),
  'finish': (context, _) => showFinishSheet(context),
  'save to a routine': (context, appState) => saveAsRoutineFlow(context, appState, () => appState.active!),
  'plan sheet': (context, appState) => openPlanSheet(context, appState.plans.first),
  'routine picker': (context, appState) => showRoutinePicker(context, appState.plans.first),
  'sets and reps': (context, appState) =>
      showSlotSheet(context, appState.exercise('bench-press'), const RoutineExercise('bench-press')),
  'confirm': (context, _) => showGpConfirm(
    context,
    title: 'Discard your changes?',
    text: 'Your routine stays as it was.',
    action: 'Discard',
    cancel: 'Keep editing',
  ),
  'name': (context, _) => showNameDialog(context, title: 'Rename workout', initial: 'Push', save: (_) => null),
};

/// What must stay in the safe area: buttons and scrolling parts that are not themselves inside a scrolling part.
Iterable<Element> _outermostParts(Finder modal) sync* {
  final parts = find.descendant(
    of: modal,
    matching: find.byWidgetPredicate((widget) => widget is GpButton || widget is Scrollable || widget is TextField),
  );
  for (final part in parts.evaluate()) {
    final isInsideScrollable = part.findAncestorWidgetOfExactType<Scrollable>() != null;
    if (!isInsideScrollable) yield part;
  }
}

void main() {
  for (final phone in _phones) {
    for (final MapEntry(key: name, value: open) in _modals.entries) {
      testWidgets('$name stays in the safe area: ${phone.name}', (t) async {
        t.view
          ..devicePixelRatio = 1
          ..physicalSize = phone.size
          ..viewPadding = FakeViewPadding(
            left: phone.insets.left,
            top: phone.insets.top,
            right: phone.insets.right,
            bottom: phone.insets.bottom,
          )
          ..padding = FakeViewPadding(
            left: phone.insets.left,
            top: phone.insets.top,
            right: phone.insets.right,
            bottom: phone.keyboard > 0 ? 0 : phone.insets.bottom,
          )
          ..viewInsets = FakeViewPadding(bottom: phone.keyboard);
        t.platformDispatcher.textScaleFactorTestValue = phone.textScale;
        addTearDown(t.view.reset);
        addTearDown(t.platformDispatcher.clearAllTestValues);

        final appState = AppState(MemoryStorage());
        final plan = appState.addStarter(starters.first);
        final workout = appState.startWorkout(plan: plan, routine: appState.nextRoutine(plan));
        appState.logSet(workout.exercises.first, LoggedSet(weight: 20, reps: 8));

        await t.pumpWidget(
          AppScope(
            state: appState,
            child: MaterialApp(
              theme: gpTheme(Brightness.light),
              home: const Scaffold(body: SizedBox.expand()),
            ),
          ),
        );
        open(t.element(find.byType(Scaffold)), appState);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);

        final isDialog = find.byType(Dialog).evaluate().isNotEmpty;
        final parts = _outermostParts(find.byType(isDialog ? Dialog : BottomSheet)).toList();
        expect(parts, isNotEmpty);
        for (final part in parts) {
          final box = part.renderObject! as RenderBox;
          final rect = box.localToGlobal(Offset.zero) & box.size;
          expect(phone.safeArea.expandToInclude(rect), phone.safeArea, reason: '${part.widget} at $rect');
        }

        await appState.flush();
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  }
}
