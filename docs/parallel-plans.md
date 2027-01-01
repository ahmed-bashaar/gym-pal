# Gym Pal: parallel plans, each with its own When (final design)

> **Words:** the app now calls a plan a *routine*, a routine a *workout*, and a free workout a *one-time workout*. This document, the code and the saved file keep the earlier names.

> **Status:** the behaviour below is what the app does. The parts about native Android classes, the migration and the artboards come from before the app was written in Flutter, and do not apply.

## Concept & vocabulary
- **Plan**: a named list of routines done in order (Gym: Push day → Pull day → Legs day), plus one **When** setting:
  - **In order, whenever I'm ready**: the v1 behaviour and the default. It can have an optional aim per week.
  - **On set days**: weekday chips, for example Tue Fri Sun.
  - **Every few days**: a stepper from 1 to 7. 1 reads "Every day" and 2 reads "Every other day".
- **Routine**: a saved workout. **Workout**: one logged session.
- The words "schedule", "program", "missed", "late" and "overdue" never appear in the app.
- **Parallel plans:** you can run several plans side by side. They never affect each other. Each has its own next routine, its own next day and its own weekly count. Exercises and bests are shared across plans. Targets are worked out per plan (see Data model).
- **Order picks WHICH routine; When picks WHICH DAY.** If you skip a day, the routine waits. Set days stay fixed to the calendar and nothing carries over. Every few days counts from your last workout in that plan, so a late session moves the next date.
- **What a plan can show:** "Today", "Done today", "Ready" (in-order plans) or "Next: Fri / Tomorrow / In 2 days".
- **Reminders: per-plan opt-in, in Settings.** Off by default. Each plan with a due day (On set days, Every few days) has an on/off switch and a time (default 18:00). A reminder fires only on that plan's due days, at most once per due day, never on a day the plan is already done. Copy: "Gym: Push day today" / "Tap to start when you're ready." In-order plans have no due day, so they can't remind. Local notifications scheduled on the phone (inexact, no exact-alarm permission), no backend. Notification permission is asked when the first reminder is turned on; if it is denied, the switch goes back off. A Today widget stays a v1.1 candidate.
- **No Pause, no manual ordering, no "Other routines".** Plans are ranked by when they were created. To stop using a plan, remove it; its workouts stay in History.

## Data model
- **Plan** { id, name (unique: a duplicate gets "Gym 2", and a rename to an existing name is refused), kit: GYM|DUMBBELLS|NONE (hidden; set by the starter or the source workout), when: IN_ORDER|SET_DAYS|EVERY_N, days: 7-bit mask (bit i = java.time.DayOfWeek ordinal, MON = 0; fixed in storage and backup; never saved as 0), everyN: 1..7 (default 2), weeklyAim: Int? (IN_ORDER only), routineIds: ordered list of at least 1, nextRoutineId, createdOn, whenChangedOn (starts as createdOn) }.
- **Routine** { id, planId (never null), name, exercises (unchanged) }. Starters copy their routines.
- **Workout** { unchanged, routineId?, planId?, planNameSnapshot, routineNameSnapshot, localDate (the local date at start, exported as an ISO string) }.
- **Counting rule:** a workout with 0 logged sets never counts and never changes anything.
- **nextRoutineId is the only source of truth.** It changes at these points only:
  - When a workout whose routine == next is saved, next becomes the routine after it, wrapping round.
  - When the next routine is deleted, next becomes the following routine.
  - A new plan starts on its first routine.
  - Migration and restore validate it and repair it to the first routine if needed.
  - An off-order pick, Repeat from History, and deleting or undoing a workout in History never move it.
- **Derived values** (one pure, unit-tested function of plans, workouts and today):
  - lastDone = the latest localDate in the plan. doneToday = (lastDone == today). A future lastDone counts as today.
  - SET_DAYS: due if today is in the mask; otherwise "Next: <next mask day>".
  - EVERY_N: dueOn = lastDone + N, or whenChangedOn if there is no lastDone. The plan is due when today ≥ dueOn. It stays plain "Today", with no count of how late it is. Otherwise it reads "Tomorrow" or "In k days".
  - IN_ORDER: Ready, unless it is done today or its aim is met this week (then "Ready any time").
  - All date maths uses LocalDate.
  - **"Today" is a Flow.** It re-emits at local midnight, on ACTION_TIME_CHANGED and ACTION_TIMEZONE_CHANGED, and in onResume. Finish uses the workout's start localDate.
- **Weekly count** (shown on Finish only):
  - SET_DAYS: "n of d this week". d counts the mask days in this locale week on or after whenChangedOn.
  - IN_ORDER with an aim: "n of aim this week".
  - Otherwise "n this week". It also falls back to "n this week" when d is 0 or n is greater than d.
  - The week start comes from WeekFields.of(locale).
