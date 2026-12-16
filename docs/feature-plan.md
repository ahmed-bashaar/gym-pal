# Gym companion app: final feature plan (v1, revised)

> **Update:** parallel plans, each with its own schedule (in order, set weekdays, or every few days), are specified in [parallel-plans.md](parallel-plans.md). Where the two differ (Train, Starter plans, Up next, weekly count, Excluded list), parallel-plans.md wins.

## Principles
- **One obvious next action.** Every screen has one primary button, placed in the bottom thumb zone. Opening the app should lead to "Start" or "Resume" within 1 tap.
- **Logging a planned set takes 1 tap, even while resting.** Values are prefilled with today's target. Numbers change with steppers or a numeric keypad, never the text keyboard. The rest timer starts itself. Every tap target is at least 56dp.
- **Help appears in the flow, at the moment it's needed.** Form cues, starting weight, plates per side, the warm-up and the next target appear inside the workout as short passive lines. Beginners never have to go looking for them, and regular lifters can ignore them.
- **One pattern per job.** One Exercise detail sheet, one way to edit a set (tap it, edit in place), one chip row for finding exercises, and one way back to a running workout.
- **Calm, honest feedback.** Progress shows up as plain facts ("New best", "Last time", ▲/=). There are no streaks, badges, confetti or guilt copy. A missed day is never shown as "missed".
- **Readable by everyone.** Text scales to 200% without clipping numbers, and colour is never the only signal (▲/= always come with words).
- **Your data is safe on this phone.** Every input saves immediately, a workout can always be resumed, and a file backup is built in. There are no accounts and no backend to run; Android Auto Backup is on (set up once, nothing to maintain), so a new phone restores history.

## Navigation model
- **Material bottom nav with 3 labeled destinations: TRAIN (default) | EXERCISES | HISTORY.** These map to "What do I do now?", "How do I do this, and am I improving at it?" and "What have I done?".
- **Settings** is a gear icon in the top app bar, in the same spot on all 3 tabs. It is never a tab.
- **The active workout is a full-screen focus mode.** It hides the bottom nav, so the only choices are log, rest or finish. Minimize (chevron or system Back) collapses it to a persistent bar above the bottom nav on EXERCISES and HISTORY: "Full Body B · 24:13 · Rest 0:45 · Resume". On TRAIN the same element appears expanded as the Resume card. It is always the single way back and returns to the exact exercise and set. Only one workout can run at a time.
- **Depth rule.** Nothing is more than 1 push below a tab, and pushed screens have a top-bar back arrow. Pickers, Swap, the keypad, the finish summary and **Exercise detail (always)** open as sheets over the current screen.
- **No hamburger, no FAB outside Train, no swipe-only actions, no primary actions hidden in overflow menus.** Back closes a sheet or minimizes a workout. It never discards one; discarding needs an explicit action plus a confirm.
- **Vocabulary.** *Routine* = a saved workout template. *Starter plan* = a curated bundle of routines (e.g. Full Body A + B). *Workout* = one logged session. Set types use plain names: *Weight × reps*, *Reps only*, *Time + distance*, *Hold*.

## Screens

