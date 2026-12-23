import '../data/hadiths.dart';
import '../data/quran_source.dart';
import 'theme.dart';
import '../models/portion.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';

/// All interface text, Arabic first, with English.
class Strings {
  Strings(this.lang);
  final String lang;

  bool get isAr => lang == 'ar';
  String _p(String ar, String en) => isAr ? ar : en;

  // ---- numbers & counting -------------------------------------------------

  static const _arDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

  /// Number in the interface's digits.
  String number(int n) => isAr
      ? '$n'.split('').map((c) {
          final d = int.tryParse(c);
          return d == null ? c : _arDigits[d];
        }).join()
      : '$n';

  String percent(double ratio) {
    final v = (ratio * 100).round();
    return isAr ? '${number(v)}٪' : '$v%';
  }

  /// Arabic noun agreement: one, two, 3–10, 11+.
  String _ar(int n, String one, String two, String few, String many) {
    if (n == 1) return one;
    if (n == 2) return two;
    if (n >= 3 && n <= 10) return '${number(n)} $few';
    return '${number(n)} $many';
  }

  String _en(int n, String one, String many) => n == 1 ? '1 $one' : '$n $many';

  String _verses(int n) => isAr
      ? (n == 0 ? 'لا آيات' : _ar(n, 'آية واحدة', 'آيتان', 'آيات', 'آية'))
      : _en(n, 'verse', 'verses');

  // ---- Quran names ----------------------------------------------------------

  String surahName(int s) =>
      isAr ? QuranSource.surahNameArabic(s) : QuranSource.surahNameLatin(s);

  String verseRef(VerseRef v) {
    final p = QuranSource.page(v.surah, v.ayah);
    return isAr
        ? '${surahName(v.surah)} · الآية ${number(v.ayah)} · ص ${number(p)}'
        : '${surahName(v.surah)} · ${v.ayah} · p. $p';
  }

  String pageLabel(int p) => isAr ? 'الصفحة ${number(p)}' : 'Page $p';

  String juzName(int j) => isAr ? 'الجزء ${number(j)}' : 'Juz ${number(j)}';

  String juzStart(int j) {
    final ranges = QuranSource.juzRanges(j);
    final first = ranges.keys.reduce((a, b) => a < b ? a : b);
    final ayah = ranges[first]![0];
    return isAr
        ? 'يبدأ من ${surahName(first)} ${number(ayah)}'
        : 'Starts at ${surahName(first)} $ayah';
  }

  String portionSummary(Portion p) {
    if (p.isEmpty) return _p('لم تختر شيئًا بعد', 'Nothing chosen yet');
    final parts = <String>[];
    if (p.surahs.isNotEmpty) {
      final n = p.surahs.length;
      parts.add(isAr
          ? _ar(n, 'سورة واحدة', 'سورتان', 'سور', 'سورة')
          : _en(n, 'surah', 'surahs'));
    }
    if (p.juz.isNotEmpty) {
      final n = p.juz.length;
      parts.add(isAr
          ? _ar(n, 'جزء واحد', 'جزآن', 'أجزاء', 'جزءًا')
          : _en(n, 'juz', 'juz'));
    }
    return parts.join(' · ');
  }

  String weekdayShort(DateTime d) {
    const ar = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (isAr ? ar : en)[d.weekday - 1];
  }

  // ---- general ----------------------------------------------------------------

  String get appName => _p('تعاهد', 'Taahad');
  String get tagline => _p('راجع ما حفظت من القرآن، كل يوم، بأسئلة قصيرة.',
      'Revise the Quran you have memorized, a little every day.');
  String get greeting => _p('السلام عليكم', 'Assalamu alaikum');
  String get navHome => _p('الرئيسية', 'Home');
  String get navProgress => _p('التقدّم', 'Progress');
  String get navSettings => _p('الإعدادات', 'Settings');
  String get save => _p('حفظ', 'Save');
  String get cancel => _p('إلغاء', 'Cancel');
  String get edit => _p('تعديل', 'Edit');
  String get clear => _p('مسح الكل', 'Clear');
  String get done => _p('تم', 'Done');
  String get next => _p('التالي', 'Next');
  String get version => _p('الإصدار', 'Version');

  // ---- onboarding -------------------------------------------------------------

