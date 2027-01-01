# Gym Pal

A calm gym log for your phone: pick a routine, tap to log each set, see what to lift next. No account, no server, and it works offline.

Android only so far. The iPhone project in `app/ios` has never been built.

## Run it

You need Flutter 3.50.3, a JDK (17 or newer) and the Android SDK (platform 37.0, build-tools 36.0.0, NDK 28.2.13676358).

```sh
cd app
flutter pub get
flutter run -d chrome   # a quick look; the browser preview saves nothing
```

Before a commit:

```sh
dart format lib test
flutter analyze
flutter test
```

## Where things are

| Folder | Holds |
|---|---|
| `app/lib/data` | The saved data, the exercise library and everything that changes them |
| `app/lib/logic` | The rules: targets, schedules, units, the routine builder |
| `app/lib/platform` | The phone: notifications and backup files |
| `app/lib/screens`, `app/lib/ui` | The screens, and the parts they share |
| `app/tool/form_art` | How the exercise drawings are made (`STYLE.md`) |
| `docs` | The design history, and the list for testing on a phone (`phone-test.md`). Where a design document and the app differ, the app is right |

In the code and the saved file, a *plan* is what the app calls a routine, and a *routine* is what it calls a workout.

Everything a person logs is in one file, `gympal.json`, in the app's private folder on the phone. A backup is a copy of it. Any version must be able to read the files of earlier ones: `test/saved_format_test.dart` checks this, and each release adds a sample to `test/saved_files`.

## Release

1. In `app/pubspec.yaml`, raise the version **and** the build number after the `+`.
2. Push a tag with that version: `git tag v1.0.0-rc.1 && git push origin v1.0.0-rc.1`. Or publish a release with that new tag on the GitHub website.
3. GitHub tests the app, builds the APK and attaches it to the release.

GitHub signs with the key in the repository secret `DEBUG_KEYSTORE_BASE64` (the keystore file as base64). It is a debug key, not meant for an app store. Keep a copy of it outside the repository: without that key, no update installs over the app people have.

## Install without losing workouts

Back up first (Settings → Back up to file). Then open the APK on the phone, or run `adb install -r <file>`.

- Never use `flutter install` or `flutter run` on a phone with real workouts. They can remove the app first, and its data with it.
- Never build with `--split-per-abi`. It changes the build numbers, and later updates are refused.

## Licence

Copyright 2026 Ahmed Elbashaar. Licensed under the [Apache License 2.0](LICENSE).

The Barlow fonts in `app/assets/fonts` have their own licence, the [SIL Open Font License](app/assets/fonts/OFL.txt).