| Screen | Purpose | Key elements |
|---|---|---|
| **First-run setup** (one-time, skippable) | Give a newcomer a plan in under 30 s with no account | Q1 "Days per week?" (2/3/4 chips, auto-advance). Q2 "Where do you train?" (Full gym / Dumbbells / No equipment, auto-advance). kg/lb toggle (defaults from locale). Result card "Your plan: Full Body A/B, 3 days" → **Start using it**. "Skip, I'll log my own" text button. |
| **TRAIN** (home tab) | Answer "what do I do today?" | Hero **Up next** card: routine name, 5 exercise names, ~45 min, full-width **Start** in thumb zone. "Last workout: Mon · Full Body A" (a fact, not a streak). "Your routines" list, each with Start and an overflow (Rename, Delete). Secondary **Free workout**. "Browse starter plans" link. While a workout is active, the **Resume card** replaces the hero ("3 of 5 exercises · Resume / Discard") and routine Start buttons are hidden. |
| **Starter plans** (push from TRAIN) | Switch or add curated plans | 5 plans (Full Body 2x, Full Body 3x, Upper/Lower 4x, Dumbbell 3x, Bodyweight 3x), each with a "Who it's for" line and its days and exercises (expand inline). **Use this plan** adds its routines and sets Up next. |
| **Active workout** (focus mode) | Log sets with sweaty hands; guidance one tap away | Top bar: workout name, elapsed time, minimize chevron, **Finish**; overflow holds Discard. **Current exercise card** (expanded): name (tap → Exercise detail sheet), **How to** chip (→ same sheet at How-to) and **Can't do this?** chip (→ Swap sheet). Passive lines, at most two. **Target**: first time "Start light: a weight you could lift ~15 times, do 10"; after that "Last time 3×10 @ 20 kg → today 22.5 kg". **Load**, barbell only: "Per side: 20 + 1.25" and, before the first set of a heavy lift, "Warm-up (not logged): bar × 10 · 40 kg × 5". Set rows prefilled with today's target and typed per exercise. Weight × reps: kg × reps steppers (dumbbells labelled "per hand"). Reps only: reps stepper + optional "+ kg". Time + distance: time plus optional distance. Hold: ▶ → 3 s get-ready → countdown. Tapping a value opens the numeric keypad sheet. Logged rows show a check and a quiet **PR** chip when earned. Tapping a logged row edits it in place (steppers + Delete set). Pinned full-width button: **Log set 2 of 3**, then **Next exercise** after the last set, then **Finish** after the last set of the last exercise. Completed and remaining exercises appear as collapsed rows ("Row · 0/3 sets"); tap one to jump. **+ Add set**, **+ Add exercise**. Screen stays awake. |
| **Rest timer** (inline band directly above the pinned button) | Tell the user when to go again without blocking logging | Starts automatically on Log set (not for Time + distance). Large countdown, −15s / +15s / Skip, and a peek of the next set's targets. Log set stays visible; logging ends the rest. Defaults: big lifts 2:00, small lifts 1:30, bodyweight and holds 1:00. At 0:00: vibration (and/or sound per setting), accent color, "Go: Set 3 of 3". Shown in the ongoing notification and alerts when the screen is locked or the app is in the background. |
| **Swap sheet** ("Can't do this?") | Handle "machine taken / can't do this / skip it" | "Same muscles, different equipment". 2-3 alternatives filtered by the user's equipment, with thumbnails. Toggle: **Just today** (default) / Always in this routine. **Skip it today** text button at the bottom: the exercise is removed from this workout only and doesn't count as unlogged. |
| **Exercise picker sheet** | Add exercises to a Free workout or mid-workout | Search field focused on open. **Recent** (last 8) first. One chip row: Body area (Legs/Push/Pull/Core/Cardio). Rows show "last: 60 kg × 8". Multi-select **Add (n)**. No results: row 'Create "query"' that asks only for the set type (4 chips). Opens automatically when a Free workout starts. |
| **Finish summary** (sheet) | Close calmly, show what changed, make the next session easier | If sets are unlogged: banner at the top, "2 sets not logged" with **Keep going**. Duration, exercises, sets. **New best** rows in plain text. Per-exercise ▲/= vs last time. "Next time" target preview. Primary **Save workout**; secondary **Save as routine** (Free workout) or **Update routine** (if exercises changed). Back returns to the workout with nothing lost. |
| **EXERCISES** (tab) | Look up how-to and per-exercise progress | Search. One chip row: Body area (Legs/Push/Pull/Core/Cardio); equipment shown as an icon per row. Exercises you've done appear first, with last-done date and best set, then the rest A-Z. Curated library of about 70 exercises. Tap → Exercise detail sheet. |
| **Exercise detail** (full-height sheet, the same everywhere) | Single source of truth for one exercise, including form | **How-to block** at the top: one bundled static illustration, at most 3 numbered cues, 1 "Common mistake" line, plain-language muscle chips ("Front of thighs"), equipment needed. Then: current target with a one-line "why" ("You hit 3×10 last time"), best set, last 5 sessions with ▲/= and words. One inline row "Rest 2:00 · +2.5 kg · Bar 20 kg" (bar only for barbell), editable with steppers. With no history: "You haven't done this one yet". Custom exercises: "No how-to for your own exercises". Closes with X, swipe down or Back. |
| **HISTORY** (tab) | Show what was done | Sessions in reverse date order, grouped by week: name, date, duration, PR dot. Empty state with a button back to Train. |
| **Session detail** (push) | Review or fix a past workout | All exercises and sets, PR markers. Tap a set to edit it in place (PRs recomputed). Tap an exercise name → Exercise detail sheet. **Repeat this workout**. Overflow: Save as routine, Delete (undo snackbar). |
| **Settings** (gear) | The few preferences that matter, plus data safety | Units (kg/lb; history is converted, nothing is lost). Theme (System/Light/Dark). Default rest: Big lifts / Small lifts / Bodyweight & holds. Rest alert: Vibrate / Sound / Both. Keep screen on. **Reminders**: one row per plan with a due day, an on/off switch and a time (default 18:00); off by default; fires only on due days, at most once per due day, never once the plan is done that day; local notifications, no backend; in-order plans show "In-order plans have no set day, so there's nothing to remind". **Back up to file** / **Restore from file** (JSON via share sheet / file picker) with last backup date. Reset all data (typed confirm). "No account needed. Your phone's backup includes Gym Pal." |