- **Targets:** target(exerciseId, planId?) uses the last session of that exercise in the same plan. It falls back to the global last session. Free workouts use the global last session. Bests and PRs stay global.
  - Test: gym 30 kg, then home 10 kg, then gym again. The target must be 30 kg or more.
- **Migration** (on app update and when restoring a v1 file; the schemaVersion goes up):
  - The v1 plan becomes Plan(IN_ORDER, aim = Q1 or null, kit = Q2 or GYM, next kept).
  - Loose v1 routines go into a plan "My routines" (IN_ORDER, no aim).
  - Backfill: each workout gets planId from its routine's plan, plus both name snapshots, and localDate from startedAt in the current time zone.
  - Import: dangling ids are dropped, and a file newer than the app is refused with "Update Gym Pal to restore this file".
  - Write the migration test first: a v1 fixture → migrate → check weekCount and lastDone.

## Navigation & Train screen
The 3 tabs and the gear stay as in v1. Top bar: "Train" plus the gear. The screen is one scroll, in this order:
1. **Resume card**, only while a workout runs: a plain card with "Gym · in progress" and a Live badge, the routine, one meta line, a filled "Resume" and a danger text "Discard workout". It replaces the resume bar on Train (never both), sits above the Today cards and hides every other Start (v1 rule).
2. **Overline:** "Today · Wed 16 Dec". On a rest day: "Today · Wed 16 Dec · Rest day".
3. **Today:** one card for **each** plan due or Ready today. Every Today card looks the same and gets the same weight; no plan outranks another. Cards stay in creation order all day, so the layout never shifts after a Save.
   - **Plan line:** a 56dp tappable row with the kit icon, the plan name and its rule ("Tue Fri Sun", "Every other day") ›. It opens the Plan sheet.
   - **Body:** the routine title ("Push day"), the exercise names (2 lines max), "5 exercises · about 50 min", and the text link "Pick another" (hidden when the plan has one routine).
   - **Button:** filled, full-width "Start Push day".
   - **Done state:** "✓ Push day done · 52 min", 1 new best line, and the next line. No Start button; the swap icon beside the title starts another of the plan's routines (hidden when it has one).
   - **Next line, one format everywhere** (Train and Finish): "Next: {when} · {routine}", for example "Next: Sun · Pull day" or "Next: When you're ready · Full Body B".
4. **Coming up:** a lesser card for each plan not due today, under the Today cards. It's an outline card with no fill: a small "Gym · Tue Fri Sun ›" line, the title "Pull day · Sun", the meta, and an outline "Start early" button. On a rest day the overline is followed by the line "Nothing planned today. Rest, or start one early." and then the Coming up cards.
5. **Footer:** "Free workout" (secondary) and "Add a plan" (ghost).

Today cards use filled buttons and Coming up cards use outline buttons, so what's due today always stands out. With one in-order plan, the screen looks like v1, with the plan line on the card.

**Routine picker sheet** (small): a header with the plan name and when it's next ("Gym · Next today"), the line "Just for today. Push day stays next.", then the routines with a "Next" badge, "N exercises · last {day}" and an outline Start on each.

## Flows (tap counts)
- **PPL on Sun Tue Fri:** plan line (1) → "On set days" (2) → Sun (3), Tue (4), Fri (5) → Done (6). The live line reads "Next: Fri · Legs day. Skip a day and the routine just waits."
- **Core every other day:** plan line (1) → "Every few days" (2); the stepper already shows 2, "Every other day" → Done (3). Every 3 days takes 1 more tap (+).
- **Back to in order:** plan line (1) → "In order" (2) → Done (3).
- **Add a home core plan:** Add a plan (1) → "Add plan" on Core at home (2). You return to Train with the snackbar "Core at home added · Set days". The plan is due today, every other day, with kit No equipment.
  - The PPL starter is added as In order with an aim of 3. The same snackbar action "Set days" opens the When section. No starter makes up weekdays.
  - If the new plan is the same kind as an existing one, the snackbar reads "Upper/Lower added · Remove Full Body". That action opens the Remove confirm dialog.
- **Start gym:** 1 tap.
- **Start core on its due day:** 1 tap (its Today card).
- **Start core early:** "Start early" on its Coming up card (1). The early session counts. It moves the next date for an every-few-days plan; set days stay fixed.
- **Wrong start:** before the first set is logged, the player shows "Not this one? Back to Train" (1). It drops the workout and changes nothing.
- **Both plans on one day:** Start Push day (1) → … → Save. The Gym card becomes ✓ and the Core card keeps its Start. Start Core A (1). The order doesn't matter.
- **Pick another routine:** "Pick another" (1) → Start Legs day (2). This is just for today; Push stays next.
- **Remove a plan:** plan line (1) → Remove plan (2) → confirm "Remove Core at home and its 2 routines? Your workouts stay in History." → Remove (3).
- **Save a free workout as a routine:** Save as routine (1) → "Add to" sheet → choose a plan (2) → Save (3). Nothing is preselected, and each option shows what will happen, for example "Gym: it'll come after Legs day". "New plan…" asks for a name and a When (+2). With no plans at all, the sheet is skipped and the routine goes into "My routines" (1 tap, like v1).
- **Swap:** 3 taps, unchanged. The label reads "Always in Push day".

