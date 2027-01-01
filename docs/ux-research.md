# Gym Pal design brief (from the research)

> **Status:** research that fed the design, not the plan. [feature-plan.md](feature-plan.md) says what the app does. It has no onboarding or setup, whatever point 7 says.

These are interaction patterns only. Do not copy any app's visual identity.

## Adopt (strongest evidence)

1. **Prefilled set rows.** Each row starts with last session's numbers, or the plan target on a first run. "Log set" saves the next unfinished row exactly as shown in one tap. Steppers are only for changes. *Focus mode.* StrongLifts https://stronglifts.com/app/ ; Hevy https://www.hevyapp.com/compare/strong/
2. **"Last: 60 x 8" caption** in muted text inside each row. Use a caption, not an extra column. *Set rows.* https://www.hevyapp.com/features/track-workouts/ ; https://uxdesign.cc/wodify-why-are-we-using-half-this-app-d7100e071b4b
3. **Rest timer starts by itself** when a set is logged. The band shows −15 / time left / +15 / Skip, with a default per exercise. Logging the next set resets it. *Rest band.* https://www.hevyapp.com/features/workout-rest-timer/
4. **Rest keeps running in the background.** Show an ongoing notification with the exercise, a countdown and "Skip rest". A separately scheduled alarm fires at zero, because the notification countdown only displays time. On Android 16+ ask for Live Update promotion. *Notification and lock screen.* https://developer.android.com/develop/ui/views/notifications/live-update ; https://www.producthunt.com/posts/strong-2
5. **Thumb-friendly layout.** Pinned full-width "Log set" at least 56dp tall. Stepper targets at least 48dp with 8dp gaps. Exercise and rows sit mid-screen. End and overflow sit in the top corners. One large number per state, with equal-width digits. *Focus mode.* https://support.google.com/accessibility/android/answer/7101858 ; https://smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users ; https://developer.android.com/design/ui/wear/guides/styles/typography/apply
6. **Swap an exercise at any time.** Tap the exercise, then Swap, to open a sheet of same-muscle alternatives. It defaults to "today only", with "Always use in my plan" as a second choice. Sets already logged stay under the original exercise. Add exercise uses the same sheet. *Focus mode.* https://support.stronglifts.com/article/128-replace-exercises
7. **Setup ends in a concrete plan.** The result screen shows the plan and a "Start first workout" button. After that, the Train tab shows one "Next workout" card. Units, bar weight and reminders wait until later. *Setup, Train.* https://www.revenuecat.com/blog/growth/why-your-onboarding-experience-might-be-too-short ; https://puregym.com/blog/how-to-overcome-gymtimidation
8. **Starter plans.** Full-body A/B rotation, 2–3 days a week, mostly multi-joint lifts, 2–3 sets of 8–12 reps. Starting weights are light (empty bar), with the hint "Not sure? Start light." *Plan content.* https://pubmed.ncbi.nlm.nih.gov/19204579/ ; https://stronglifts.com/stronglifts-5x5/workout-program/
9. **Automatic progression the user can override.** All reps hit: add one increment. Reps missed: keep the weight. Three misses in a row: drop 10%. Accessories add reps first, then weight. *Prefill logic.* https://support.stronglifts.com/article/22-increments ; https://www.strengthlog.com/increase-reps-or-weight/
10. **PR at the moment it happens.** A medal on the row, a short banner that does not block anything, then the PR again in the summary and History. Warm-ups never count. *Set row, summary, History.* https://help.hevyapp.com/hc/en-us/articles/35649367857175
11. **Finish summary on one sheet.** Duration, sets, volume, PRs, a "Next time: Squat 42.5 kg" line, "2 of 3 this week", and one Done button. *Summary.* https://www.hevyapp.com/?p=10757
12. **Weekly consistency that forgives.** No daily streak and no reset to zero. The next workout is simply the next one in the rotation, with no calendar slots to miss. *Train, History.* https://pmc.ncbi.nlm.nih.gov/articles/PMC3505409/ ; https://thedecisionlab.com/insights/consumer-insights/streak-creep-the-perils-of-too-much-gamification
13. **How-to sheet as short steps.** Setup line, 3–5 numbered steps, 1–2 cues, common mistakes, then media collapsed and never autoplayed. Focus mode shows one cue line under the exercise name. *Exercise sheet.* https://ideas.repec.org/a/eee/jbrese/v197y2025ics014829632500284x.html
14. **Never lose data.** Save each set the moment it is logged. Restore a workout after the app is killed. Turn on Android Auto Backup and keep the database out of cache folders. Offer manual export and import. Keep the screen awake only during a workout. https://developer.android.com/identity/data/autobackup ; https://developer.android.com/develop/background-work/background-tasks/awake/screen-on

## Avoid

- Losing workout data. This is the worst failure in reviews, and a local-only app has no server copy to fall back on. https://justuseapp.com/en/app/1059245195/fitnotes-workout-tracker/reviews
- A rest timer that goes silent when the phone is locked, or an alert at full volume. Vibrate first and follow the user's volume. https://apps.apple.com/il/app/id1458862350
- Completed rows that react to stray taps. https://apps.apple.com/us/app/setgraph-workout-tracker/id1209781676
- Clutter, a 4th tab, or icon-only or cut-off labels. https://material.io/components/bottom-navigation
- Long questionnaires, or asking for notification permission at launch. https://documentation.onesignal.com/docs/en/prompt-for-push-permissions
- Streak resets, guilt copy, leaderboards or badge walls. https://eprints.lancs.ac.uk/236648/1/manuscript.pdf
- Heavy starting weights, jumps that are too big, or a required RPE on every set. https://barbell-logic.com/novice-linear-progression/ ; https://www.ncbi.nlm.nih.gov/pmc/articles/PMC5712461/
- Prompts or interstitials after the finish. https://apps.apple.com/us/app/boostcamp-gym-workout-fitness/id1529354455
- PRs that are wrong or shown at the wrong time. https://apps.apple.com/za/app/id1458862350
- A pure black dark theme, or forcing one theme on everyone. Follow the system setting and use #121212 surfaces. https://m2.material.io/design/color/dark-theme

## Changes to our current plan

1. **Add** the ongoing workout notification and the alarm at zero. The plan only has the in-app band.
2. **Add** Swap / Add exercise to the exercise overflow in focus mode, as a sheet.
3. **Add** the "Last" caption to set rows. Lock completed rows so only a deliberate tap on the set edits them.
4. **Define** the 2 setup questions as experience and days per week, then show a plan result screen with "Start first workout". Add the progression rules above.
5. **Extend** the finish summary with the "Next time" weights and this week's count. No sharing, no prompts.
6. **Add** a save after every set and a "Resume workout" card on Train. Put export and import under an overflow menu on Train, not in a new tab.
7. **Ask** for notification permission the first time the rest timer runs, with a one-line explainer first.
8. Navigation, sheets and the full-screen focus mode: **none**. The evidence supports the plan as is. Hide the bottom bar in focus mode.
9. Optional later: a skippable "Too easy / About right / Too hard" check at the end of each exercise (medium evidence).

---
I did not run new searches. This synthesizes the research JSON I was given, and the URLs come from it. One citation is to Adapty's onboarding report, which the researcher saw only in a search summary, and some sources are vendor pages (Hevy's own comparison) or app-store anecdotes. Three items go beyond the sources: locking completed rows behind a deliberate tap, the "Resume workout" card, and export living under the Train overflow menu.