## MVP features

| Feature | Why | Friction rule |
|---|---|---|
| Two-question setup → starter plan | A beginner's main blocker is not knowing what to do | Skippable, 2 auto-advancing questions plus units, no profile or body stats; can be changed later in Starter plans |
| 5 curated starter plans | Expert templates beat a blank builder for newcomers | No plan builder; users customize via Swap and Save/Update routine |
| Up next rotation + per-plan When | Removes the "what today?" decision | Order picks which routine; each plan's When (in order / set days / every few days) picks which day. A missed day never shows as "missed" (see parallel-plans.md) |
| Open on Train, crash-safe resume | Losing a half-logged workout is the worst failure in a local-only app | Every input is written immediately; a cold open with an active workout lands on the current set |
| Focus-mode player, 1-tap Log set | Suits sweaty hands and short attention; no misnavigation mid-set | Bottom nav hidden; Log set full width at the bottom, labelled with the set number. A second tap within 1 s is ignored. The pinned button becomes Next exercise, then Finish |
| Prefill with today's target | Most sets repeat or nudge up last time's numbers | A planned set needs only Log set; changing a value takes 1 stepper tap |
| Steppers + numeric keypad | Small fields and a full keyboard are the worst option mid-set | ≥56dp targets; per-exercise increment defaulting by equipment and unit (2.5 kg / 5 lb barbell, 1 kg / 5 lb dumbbell per hand, 5 s hold) |
| Four set types: Weight × reps / Reps only / Time + distance / Hold | Covers strength, bodyweight reps, cardio and holds with no empty fields | Type is fixed per exercise; Reps only offers optional "+ kg"; Hold has a 3 s get-ready and logs itself when finished |
| Auto rest timer | Pacing with no extra taps | Starts on log (0 taps); does not block Log set; ±15s and Skip; alerts with the screen locked; the ongoing workout notification (permission asked once, at the first Start or the first reminder turned on, with a plain reason; if denied, the timer still works in the app) |
| One-rule progression hint | Beginners need a concrete next target without theory | If all sets hit the top of the rep range (default 8–12): +1 increment; otherwise same weight, aim +1 rep. Hold: +5 s. Time + distance: same distance, a bit faster. One line, never a popup; the user overrides with steppers |
| First-time starting-weight hint | "What weight do I pick?" is a top beginner question | Shown only the first time an exercise is done; no PR on the first-ever log |
| Plates per side | "What do I load on the bar?" comes up on every barbell set | Passive line, 0 taps; bar 20 kg / 45 lb (editable per exercise); standard plates; the weight stepper never goes below the bar |
| Warm-up line | Starting cold at working weight is a beginner injury risk | Barbell lifts with working weight ≥ 2× bar only; not logged, not counted for PRs; hidden once the first set is logged |
| Inline how-to (illustration, 3 cues, 1 mistake) | Form uncertainty and safety | One tap from the set, inside the single Exercise detail sheet; bundled offline; no video |
| Can't do this? (Swap / Skip today) | "Machine is taken" is the most common mid-workout derail | Filtered by equipment; "Just today" is the default so the routine isn't changed by accident; Skip today = 2 taps |
| Undo + edit in place + delete set | Mis-taps happen | 5 s Undo snackbar after each log; tap any logged set to edit or delete it in place, mid-workout and in History; no confirm dialogs on logging |
| Free workout + Exercise picker with Recents + custom exercise | Regular lifters and off-plan days | Picker opens on start; Recents add in 2 taps; a custom exercise needs only name and set type |
| Save / Update routine from Finish | Routines come from real workouts, so no builder screen is needed | One button on the summary or in Session detail |
| Quiet PR detection | An honest, motivating signal | Inline chip plus a summary row; no sound, modal or confetti |
| Finish summary with "Next time" | Closes the loop and makes the next visit easier | One sheet, one primary button; the unlogged warning is inside it (no extra dialog); neutral copy when there are no PRs |
| Exercise detail: how-to + best + last 5 + target "why" | Answers "how do I do it?" and "am I improving?" in one place | Lists with arrows, no charts in v1; the same sheet from every entry point |
| History: sessions + session edit | Review and correct past workouts | Read-first; edits happen in place |
| Keep screen on during workouts | An auto-lock means an unlock on every set | On by default, only during an active workout |
| Local backup / restore | Auto Backup covers a new Android phone; a file covers moving elsewhere or opting out | Lives in Settings only and is never prompted; restore shows a summary ("214 sessions") before overwriting; Android Auto Backup on, with no server of our own |
| Unit switch | People change gyms or preferences | History converted for display, stored values unchanged, targets rounded to loadable weights |