## Changes to each screen
- **Train:** as specified above. "Your routines" moves to the routine picker and the Plan sheet. "Starter plans" becomes **Add a plan**.
- **Add a plan** (push; replaces Starter plans): 7 starters, adding "Push / Pull / Legs · 3 days" and "Core at home · 10 min · no equipment". Each expands inline and has an "Add plan" button. There is no Replace sheet.
- **Plan sheet** (new, full height):
  - **Editing rules:** changes apply on Done. Back or a swipe with changes shows the dialog "Keep this change? · Discard / Keep".
  - **Contents, top to bottom:**
    - Header: the name with a pencil (tap to rename) on the left, close ✕ on the right, like every other sheet.
    - The When control, segmented [In order | On set days | Every few days]:
      - In order: an aim stepper, "About 3 a week".
      - On set days: 3-letter chips (Mon Tue Wed… in en_GB), at least 56dp, with a check mark when selected. They are in locale order and wrap at 200% text. They start from the previous mask, or empty with Done disabled and the hint "Pick the days you'll train".
      - Every few days: a stepper from 1 to 7.
    - The live "Next:" line.
    - The routines in order, with a "Next" badge and a ⋮ on each holding Rename and Delete. Delete is hidden on the last routine.
    - Remove plan (danger text button) right under the routines, away from the thumb zone.
    - Pinned at the bottom: the XL "Done" (disabled while no day is picked).
  - **Never opened from "Pick another".**
- **Workout:**
  - "Not this one? Back to Train" until the first set is logged.
  - No plan overline.
  - Targets are per plan.
  - The tap guard also covers any primary button that appears right after a sheet closes, for 0.4 s.
- **Exercise sheet / Swap:** the alternatives are filtered by the plan's kit. A small chip ("Full gym ▾") changes the kit for this workout only. Free workouts use the kit of the most recent plan workout, or Full gym. "Always in Push day" is hidden when the workout has no routine.
- **Finish:**
  - Week line for that plan, for example "Gym · 2 of 3 this week" or "Core · 3 this week".
  - "Next time" line, for example "Next: Sun · Pull day", "Next: Sun · Core B" or "Next: When you're ready · Pull day".
  - "Update routine" shows only when the exercises changed.
  - Save as routine opens the "Add to" sheet: radio rows, nothing selected, "Save routine" disabled until a plan is picked. Saving into a plan sets the workout's planId and routineId, so it counts.
  - No "Also today" line.
- **Exercises:** unchanged. Exercise detail has no plan tags.
- **Confirms** (Remove plan, Unsaved change, Restore, Reset): one centred dialog, Cancel left, action right. Not a bottom sheet.
- **History:** rows show "Gym · Today · 52 min" only when 2 or more plans exist. Week headers read "This week · 5 workouts", never a ratio. Session detail always shows the plan: the live name, or the snapshot once the plan has been removed. Repeat carries the plan if the routine still exists and behaves like "Pick another".
- **Settings:** one new section, Reminders (one row per plan, see Concept). The restore summary reads "214 workouts · Plans: Gym, Core at home". A file from a newer app version is refused.
- **Feature-plan doc:**
  - Remove "Calendar scheduling" from the Excluded list. Add "Missed/overdue states, catch-up backlogs, fixed weekday→routine mapping, calendar view".
  - Replace "Push notifications and reminders" in the Excluded list with "Push notifications from a server, and reminders on by default".

## Edge cases
- **Skipped set day:** on Monday, Gym appears in Coming up as "Push day · Tue". Nothing says missed and nothing piles up.
- **Set-days plan done on an off day:** it counts and the rotation moves on. The next set day shows the following routine.
- **Every few days, done late** (due Thu, done Sat): the next date is Mon. After a long gap it shows a single "Today".
- **Accidental start:** a workout with 0 sets never counts. "Not this one?" removes it in 1 tap.
- **While a workout runs:** every Start is hidden (Today cards, Start early, picker, Add-to). In the plan that is running, Remove plan and Delete of the running routine are disabled, with the line "Finish or discard your workout first". When, name and rename are still allowed.
- **Same plan twice in a day:** both workouts count. The rotation moves on only if each was the next routine.
- **Crossing midnight:** a workout belongs to the day it started (test: start 23:50, finish 00:40). One finished more than an hour after its last set ends at that set, as Finish was forgotten. A set logged more than 4 hours after the one before counts as entered late and does not move the end. DST and time-zone changes use LocalDate. Train refreshes at midnight and on resume.
- **When changed mid-week:** the ratio counts only from whenChangedOn. Workouts already done still count.
- **Two in-order plans:** both are Ready, so both get Today cards.
- **3 or more plans due:** 3 equal Today cards. Design and test with up to 3.
- **No plans** (none added yet, or all removed): the v1 "No plan yet" empty state.
- **Same exercise in 2 plans:** one best, separate targets.
- **Weekly count, week start:** a Sun Tue Fri plan is tested for weekCount in both en_US and en_GB.
- **200% text:** chips wrap to 2 rows, and plan lines and rows wrap instead of truncating.

