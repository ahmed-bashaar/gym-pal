import 'package:flutter_test/flutter_test.dart';
import 'package:gym_pal/data/models.dart';
import 'package:gym_pal/data/starter_plans.dart';
import 'package:gym_pal/data/storage.dart';
import 'package:gym_pal/data/store.dart';
import 'package:gym_pal/platform/notification_content.dart';
import 'package:gym_pal/screens/swap_alternatives.dart';

void main() {
  test('ongoing notification text: resting vs working', () {
    final r = ongoingText('Push day', 2, 5, next: '82.5 kg × 8');
    expect(r.title, 'Push day · in progress');
    expect(r.body, 'Resting · next 82.5 kg × 8');
    expect(r.sub, 'Rest');
    final w = ongoingText('Push day', 2, 5);
    expect(w.body, 'Exercise 2 of 5');
    expect(w.sub, 'Elapsed');
  });

  test('swap kit chip re-filters alternatives for this workout only', () {
    final st = AppState(MemoryStorage());
    final p = st.addStarter(starters.first); // Full gym
    final w = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    final bench = st.exercise('bench-press');
    expect(swapKit(st, w), Kit.gym);
    expect(swapAlternatives(st, w, bench).length, inInclusiveRange(2, 3));

    pickSwapKit(w, Kit.none);
    expect(swapKit(st, w), Kit.none);
    final noKit = swapAlternatives(st, w, bench);
    expect(noKit.map((x) => x.id), containsAll(['push-up', 'bench-dip']));
    expect(noKit.every((x) => x.equipment == Equipment.bodyweight), isTrue);
    expect(p.kit, Kit.gym); // the plan is untouched

    st.dropActive();
    final w2 = st.startWorkout(plan: p, routine: st.nextRoutine(p));
    expect(swapKit(st, w2), Kit.gym); // next workout starts from the plan's kit again
  });
}