## Later (v1.1+)
- Per-exercise progress chart; sticky note per exercise (seat or pin settings)
- Effort check (Easy / Good / Too hard) to refine progression; deload suggestion after stalls
- Full routine editor (reorder, sets and rep ranges); more starter plans
- Supersets / circuits with a round counter (v1: manual circuits via tap-to-jump)
- Warm-up set generator (logged warm-up sets) and a custom plate inventory
- Body weight log (one optional number)
- Optional RPE/RIR field (hidden by default); CSV export
- Home-screen widget "Up next · Start"; Wear OS logging and timer; Health Connect export
- Localization of cues

## Deliberately excluded
| Excluded | Reason |
|---|---|
| Social feed, sharing, friends, leaderboards | Distracting, needs a network and accounts, breaks the local-only brief |
| Streaks, badges, XP, achievements | Create guilt and noise; quiet PRs cover motivation |
| Push notifications from a server, and reminders on by default | Notification noise is an anti-goal; besides the ongoing workout timer, the only notification is the opt-in per-plan reminder (see Settings) |
| Accounts, login, our own cloud sync or backend | No backend to deploy; Android Auto Backup and the file backup cover data safety |
| Onboarding questionnaire beyond 2 questions | Delays the first logged set |
| AI coach / chatbot / generated programs | Needs a network, is unpredictable and adds another surface; one transparent rule is enough |
| Video library / streamed demos | Bloats the bundle, needs a network, is a rabbit hole mid-set |
| 1000+ exercise database | Choice overload; about 70 curated exercises plus custom ones covers the need |
| RPE scales, 1RM, tonnage and volume dashboards, stats tab | Jargon and clutter beginners don't act on |
| Plate calculator sheet | The passive per-side line covers the need with 0 taps |
| Missed/overdue states, catch-up backlogs, fixed weekday→routine mapping, calendar view | Create guilt; set days and every-few-days cover scheduling without them |
| Nutrition, calories, water, calorie-burn estimates | A different product; estimates are inaccurate |
| Body measurements, progress photos | Sensitive data and extra screens, not needed to train |
| Ads, upsells, paywalls in flows | The worst possible distraction |
| Music controls, wearable heart-rate pairing | The OS handles music; pairing adds friction (Health Connect may come later) |