  String get getStarted => _p('ابدأ', 'Get started');
  String get startRevising => _p('ابدأ المراجعة', 'Start revising');
  String get featurePortion =>
      _p('اختر ما حفظته بالسورة أو بالجزء', 'Choose what you memorized, by surah or juz');
  String get featureQuiz => _p('أسئلة: الآية التالية والسابقة، السورة، وإكمال الآية',
      'Questions: next and previous verse, surah, and completing the verse');
  String get featureSchedule => _p('ما تخطئ فيه يعود إليك أسرع',
      'Verses you miss come back sooner');
  String get featureProgress =>
      _p('تابع تقدّمك وسلسلة أيامك', 'Track your progress and daily streak');
  String get whatMemorized => _p('ماذا حفظت؟', 'What have you memorized?');
  String get whatMemorizedHint => _p(
      'ستأتي الأسئلة مما تختاره فقط، ويمكنك تغييره لاحقًا.',
      'Questions will come only from what you choose. You can change it later.');

  // ---- portion picker ---------------------------------------------------------

  String get yourPortion => _p('محفوظك', 'Your portion');
  String get bySurah => _p('السور', 'Surahs');
  String get byJuz => _p('الأجزاء', 'Juz');
  String get juzAmma => _p('جزء عمّ', 'Juz Amma');
  String get juzTabarak => _p('جزء تبارك', 'Juz Tabarak');
  String get wholeQuran => _p('القرآن كاملًا', 'Whole Quran');
  String get searchSurah => _p('ابحث عن سورة', 'Search surahs');
  String get pickSomething =>
      _p('اختر سورة أو جزءًا واحدًا على الأقل', 'Choose at least one surah or juz');
  String versesSelected(int n) =>
      isAr ? 'المختار: ${_verses(n)}' : '${_verses(n)} selected';
  String verseCountLabel(int n) => _verses(n);

  // ---- home ---------------------------------------------------------------------

  String get todaysRevision => _p('مراجعة اليوم', "Today's revision");
  String dueVerses(int n) =>
      isAr ? '${_verses(n)} للمراجعة' : '${_verses(n)} due';
  String get allCaughtUp => _p('لا مراجعات مستحقة', 'All caught up');
  String newVerses(int n) => isAr
      ? '${_verses(n)} لم تُراجع بعد'
      : '${_verses(n)} not practised yet';
  String get portionFullySeen =>
      _p('راجعت كل محفوظك مرة على الأقل', 'You have practised your whole portion');
  String get startSession => _p('ابدأ الجلسة', 'Start session');
  String get nothingToQuiz => _p('لا توجد أسئلة متاحة. اختر محفوظك أولًا.',
      'No questions available. Choose your portion first.');
  String get dayStreak => _p('أيام متتالية', 'Day streak');
  String get accuracy => _p('الدقّة', 'Accuracy');
  String get mastered => _p('آيات متقنة', 'Mastered');
  String get reviewMistakes => _p('راجع أخطاءك', 'Review your mistakes');
  String weakVersesCount(int n) =>
      isAr ? '${_verses(n)} تحتاج إلى مراجعة' : '${_verses(n)} need work';

  // ---- quiz -------------------------------------------------------------------

  String questionTitle(QuestionType type) => switch (type) {
        QuestionType.nextVerse => _p('ما الآية التالية؟', 'What comes next?'),
        QuestionType.previousVerse =>
          _p('ما الآية السابقة؟', 'What comes before?'),
        QuestionType.whichSurah =>
          _p('من أي سورة هذه الآية؟', 'Which surah is this from?'),
        QuestionType.completeVerse => _p('أكمل الآية', 'Complete the verse'),
        QuestionType.pageStart =>
          _p('بمَ تبدأ هذه الصفحة؟', 'How does this page begin?'),
        QuestionType.pageEnd =>
          _p('بمَ تنتهي هذه الصفحة؟', 'How does this page end?'),
        QuestionType.similarComplete =>
          _p('أكمل الآية، واحذر المتشابه', 'Complete it — watch the look-alike'),
        QuestionType.similarSurah =>
          _p('لهذه الآية شبيهة، فمن أي سورة هي؟',
              'This verse has a look-alike. Which surah is it?'),
      };
  String get listen => _p('استمع', 'Listen');
  String get stopAudio => _p('إيقاف', 'Stop');
  String lookAlikeLine(VerseRef v) => isAr
      ? 'الشبيهة: ${verseRef(v)}'
      : 'Look-alike: ${verseRef(v)}';
  String get wellDone => _p('أحسنت', 'Well done');
  String get notQuite => _p('الإجابة الصحيحة مظلّلة', 'The right answer is marked');
  String get seeResults => _p('عرض النتيجة', 'See results');
  String get leaveSessionTitle => _p('إنهاء الجلسة؟', 'Leave the session?');
  String get leaveSessionBody => _p('إجاباتك حتى الآن محفوظة.',
      'Your answers so far are saved.');
  String get keepGoing => _p('متابعة', 'Keep going');
  String get leave => _p('إنهاء', 'Leave');