## Artboards & states
- **Main.dc.html:**
  - Up next (single in-order plan, regression check)
  - Done today
  - Workout minimized (2 plans, Starts hidden)
  - No plan
  - Gym + Core due (2 Today cards)
  - Gym done, Core still due
  - Both done + Coming up
  - Rest day (line + Coming up cards)
  - Two in-order plans (2 Today cards)
  - Plan added snackbar (Set days)
  - Routine picker sheet
  - Gym + Core due · 200% text
- **Workout.dc.html:**
  - Set ready
  - Resting
  - Rest over
  - Set logged + Undo
  - New PR
  - First time (beginner hint; Cable fly in a Free workout, never done before)
  - Keypad open
  - Hold running (Core A)
  - Last set → Finish (Core A)
  - Not this one? (no sets yet), new
- **ExerciseSheet.dc.html:**
  - How-to + history
  - Never done before
  - Can't do this? (swap), updated with the kit chip and "Always in Push day"
- **Finish.dc.html:**
  - New bests (set days: "Gym · 2 of 3 this week · Next: Sun · Pull day")
  - No new bests (every few days: "Core at home · 3 this week · Next: Sun · Core B")
  - Unlogged sets
  - Save as routine → Add to, new
- **PlanSheet.dc.html** (new):
  - In order
  - On set days
  - No day picked
  - Every few days
  - Routine menu
  - Unsaved change
  - Remove confirm
  - On set days · 200% text
- **AddPlan.dc.html** (new):
  - Starter list
  - Core at home expanded
- **Exercises.dc.html:**
  - All
  - Filtered: Legs
  - No results
  - Workout minimized
- **History.dc.html:**
  - Workouts list (plan tags, plain week total)
  - Empty
  - Session detail
- **Settings.dc.html:**
  - Default
  - Backup saved
  - Restore confirm (plan names)
  - Restore: newer file, new
- **Theme and text size:** dark theme and 200% text for "Gym + Core due" and for "On set days".

## Rejected critique points
- **C1.1, set-days-first ranking:** rejected. It can put an added home plan above the main gym plan. Creation order is predictable, and "Start Push day" plus "Not this one?" cover a wrong tap.
- **C1.3, "filled Start on the next app open":** replaced by a simpler rule. Today cards keep their slots all day, so nothing moves under the thumb.
- **C1.5, separate Rest day card:** replaced by a line ("Nothing planned today. Rest, or start one early.") above the Coming up cards.
- **C1.9 and C3.5, Replace = pause:** rejected because Pause is cut. Replacing a plan is an explicit Remove behind a confirm, and the workouts stay.
- **C1.10, "No plan" preselected in "Add to":** rejected because loose routines are gone. Nothing is preselected and each option shows its effect, so adding still takes an explicit tap.
- **C1.12, "More" row:** not needed. Paused and Other routines no longer exist.
- **C2.3a, Rest day only as an overline:** rejected. It breaks the v1 rule "Start within 1 tap".
- **C2.8, keep "Other routines" for migrated users:** rejected. Migration puts loose routines into a "My routines" plan, so routines never have a null plan.
- **C3.4, "Move to plan…":** v1.1, together with the routine editor. Nothing is stranded once "My routines" exists.
- **C3.6, seed today / no Done-disabled:** rejected. Seeding today is the trap C1.8 describes. With changes applied on Done, an empty mask can never be saved.
- **C3.8, ghost Start on Coming up and a real "Show first":** manual ordering is still cut (C2.7). Superseded on Start: Coming up cards now carry an outline "Start early", visually weaker than the filled Today buttons.
- **P1 draft's "Do this next" / Move up / Move down / Show first / Pause / Kit row / Every day chip / card week counts / player overline / Exercise-detail tags:** cut, per C2.

**Mock data (artboards):** today is Fri 18 Dec, en_GB, so weeks start Monday. Gym (Tue Fri Sun): Pull Sun 13, Legs Tue 15, Push Fri 18. Core at home (every other day): Core A Mon 14, Core B Wed 16, Core A Fri 18. Thu 17 is the rest day. Single-plan states use Wed 16.
