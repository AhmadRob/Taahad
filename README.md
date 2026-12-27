<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/name-dark.svg">
  <img src="docs/images/name-light.svg" alt="تعاهَد" width="260">
</picture>

### Taahad: keep the Quran you memorized

A few minutes a day, only from what you know.

[Website](https://ahmadrob.github.io/Taahad/site/) ·
[Open the web app](https://ahmadrob.github.io/Taahad/) ·
[See it with sample progress](https://ahmadrob.github.io/Taahad/?demo=1&lang=en) ·
[Android (APK)](https://github.com/AhmadRob/Taahad/releases/latest/download/Taahad.apk) ·
[Privacy](https://ahmadrob.github.io/Taahad/privacy.html)

</div>

![Today, a question, the day complete, and my hifz](docs/images/main.png)

The two dots of ت stand apart in the morning. Every verse you revise brings them closer, and when today's revision is done they meet.

> «تعاهدوا القرآنَ؛ فوالذي نفسي بيده لَهو أشدُّ تفصِّيًا من الإبلِ في عُقُلِها.»
> Agreed upon: al-Bukhari (5033) and Muslim (791)

## What it does

**Daily revision.** Choose the surahs and juz you know. Taahad works out how likely you are to remember each verse today (with the FSRS memory model) and asks about the ones about to fade, weakest first. What you miss comes back tomorrow.

**My hifz.** Every page of your portion is a diamond in its memory colour: mastered, steady, or needing revision. One button starts with the weak ones.

**The Mushaf, with a memory lens.** The printed Madinah page, coloured verse by verse with your own memory. Pinch to enlarge, go to any surah and verse, search, bookmark, and follow a khatma as a chain of thirty juz.

![The reader and player, tafsir, a khatma, and new memorization](docs/images/reader.png)

**Recitation.** Eight reciters, repeat a verse or a stretch, change the speed. Pausing keeps your place.

**Meaning and tafsir, offline.** Al-Muyassar, As-Sa'di, Al-Mukhtasar and Ibn Kathir in Arabic; Saheeh International, Al-Mukhtasar and Ibn Kathir in English.

**New memorization.** Listen, read, then recite with the text hidden, three verses at a time.

**More practice.** Look-alike verses, a juz test like the one in the halaqa, listening, and a hands-free mode for walking or driving.

**Reminders and widgets.** Daily, before prayer, and Al-Kahf on Friday. Four Android widgets: today's two dots, the week as a chain, your pages, and a Ramadan timer.

**Yours alone.** No account, no ads, no analytics. Everything stays on your device, with a backup file whenever you want one.

## Light, dark, Mushaf paper and white

![The app in dark mode, on Mushaf paper, and in white](docs/images/themes.png)

## Arabic and English

![The app in English](docs/images/english.png)

## Run it

```bash
flutter pub get
flutter test
flutter run
```

Needs a recent stable Flutter (CI builds with the latest).

## How it is checked

Every push builds the web app and the APK, runs the tests, and takes a picture of every screen in each style. On an Android emulator, a second check waits for a real scheduled reminder and draws every widget at every size, and a robot uses the whole app from first launch to reset (`integration_test/journey_test.dart`), listing anything that breaks.

## Project structure

```
lib/
  main.dart, app.dart       entry, theme, language
  core/                     strings (ar/en), colours and type, day helper
  data/                     Quran text, Mushaf lines, tafsir, hadiths
  models/                   verse, question, portion, memory card, settings
  services/                 FSRS, question generator, recitation, reminders
  state/app_state.dart      all app data, saved on the device
  pages/                    the screens
  widgets/                  brand.dart (name, chain, pattern), ask.dart
                            (dialogs, messages, choices), shared pieces
android/.../BrandWidgets.kt the home-screen widgets
tool/                       data builders, screenshots, emulator checks
```

## Sources

- Quran text, page data and the Uthmanic Hafs font: King Fahd Glorious Quran Printing Complex.
- Page fonts: [Quranic Universal Library](https://qul.tarteel.ai). Tafsir texts: [tafsir_api](https://github.com/spa5k/tafsir_api). Al-Mukhtasar in Arabic (v1.0.0) and Saheeh International (v1.1.2): [QuranEnc.com](https://quranenc.com), unchanged.
- Recitation: [EveryAyah](https://everyayah.com).
- Hadiths and their gradings are listed in `lib/data/hadiths.dart`; their explanations are from [HadeethEnc.com](https://hadeethenc.com), unchanged.
- Interface font: IBM Plex Sans Arabic (SIL Open Font License).

## Before the Play Store

- The release key signs every build from the repository's encrypted Secrets; never put it in the code. App ID: `com.ahmadrob.taahad`.
- Store listing text: `docs/store-listing.md`.
