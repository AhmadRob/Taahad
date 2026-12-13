# Taahad · تعاهد

Taahad helps you revise the parts of the Quran you have memorized, a few minutes every day.

You choose your portion (by surah or by juz). The app then asks short questions from that portion only, and uses a simple spaced-repetition schedule: verses you get wrong come back sooner, verses you know well come back less often.

## Features (v1.0)

- **Your portion** — pick memorized surahs and/or juz, with shortcuts for Juz Amma, Juz Tabarak and the whole Quran.
- **Four question types**
  - What comes next? (الآية التالية)
  - What comes before? (الآية السابقة)
  - Which surah is this from? (من أي سورة)
  - Complete the verse (أكمل الآية)
- **Daily revision** — due verses first, then new ones (Leitner boxes: 1, 3, 7, 14, 30 days).
- **Progress** — day streak, accuracy, mastered verses, last 7 days, accuracy per surah, and a list of weak verses to review.
- **Daily reminder** — a local notification at the time you choose (Android and iOS).
- **Arabic and English interface**, right-to-left layout, light and dark mode, adjustable Quran font size.
- Works offline after the first launch. No account; all data stays on the device.

## Run it

```bash
flutter pub get
flutter test
flutter run
```

Requires Flutter 3.24 or newer.

## Project structure

```
lib/
  main.dart                 app entry, theme, language
  core/                     strings (ar/en), theme, day helper
  data/quran_source.dart    the only file that calls the `quran` package
  models/                   verse, question, portion, revision card, settings
  services/                 question generator, Leitner schedule, reminders
  state/app_state.dart      all app data, saved with shared_preferences
  pages/                    onboarding, home, quiz, results, progress, settings
  widgets/                  shared UI pieces and the portion picker
test/core_test.dart         schedule, portion, generator and strings tests
```

## Before publishing

- Change the Android `applicationId` / `namespace` (currently `com.example.quran_demo_app`) and the iOS bundle id.
- Add a release signing config and an app icon.
- Bundle the Amiri and IBM Plex Sans Arabic fonts as assets if the app must look right offline on first launch (google_fonts downloads them once).
