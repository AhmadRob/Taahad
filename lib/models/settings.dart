import 'package:flutter/material.dart';

import 'question.dart';

class AppSettings {
  final String lang; // 'ar' or 'en'
  final ThemeMode themeMode;
  final double quranFontScale;
  final int sessionLength;
  final Set<QuestionType> questionTypes;
  final bool reminderOn;
  final int reminderHour;
  final int reminderMinute;

  const AppSettings({
    this.lang = 'ar',
    this.themeMode = ThemeMode.system,
    this.quranFontScale = 1.0,
    this.sessionLength = 10,
    this.questionTypes = const {
      QuestionType.nextVerse,
      QuestionType.previousVerse,
      QuestionType.whichSurah,
      QuestionType.completeVerse,
      QuestionType.pageStart,
      QuestionType.pageEnd,
    },
    this.reminderOn = false,
    this.reminderHour = 20,
    this.reminderMinute = 0,
  });

  AppSettings copyWith({
    String? lang,
    ThemeMode? themeMode,
    double? quranFontScale,
    int? sessionLength,
    Set<QuestionType>? questionTypes,
    bool? reminderOn,
    int? reminderHour,
    int? reminderMinute,
  }) =>
      AppSettings(
        lang: lang ?? this.lang,
        themeMode: themeMode ?? this.themeMode,
        quranFontScale: quranFontScale ?? this.quranFontScale,
        sessionLength: sessionLength ?? this.sessionLength,
        questionTypes: questionTypes ?? this.questionTypes,
        reminderOn: reminderOn ?? this.reminderOn,
        reminderHour: reminderHour ?? this.reminderHour,
        reminderMinute: reminderMinute ?? this.reminderMinute,
      );

  Map<String, dynamic> toJson() => {
        'lang': lang,
        'theme': themeMode.index,
        'font': quranFontScale,
        'len': sessionLength,
        'types': questionTypes.map((t) => t.name).toList(),
        'rem': reminderOn,
        'rh': reminderHour,
        'rm': reminderMinute,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    const d = AppSettings();
    final types = (j['types'] as List?)
        ?.map((n) => QuestionType.values.where((t) => t.name == n))
        .expand((e) => e)
        .toSet();
    return AppSettings(
      lang: j['lang'] as String? ?? d.lang,
      themeMode: ThemeMode.values[(j['theme'] as int?) ?? d.themeMode.index],
      quranFontScale: (j['font'] as num?)?.toDouble() ?? d.quranFontScale,
      sessionLength: j['len'] as int? ?? d.sessionLength,
      questionTypes:
          (types == null || types.isEmpty) ? d.questionTypes : types,
      reminderOn: j['rem'] as bool? ?? d.reminderOn,
      reminderHour: j['rh'] as int? ?? d.reminderHour,
      reminderMinute: j['rm'] as int? ?? d.reminderMinute,
    );
  }
}
