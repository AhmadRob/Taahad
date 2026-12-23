# Taahad · تعاهد

Taahad helps you revise the parts of the Quran you have memorized, a few minutes every day.

You choose your portion (by surah or by juz). The app then asks short questions from that portion only, and uses a simple spaced-repetition schedule: verses you get wrong come back sooner, verses you know well come back less often.

## Features (v1.2)

- **Your portion** — pick memorized surahs and/or juz, with shortcuts for Juz Amma, Juz Tabarak and the whole Quran.
- **Six question types** — next verse, previous verse, which surah, complete the verse, how a Mushaf page begins, and how it ends.
- **FSRS memory engine** — estimates the chance you still remember each verse today and schedules revision just before it fades. Weakest verses come first.
- **Memory map** — your portion as Mushaf pages, coloured by memory strength, with estimated retention per juz. Tap a page to revise it.
- **Look-alike trainer (mutashabihat)** — finds verses that read almost the same anywhere in the Quran, highlights the words that differ, and drills them.
- **Recitation** — listen to the correct verse after each answer (Mishary Alafasy, streamed).
- **Progress** — day streak, accuracy, mastered verses, last 7 days, per-surah stats, weak verses.
- **Three styles** — Teal, Mushaf paper and White, each with light and dark mode, built from one set of design tokens (`lib/core/theme.dart`). Floating navigation bar.
- **Mushaf text** — Quran text, page numbers and the Uthmanic Hafs font from the King Fahd Glorious Quran Printing Complex (bundled, works offline).
- **Friday** — a Friday-only Al-Kahf card and reader (with full-surah recitation) and an optional Friday reminder.
- **Reminders with authentic hadiths** — the daily reminder rotates seven hadiths from Bukhari and Muslim; the Friday reminder uses the Al-Kahf hadith graded sahih by al-Albani (`lib/data/hadiths.dart` lists every source).
- **Arabic and English**, RTL, adjustable Quran font size. No account; all data stays on the device.

Live web version: https://ahmadrob.github.io/Taahad/ · demo with sample progress: https://ahmadrob.github.io/Taahad/?demo=1&lang=en · privacy policy: https://ahmadrob.github.io/Taahad/privacy.html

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

- Add a release signing config (upload key). App ID is `com.ahmadrob.taahad`.
- Store listing text: see `docs/store-listing.md`.
