/// Authenticated hadiths used in reminders and on the home screen.
///
/// Only narrations from Sahih al-Bukhari and Sahih Muslim, plus the Friday
/// Al-Kahf hadith graded sahih by al-Albani. Arabic wording and references
/// were checked against dorar.net (Mawsu'a Hadithiyya) and sunnah.com.
class Hadith {
  final String ar;
  final String en;
  final String sourceAr;
  final String sourceEn;

  const Hadith({
    required this.ar,
    required this.en,
    required this.sourceAr,
    required this.sourceEn,
  });
}

class Hadiths {
  Hadiths._();

  /// The Friday reminder.
  static const kahf = Hadith(
    ar: 'مَن قرأ سورةَ الكهفِ في يومِ الجمعةِ، أضاء له من النورِ ما بين الجمعتين.',
    en: 'Whoever reads Surat al-Kahf on Friday, a light will shine for him between the two Fridays.',
    sourceAr: 'رواه الحاكم والبيهقي، وصححه الألباني في صحيح الجامع (6470)',
    sourceEn: 'Al-Hakim and al-Bayhaqi; graded sahih by al-Albani, Sahih al-Jami\' 6470',
  );

  /// Rotating reminders about keeping and reciting the Quran.
  static const daily = <Hadith>[
    Hadith(
      ar: 'تعاهدوا القرآنَ؛ فوالذي نفسي بيده لَهو أشدُّ تفصِّيًا من الإبلِ في عُقُلِها.',
      en: 'Keep revising the Quran, for by Him in whose hand my soul is, it slips away faster than camels from their tethers.',
      sourceAr: 'متفق عليه: البخاري (5033)، ومسلم (791)',
      sourceEn: 'Bukhari 5033, Muslim 791',
    ),
    Hadith(
      ar: 'إنما مَثَلُ صاحبِ القرآنِ كمَثَلِ صاحبِ الإبلِ المُعَقَّلةِ؛ إن عاهَدَ عليها أمسكها، وإن أطلقها ذهبت.',
      en: 'The one who knows the Quran is like the owner of tethered camels: if he keeps watch over them he holds them, and if he lets them loose they go.',
      sourceAr: 'متفق عليه: البخاري (5031)، ومسلم (789)',
      sourceEn: 'Bukhari 5031, Muslim 789',
    ),
    Hadith(
      ar: 'خيرُكم مَن تعلَّم القرآنَ وعلَّمه.',
      en: 'The best of you are those who learn the Quran and teach it.',
      sourceAr: 'رواه البخاري (5027)',
      sourceEn: 'Bukhari 5027',
    ),
    Hadith(
      ar: 'الماهرُ بالقرآنِ مع السَّفَرةِ الكرامِ البَرَرةِ، والذي يقرأ القرآنَ ويتتعتعُ فيه وهو عليه شاقٌّ له أجران.',
      en: 'The one skilled in the Quran is with the noble, righteous scribes; and the one who recites it and stumbles, finding it hard, has two rewards.',
      sourceAr: 'متفق عليه: البخاري (4937)، ومسلم (798) واللفظ له',
      sourceEn: 'Bukhari 4937, Muslim 798',
    ),
    Hadith(
      ar: 'اقرؤوا القرآنَ؛ فإنه يأتي يومَ القيامةِ شفيعًا لأصحابه.',
      en: 'Recite the Quran, for it will come on the Day of Resurrection as an intercessor for its companions.',
      sourceAr: 'رواه مسلم (804)',
      sourceEn: 'Muslim 804',
    ),
    Hadith(
      ar: 'استذكِروا القرآنَ؛ فإنه أشدُّ تفصِّيًا من صدورِ الرجالِ من النَّعَم.',
      en: 'Keep reviewing the Quran, for it escapes from men\'s hearts faster than camels do.',
      sourceAr: 'متفق عليه: البخاري (5032)، ومسلم (790)',
      sourceEn: 'Bukhari 5032, Muslim 790',
    ),
    Hadith(
      ar: 'أحبُّ الأعمالِ إلى اللهِ تعالى أدومُها وإن قلَّ.',
      en: 'The deeds most loved by Allah are those done regularly, even if small.',
      sourceAr: 'متفق عليه: البخاري (6465)، ومسلم (783)',
      sourceEn: 'Bukhari 6465, Muslim 783',
    ),
  ];

  /// One hadith per day, stable for the whole day.
  static Hadith forDay(int dayNumber) => daily[dayNumber % daily.length];
}