## UI states the design must cover
**First run:** setup Q1, setup Q2, plan result card; skipped → TRAIN with Free workout as primary and "Pick a starter plan" as secondary.
**TRAIN:** Up next ready; just finished today ("Nice work today. Next up: Full Body A", Start still available); workout active (Resume card, routine Starts hidden); Starter plans screen.
**Active workout:**
- Weight × reps set ready (prefilled with target, "Log set 1 of 3")
- first-time exercise with starting-weight hint
- progression hint ("→ today 22.5 kg")
- barbell lift with plates-per-side line and warm-up line
- dumbbell row labelled "per hand"
- Reps only row (with optional "+ kg")
- set logged + Undo snackbar
- logged set open for in-place edit (with Delete set)
- PR chip on a row
- rest timer band running above Log set (countdown, ±15s, Skip, next-set peek)
- rest finished ("Go: Set 3 of 3")
- last set of an exercise logged → Next exercise
- last set of the workout logged → Finish
- Hold: get-ready 3-2-1 / running / complete
- Time + distance entry
- numeric keypad sheet open
- Exercise detail sheet open at How-to (mid-workout)
- Can't do this? sheet (Just today / Always / Skip it today)
- Exercise picker: Recents / search results / no results with 'Create "query"' (4 set-type chips)
- Free workout start (picker open over an empty workout)
- minimized: resume bar above the nav on EXERCISES and HISTORY
- resumed after the app was killed
- first Start: notification permission ask with plain reason
- lock-screen ongoing notification with rest countdown

**Confirm:** discard workout ("Delete this workout? This can't be undone").
**Summary:** with New best rows; without PRs (neutral copy); with unlogged-sets banner + Keep going; Save as routine vs Update routine variants.
**EXERCISES:** default list (done-first), filtered by a Body area chip, no results ("No match. Try a body area chip"); Exercise detail sheet with history, without history, custom exercise (no how-to), per-exercise settings row being edited.
**HISTORY:** empty state + Start; populated list; Session detail; set being edited in place; delete with undo snackbar.
**Settings:** backup success snackbar with date; restore invalid file error; restore confirm with summary; reset typed confirm; units switched (history shown converted).
**Every state in light and dark themes, and key workout states at 200% font scale.**

## Changes from draft
1. **How-to sheet merged into Exercise detail**, which is now always a full-height sheet. This fixes the 2-push depth violation from Session detail and removes a surface and its states.
2. **Rest timer no longer replaces Log set.** It is a band above it, and logging ends the rest (2 → 1 tap). It also alerts with the screen locked or the app in the background.
3. **Unlogged-sets dialog removed.** The warning lives in the summary with Keep going (3 → 2 taps).
4. **Pinned button ends as Finish** after the final set and shows "Log set n of N".
5. **Plates per side moved to v1** as a passive line; the calculator sheet is excluded.
6. **Warm-up line added** (passive, unlogged, heavy barbell lifts only); the generator stays in v1.1.
7. **Reps only set type added** for push-ups and pull-ups, with plain-language names for all 4 types.
8. **Swap became "Can't do this?" with Skip it today**, and **Delete set** was added to in-place editing.
9. **Set editing is in place everywhere**; the History edit sheet is gone.
10. **One Body area chip row** in both EXERCISES and the picker; the type and equipment chip rows are gone.
11. **Settings trimmed.** The global weight increment is cut, and sound + vibration are merged into one Rest alert row. Unit-switch behaviour is defined.
12. **Resume on TRAIN is one element** (card, not card + bar); routine Starts hide while a workout is active, and Up next follows the last completed routine.
13. **Free workout opens the picker** (4 → 3 taps). The Hold get-ready is 3 s, double-taps within 1 s are ignored, and the default rep range is 8–12 for saved routines.
14. **Android Auto Backup on.** "Local" means no backend to deploy, not that data must stay on the phone; Auto Backup is set up once and needs no server. Accessibility (200% text, no colour-only signals) added to the principles and states.

I didn't change: the scores table (it rates the original proposals), circuits (still v1.1, flagged as a gap against the brief's "circuits"), and locale decimal input on the keypad (not addressed).

Risks to know: keeping Log set visible during rest makes accidental double logs more likely; the 1 s tap guard plus Undo should cover it, but it needs a usability test. Plate math assumes standard plates and a 20 kg / 45 lb bar; gyms with other plate sets need the v1.1 custom inventory. Making Exercise detail a sheet even from the EXERCISES tab is a judgment call against the usual Android push pattern.