  // ---- results ----------------------------------------------------------------

  String resultHeadline(double r) {
    if (r >= 0.9) return _p('ما شاء الله!', 'Excellent!');
    if (r >= 0.7) return _p('أحسنت', 'Well done');
    if (r >= 0.4) return _p('جيد، واصل', 'Good — keep going');
    return _p('راجع وحاول مرة أخرى', 'Review and try again');
  }

  String scoreLine(int correct, int total) => isAr
      ? '${number(correct)} من ${number(total)} إجابات صحيحة'
      : '$correct of $total correct';
  String get yourMistakes => _p('أخطاؤك', 'Your mistakes');
  String get retryMistakes => _p('أعد أسئلة الأخطاء', 'Retry mistakes');

  // ---- progress ---------------------------------------------------------------

  String get answered => _p('إجابات', 'Answered');
  String get mastery => _p('الإتقان', 'Mastery');
  String masteredOf(int m, int n) => isAr
      ? '${number(m)} من ${_verses(n)} متقنة'
      : '$m of ${_verses(n)} mastered';
  String get masteryHint => _p(
      'تُعدّ الآية متقنة بعد عدة إجابات صحيحة متتالية في أيام مختلفة.',
      'A verse counts as mastered after several right answers on different days.');
  String get last7Days => _p('آخر ٧ أيام', 'Last 7 days');
  String get weakVerses => _p('آيات تحتاج مراجعة', 'Verses that need work');
  String get bySurahTitle => _p('حسب السورة', 'By surah');
  String get notStarted => _p('لم تبدأ', 'Not started');
  String seenOf(int seen, int n) => isAr
      ? 'روجعت ${number(seen)} من ${_verses(n)}'
      : '$seen of ${_verses(n)} practised';

  // ---- memory map -------------------------------------------------------------

  String get navMap => _p('الخريطة', 'Map');
  String get memoryMap => _p('خريطة الحفظ', 'Memory map');
  String get memoryMapHint => _p(
      'كل مربع صفحة من المصحف. اللون يبيّن قوة حفظك لها اليوم، ويبهت إذا طالت المدة دون مراجعة.',
      'Each square is a Mushaf page. Its colour shows how well you remember it today, and fades as time passes without revision.');
  String get retentionLabel => _p('الثبات المتوقّع', 'Estimated retention');
  String get retentionShort => _p('الثبات', 'Retention');
  String get retentionHint => _p(
      'احتمال أن تتذكر آيات محفوظك اليوم، محسوبًا من تاريخ إجاباتك.',
      'The chance you recall your portion today, estimated from your answer history.');
  String get legendStrong => _p('قوي', 'Strong');
  String get legendFading => _p('يبهت', 'Fading');
  String get legendWeak => _p('ضعيف', 'Weak');
  String get legendNew => _p('لم يُراجع', 'Not practised');
  String get revisePage => _p('راجع هذه الصفحة', 'Revise this page');
  String get reviseJuz => _p('راجع هذا الجزء', 'Revise this juz');
  String pagesCount(int n) => isAr
      ? _ar(n, 'صفحة واحدة', 'صفحتان', 'صفحات', 'صفحة')
      : _en(n, 'page', 'pages');
  String get weakestFirst => _p('الأضعف أولًا', 'Weakest first');

  // ---- similar verses -----------------------------------------------------------

  String get similarVerses => _p('المتشابهات', 'Similar verses');
  String get similarTitle => _p('مدرّب المتشابهات', 'Look-alike trainer');
  String get similarHint => _p(
      'آيات في محفوظك تشبه آيات أخرى. الكلمات المختلفة مظلّلة.',
      'Verses in your portion that look like other verses. The words that differ are highlighted.');
  String similarCount(int n) => isAr
      ? (n == 0
          ? 'لا متشابهات في محفوظك'
          : _ar(n, 'زوج واحد', 'زوجان', 'أزواج', 'زوجًا'))
      : (n == 0 ? 'No look-alikes in your portion' : _en(n, 'pair', 'pairs'));
  String get findingSimilar =>
      _p('جارٍ البحث عن المتشابهات…', 'Finding look-alike verses…');
  String get drillSimilar => _p('تدرّب عليها', 'Drill them');
  String get similarHome =>
      _p('آيات تتشابه وقد تخلط بينها', 'Verses that look alike and get mixed up');
  String get inYourPortion => _p('في محفوظك', 'In your portion');
  String get outsidePortion => _p('خارج محفوظك', 'Outside your portion');

  // ---- settings ---------------------------------------------------------------

  String get language => _p('اللغة', 'Language');
  String get appearance => _p('المظهر', 'Appearance');
  String get themeAuto => _p('تلقائي', 'Auto');
  String get themeLight => _p('فاتح', 'Light');
  String get themeDark => _p('داكن', 'Dark');
  String get quranFontSize => _p('حجم خط القرآن', 'Quran font size');
  String get revision => _p('المراجعة', 'Revision');
  String get questionsPerSession =>
      _p('عدد الأسئلة في الجلسة', 'Questions per session');
  String get questionTypes => _p('أنواع الأسئلة', 'Question types');
  String get keepOneType =>
      _p('أبقِ نوعًا واحدًا على الأقل', 'Keep at least one question type');
  String get reminder => _p('التذكير', 'Reminder');
  String get dailyReminder => _p('تذكير يومي بالمراجعة', 'Daily revision reminder');
  String get reminderTime => _p('وقت التذكير', 'Reminder time');
  String get reminderPhoneOnly =>
      _p('متاح على الجوال فقط', 'Available on phones only');
  String get reminderDenied => _p('لم يُسمح بالإشعارات. فعّلها من إعدادات الجهاز.',
      'Notifications are off. Turn them on in your device settings.');
  String get reminderTitle => _p('حان وقت التعاهد', 'Time to revise');
  String get reminderBody =>
      _p('دقائق قليلة مع محفوظك اليوم.', 'A few minutes with your portion today.');
  String get data => _p('البيانات', 'Data');
  String get resetProgress => _p('مسح التقدّم', 'Reset progress');
  String get resetTitle => _p('مسح كل التقدّم؟', 'Reset all progress?');
  String get resetBody => _p(
      'ستُحذف نتائجك وجدول المراجعة. يبقى محفوظك والإعدادات كما هي.',
      'Your results and revision schedule will be deleted. Your portion and settings stay.');
  String get reset => _p('مسح', 'Reset');

  // ---- v1.2: design, Friday, hadith ------------------------------------------

  String get practice => _p('التدريب', 'Practice');
  String get dueToday => _p('للمراجعة اليوم', 'due today');
  String get revise => _p('راجع', 'Revise');
  String get hadithOfDay => _p('حديث اليوم', 'Hadith of the day');
  String hadithText(Hadith h) => isAr ? '«${h.ar}»' : '“${h.en}”';
  String hadithSource(Hadith h) => isAr ? h.sourceAr : h.sourceEn;
  String hadithLine(Hadith h) =>
      isAr ? '«${h.ar}» — ${h.sourceAr}' : '“${h.en}” — ${h.sourceEn}';
  String get fridayLabel => _p('يوم الجمعة', 'Friday');
  String get fridayTitle => _p('يوم الجمعة: سورة الكهف', 'Friday: Surat al-Kahf');
  String get readKahf => _p('اقرأ سورة الكهف', 'Read Surat al-Kahf');
  String get kahfDone => _p('قرأتَ الكهف اليوم', 'Al-Kahf read today');
  String get markRead => _p('تمّت القراءة', 'I have read it');
  String get featureSimilar => _p('مدرّب للآيات المتشابهة', 'A trainer for look-alike verses');
  String get styleLabel => _p('الطابع', 'Style');
  String styleName(AppStyle s) => switch (s) {
        AppStyle.teal => _p('أخضر', 'Teal'),
        AppStyle.mushaf => _p('ورق المصحف', 'Mushaf'),
        AppStyle.minimal => _p('أبيض', 'White'),
      };
  String get reminders => _p('التذكيرات', 'Reminders');
  String get dailyReminderHint =>
      _p('مع حديث صحيح عن القرآن', 'With an authentic hadith about the Quran');
  String get fridayReminder => _p('تذكير الكهف يوم الجمعة', 'Al-Kahf on Friday');
  String get fridayReminderHint =>
      _p('كل جمعة الساعة ١٠ صباحًا', 'Every Friday at 10:00 am');
  String get about => _p('عن التطبيق', 'About');
  String get aboutText => _p(
      'نص القرآن وخطه من مجمع الملك فهد لطباعة المصحف الشريف (رواية حفص). التلاوة بصوت الشيخ مشاري العفاسي. الأحاديث من الصحيحين، وحديث الكهف صححه الألباني.',
      'Quran text and font: King Fahd Glorious Quran Printing Complex (Hafs). Recitation: Mishary Alafasy. Hadiths from Bukhari and Muslim; the Al-Kahf hadith graded sahih by al-Albani.');
}
