import '../data/hadiths.dart';
import '../data/quran_source.dart';
import 'theme.dart';
import '../models/portion.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../services/prayer.dart';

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

  /// What the portion really holds, counted from its verses, so a juz with
  /// a surah taken out is described correctly.
  String portionSummary(Portion p) {
    final verses = p.expand();
    if (verses.isEmpty) return _p('لم تختر شيئًا بعد', 'Nothing chosen yet');
    if (verses.length == QuranSource.verseTotal) return wholeQuran;
    final count = <int, int>{};
    for (final v in verses) {
      count[v.surah] = (count[v.surah] ?? 0) + 1;
    }
    var full = 0, part = 0;
    count.forEach((s, n) => n >= QuranSource.verseCount(s) ? full++ : part++);
    final parts = <String>[];
    if (full > 0) {
      parts.add(isAr
          ? _ar(full, 'سورة واحدة', 'سورتان', 'سور', 'سورة')
          : _en(full, 'surah', 'surahs'));
    }
    if (part > 0) {
      parts.add(isAr
          ? 'وأجزاء من ${_ar(part, 'سورة', 'سورتين', 'سور', 'سورة')}'
          : 'and parts of ${_en(part, 'surah', 'surahs')}');
    }
    return parts.join(' ');
  }

  String weekdayShort(DateTime d) {
    const ar = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];
    const en = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return (isAr ? ar : en)[d.weekday - 1];
  }

  // ---- general ----------------------------------------------------------------

  String get appName => _p('تعاهَد', 'Taahad');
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
  String get whatMemorized => _p('ما محفوظك؟', 'What have you memorized?');
  String get whatMemorizedHint => _p(
      'اختر السور أو الأجزاء التي تحفظها الآن. يمكنك تغييرها لاحقًا.',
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
  String versesSelected(int n) => n == 0
      ? _p('لم تختر شيئًا بعد', 'Nothing chosen yet')
      : isAr
          ? 'المختار: ${_verses(n)}'
          : '${_verses(n)} selected';
  String verseCountLabel(int n) => _verses(n);
  String partOfSurah(int part, int all) => isAr
      ? '${number(part)} من ${_verses(all)}'
      : '$part of ${_verses(all)}';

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
      'كل مربع صفحة من المصحف، ولونه يبيّن مستوى حفظك لها اليوم حسب إجاباتك.',
      'Each square is a Mushaf page. Its colour shows how well you remember it today, from your answers.');
  String get retentionLabel => _p('الثبات المتوقّع', 'Estimated retention');
  String get retentionShort => _p('الثبات', 'Retention');
  String get retentionHint => _p(
      'احتمال أن تتذكر آيات محفوظك اليوم، محسوبًا من تاريخ إجاباتك.',
      'The chance you recall your portion today, estimated from your answer history.');
  String get legendStrong => _p('متقن', 'Mastered');
  String get legendSteady => _p('ثابت', 'Steady');
  String get legendWeak => _p('يحتاج مراجعة', 'Needs revision');
  String get legendNew => _p('لم يُراجع بعد', 'Not revised yet');
  String get legendStrongHint =>
      _p('تتذكرها جيدًا منذ مدة', 'You have known it well for a while');
  String get legendSteadyHint =>
      _p('ثبتت، وموعد مراجعتها قريب', 'Holding, and due for revision soon');
  String get legendWeakHint =>
      _p('أخطأت فيها أو بدأت تنساها', 'You missed it or are starting to forget');
  String get legendNewHint => _p('لم تُسأل عنها بعد', 'Not asked yet');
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
  String get quranFontSize =>
      _p('خط الآيات في الأسئلة', 'Verse text in questions');
  String get quranFontSizeHint => _p(
      'لا يغيّر خط المصحف. في المصحف باعد بين إصبعين لتكبير الخط.',
      "This doesn't change the Mushaf. In the Mushaf, pinch to enlarge the text.");
  String get fontPreviewPrompt => _p('أكمل الآية', 'Complete the verse');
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
  String get reminderFailed => _p('تعذّر ضبط التذكير. جرّبه لاحقًا من الإعدادات.',
      'Could not set the reminder. Try again later in Settings.');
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
  String get resetDone => _p('مُسح التقدّم', 'Progress was reset');
  String get khatmaStopTitle => _p('إنهاء هذه الختمة؟', 'End this khatma?');
  String get khatmaStopBody => _p('ستُحذف متابعة ما قرأته فيها.',
      'What you have read in it will no longer be tracked.');

  // ---- v1.2: design, Friday, hadith ------------------------------------------

  String get practice => _p('التدريب', 'Practice');
  String get dueToday => _p('للمراجعة اليوم', 'due today');
  String get revise => _p('راجع', 'Revise');
  String get hadithOfDay => _p('حديث اليوم', 'Hadith of the day');
  String hadithText(Hadith h) => isAr ? '«${h.ar}»' : '“${h.en}”';
  String hadithSource(Hadith h) => isAr ? h.sourceAr : h.sourceEn;
  String hadithLine(Hadith h) =>
      isAr ? '«${h.ar}» — ${h.sourceAr}' : '“${h.en}” — ${h.sourceEn}';
  String get hadithExplain => _p('شرح الحديث', 'What it means');
  String get hadithMeaning => _p('الشرح', 'Explanation');
  String get hadithLessons => _p('من فوائد الحديث', 'What we learn from it');
  String hadithGrade(String source, String grade) =>
      isAr ? '$source، $grade' : '$source. $grade';
  // In the words they asked for.
  String get hadithFrom =>
      _p('المصدر: HadeethEnc.com', 'Source: HadeethEnc.com');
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
  /// The credit under a tafsir: the book, who published it, the edition.
  String textSource(String book, String source, String? version) {
    final v = version == null
        ? ''
        : isAr
            ? '، الإصدار $version'
            : ', version $version';
    return isAr ? 'المصدر: $book، من $source$v' : 'Source: $book, from $source$v';
  }

  String get aboutText => _p(
      'نص القرآن وخطه من مجمع الملك فهد لطباعة المصحف الشريف (رواية حفص). التلاوات من موقع EveryAyah، والتفاسير من المكتبة القرآنية العالمية (QUL)، والمختصر بالعربية وترجمة Saheeh International من QuranEnc.com. الأحاديث من الصحيحين، وحديث الكهف صححه الألباني، وشروحها من HadeethEnc.com.\n\nجزى الله خيرًا فريق IslamHouse.com وQuranEnc.com وHadeethEnc.com على ما أتاحوه من نصوص.',
      'Quran text and font: King Fahd Glorious Quran Printing Complex (Hafs). Recitations: EveryAyah. Tafsirs: Quranic Universal Library (QUL). The Arabic Al-Mukhtasar and Saheeh International: QuranEnc.com. Hadiths are from Bukhari and Muslim; the Al-Kahf hadith is graded sahih by al-Albani; their explanations: HadeethEnc.com.\n\nOur thanks to the teams of IslamHouse.com, QuranEnc.com and HadeethEnc.com for the texts they share.');

  // ---- v1.3: one goal, three tabs ---------------------------------------------

  String get tagline13 => _p('يساعدك على تثبيت ما حفظته من القرآن، بدقائق قليلة كل يوم.',
      'Helps you keep the Quran you memorized, a few minutes every day.');
  String get step1Title => _p('اختر محفوظك', 'Choose what you know');
  String get step1Body => _p('سورًا أو أجزاء. الأسئلة تأتي منها فقط.',
      'Surahs or juz. Questions come only from them.');
  String get step2Title => _p('أجب عن أسئلة قصيرة', 'Answer short questions');
  String get step2Body => _p('ما الآية التالية؟ من أي سورة؟ أكمل الآية.',
      'What comes next? Which surah? Complete the verse.');
  String get step3Title => _p('تعاهَد يذكّرك بما تنساه', 'Taahad brings back what you forget');
  String get step3Body => _p(
      'تعود إليك الآيات التي تخطئ فيها أسرع، وتتباعد الآيات التي أتقنتها.',
      'Verses you miss come back sooner; verses you know come back later.');
  String stepOf(int i, int n) =>
      isAr ? 'الخطوة ${number(i)} من ${number(n)}' : 'Step $i of $n';
  String get goalTitle => _p('كم دقيقة يوميًا؟', 'How many minutes a day?');
  String get goalHint => _p('قليل دائم خير من كثير منقطع.',
      'A little every day beats a lot now and then.');
  String minutes(int n) => isAr
      ? _ar(n, 'دقيقة واحدة', 'دقيقتان', 'دقائق', 'دقيقة')
      : _en(n, 'minute', 'minutes');
  String aboutQuestions(int n) => isAr
      ? 'نحو ${_ar(n, 'سؤال واحد', 'سؤالين', 'أسئلة', 'سؤالًا')}'
      : 'About $n questions';
  String get goalBeginner => _p('مناسب للبداية', 'good to start');
  String get remindMeDaily => _p('ذكّرني يوميًا', 'Remind me daily');
  String reminderAt(int h, int m) {
    final hh = h % 12 == 0 ? 12 : h % 12;
    final mm = m.toString().padLeft(2, '0');
    return isAr
        ? '${number(hh)}:${number(int.parse(mm[0]))}${number(int.parse(mm[1]))} ${h < 12 ? 'صباحًا' : 'مساءً'}'
        : '$hh:$mm ${h < 12 ? 'am' : 'pm'}';
  }
  String get startFirst => _p('ابدأ أول مراجعة', 'Start your first revision');
  String get back => _p('رجوع', 'Back');

  String get navToday => _p('اليوم', 'Today');
  String get navPractice => _p('تدريب', 'Practice');
  String get navHifz => _p('محفوظي', 'My hifz');
  String streakDays(int n) => isAr
      ? (n == 0 ? 'ابدأ سلسلتك اليوم' : '${_ar(n, 'يوم واحد', 'يومان', 'أيام', 'يومًا')} من المواظبة')
      : (n == 0 ? 'Start your streak today' : '${_en(n, 'day', 'days')} in a row');
  String get firstDay => _p('اليوم الأول', 'Day one');
  String get firstRevision => _p('أول مراجعة لك', 'Your first revision');
  String firstRevisionTitle(int n) => isAr
      ? '${_ar(n, 'سؤال واحد', 'سؤالان', 'أسئلة', 'سؤالًا')} من محفوظك'
      : '$n questions from your portion';
  String dueBeforeForget(int n) => isAr
      ? '${_verses(n)} تحتاج مراجعة قبل أن تُنسى'
      : '${_verses(n)} to revise before you forget';
  String freshToday(int n) => isAr
      ? '${_verses(n)} من محفوظك لم تُراجع بعد'
      : '${_verses(n)} from your portion, not revised yet';
  String todayDueLine(int n) => isAr
      ? 'مراجعة اليوم: ${_verses(n)}'
      : "Today's revision: ${_verses(n)}";
  String firstVerseNote(String surah) => isAr
      ? 'من آيات مراجعتك اليوم، سورة $surah'
      : "One of today's verses, Surah $surah";
  String get stripHintFirst => _p(
      'بعد أول جلسة تتلوّن كل صفحة حسب ثبات حفظك لها.',
      'After your first session, each page takes a colour for how well you know it.');
  // ---- name -----------------------------------------------------------------
  String get nameTitle => _p('ما اسمك؟', 'What is your name?');
  String get nameHint => _p('يظهر فيما ترسله لإخوانك من اختبارات. يبقى على هاتفك.',
      'It appears on the tests you send your friends. It stays on your phone.');
  String get skipName => _p('لاحقًا', 'Later');
  String get yourNameTitle => _p('اسمك', 'Your name');
  String get yourNameHint => _p('يظهر فيما ترسله لإخوانك', 'Shown on what you send');

  // ---- tests between friends --------------------------------------------------
  String get groupFriends => _p('مع إخوانك', 'With friends');
  String get testsTitle => _p('التنافس في الخير', 'Compete in good');
  String get testsHint => _p('جهّز اختبارًا لمن تحب، أو افتح اختبارًا وصلك',
      'Prepare a test for a friend, or open one sent to you');
  String get testsIntro => _p('أعن أخاك على تثبيت حفظه: اختر له آيات، واكتب له كلمة طيبة.',
      'Help a friend hold on to their hifz: choose the verses, and write them a kind word.');
  String get prepareTest => _p('جهّز اختبارًا', 'Prepare a test');
  String get openTest => _p('افتح ملفًا وصلك', 'Open a file you received');
  String get received => _p('ما وصلك', 'Received');
  String get noneReceived => _p('حين يرسل إليك أحدهم اختبارًا، تجده هنا.',
      'When someone sends you a test, you will find it here.');
  String testFrom(String n) => n.isEmpty
      ? _p('اختبار من صديق', 'A test from a friend')
      : isAr ? 'اختبار من $n' : 'A test from $n';
  String resultFrom(String n) => n.isEmpty
      ? _p('نتيجة صديقك', "Your friend's result")
      : isAr ? 'نتيجة $n' : "$n's result";
  String preparedForYou(String n) => n.isEmpty
      ? _p('أُعدّ لك هذا الاختبار', 'A test was prepared for you')
      : isAr ? 'أعدّ لك $n اختبارًا' : '$n prepared a test for you';
  String questionsLine(int n) => isAr
      ? '${_ar(n, 'سؤال واحد', 'سؤالان', 'أسئلة', 'سؤالًا')}، ${aboutMinutes((n / 2).ceil())}'
      : '${_en(n, 'question', 'questions')}, ${aboutMinutes((n / 2).ceil())}';
  String get bismillahStart => _p('بسم الله، أبدأ', 'Bismillah, start');
  String get startTheirs => _p('ابدأ الاختبار الذي أعدّه لك', 'Start the test they prepared');
  String solvedYours(String n) => n.isEmpty
      ? _p('أتمّ صديقك اختبارك', 'Your friend finished your test')
      : isAr ? 'أتمّ $n اختبارك' : '$n finished your test';
  String get prepareStep1 => _p('ممَّ تختبره؟', 'What should it cover?');
  String get prepareStep1Hint => _p('اختر مما يحفظه هو.',
      'Choose from what they have memorized.');
  String get prepareStep2 => _p('أسئلتك', 'Your questions');
  String get prepareStep2Hint => _p('بدّل أي سؤال أو احذفه، أو أضف آية بعينها.',
      'Swap or remove any question, or add a verse of your own.');
  String get prepareStep3 => _p('كلماتك له', 'Your words to them');
  String get prepareStep3Hint => _p('كلمة قبل الاختبار، وكلمة بعده تناسب ما كان.',
      'A word before the test, and one after it to suit how it went.');
  String get bySelection => _p('سور وأجزاء', 'Surahs and juz');
  String get byPages => _p('صفحات', 'Pages');
  String get myOwn => _p('محفوظي', 'My portion');
  String get fromPage => _p('من صفحة', 'From page');
  String get toPage => _p('إلى صفحة', 'To page');
  String get howMany => _p('عدد الأسئلة', 'How many questions');
  String get addVerse => _p('أضف آية بعينها', 'Add a verse of your own');
  String get swap => _p('بدّل', 'Swap');
  String get remove => _p('احذف', 'Remove');
  String get noQuestionFits => _p('لا يصلح سؤال عن هذه الآية. اختر غيرها.',
      'No question fits this verse. Choose another.');
  String get atLeastOne => _p('أضف سؤالًا واحدًا على الأقل', 'Add at least one question');
  String get pagesWrong => _p('اكتب صفحتين بين ١ و٦٠٤', 'Write two pages between 1 and 604');
  String get beforeIt => _p('قبل الاختبار', 'Before the test');
  String get ifMost => _p('إن أصاب أكثرها', 'If most are right');
  String get ifMore => _p('إن احتاج إلى مراجعة', 'If more revision is needed');
  String get introDefault => _p('السلام عليكم. اخترت لك آيات تراجعها، أسأل الله أن يثبّت حفظك.',
      'Assalamu alaikum. I chose some verses for you to revise. May Allah keep your hifz firm.');
  String get introBack => _p('جزاك الله خيرًا، تفضّل، جهّزت لك مجموعة مميزة أتحدى فيها حفظك أنا هذه المرة.',
      'May Allah reward you. Here is a special set: this time I am testing your hifz.');
  String get goodDefault => _p('ما شاء الله، تبارك الله. زادك الله ثباتًا وإتقانًا.',
      'Ma sha Allah. May Allah make you firmer still.');
  String get moreDefault => _p('أحسنت إذ راجعت، ومن شقّ عليه القرآن فله أجران. راجع هذه الآيات ثم أعد المحاولة.',
      'It is good that you revised, and whoever finds the Quran hard has two rewards. Revise these verses and try again.');
  String get preview => _p('جرّبه بنفسك', 'Try it yourself');
  String get sendTest => _p('أرسل الاختبار', 'Send the test');
  String parcelText(String n) => isAr
      ? 'وفي ذلك فليتنافس المتنافسون. ${n.isEmpty ? 'أُعدّ لك اختبار' : 'أعدّ لك $n اختبارًا'} في حفظك. افتح الملف في تطبيق تعاهَد: https://ahmadrob.github.io/Taahad/'
      : 'And for this let the competitors compete. ${n.isEmpty ? 'A test was' : '$n has'} prepared ${n.isEmpty ? '' : 'a test '}for your hifz. Open the file in Taahad: https://ahmadrob.github.io/Taahad/';
  String resultText(String n) => isAr
      ? '${n.isEmpty ? 'هذه نتيجتي' : 'هذه نتيجة $n'} في اختبارك. افتح الملف في تطبيق تعاهَد: https://ahmadrob.github.io/Taahad/'
      : '${n.isEmpty ? 'My' : "$n's"} result in your test. Open the file in Taahad: https://ahmadrob.github.io/Taahad/';
  String saysTo(String n) => n.isEmpty
      ? _p('كلمة من صديقك', 'A word from your friend')
      : isAr ? 'كلمة من $n' : 'A word from $n';
  String get goodHeading => _p('ما شاء الله، حفظ راسخ', 'Ma sha Allah, held firmly');
  String get moreHeading => _p('خطوة مباركة نحو الثبات', 'A blessed step towards holding it');
  String get revisitThese => _p('آيات للمراجعة', 'Verses to revisit');
  String get resultCard => _p('بطاقة النتيجة', 'Result card');
  String sendTestBack(String n) => n.isEmpty
      ? _p('جهّز له اختبارًا', 'Prepare a test in return')
      : isAr
          ? 'جهّز اختبارًا ${RegExp('^(?!ال)[ء-ي]').hasMatch(n) ? 'ل' : 'لـ'}$n'
          : 'Prepare a test for $n';
  String get sendResultOnly => _p('أرسل له النتيجة وكلمة', 'Send the result with a word');
  String get cardIncluded => _p('بطاقة النتيجة ترافق الرد في الحالين.',
      'The result card goes with either reply.');
  String get replyDefault => _p('جزاك الله خيرًا على هذا الاختبار، نفعني الله به وإياك.',
      'May Allah reward you for this test, and benefit us both by it.');
  String get undo => _p('تراجع', 'Undo');
  String get removedNote => _p('أُزيل من القائمة', 'Removed from the list');
  String get alreadySolved => _p('أتممته', 'Done');

  // ---- brand: the two dots and the chain ------------------------------------
  String todayTitle(int n) => isAr
      ? 'مراجعة اليوم: ${_verses(n)}'
      : "Today's revision: ${_verses(n)}";
  String revisedOf(int done, int total) => isAr
      ? 'راجعت ${number(done)} من ${_verses(total)}'
      : 'Revised $done of ${_verses(total)}';
  String untilMeet(int min) => isAr
      ? 'نحو ${minutes(min)} لتلتقي النقطتان'
      : 'About ${minutes(min)} until the two dots meet';
  String get dotsMet => _p('التقت النقطتان', 'The two dots meet');
  String dayDoneBody(int n) => isAr
      ? 'أتممت مراجعة اليوم: ${_verses(n)} من محفوظك.'
      : "Today's revision is done: ${_verses(n)} from your hifz.";
  String get continueToday => _p('أكمل المراجعة', 'Continue revising');
  String get weekChain => _p('سلسلة الأسبوع', "This week's chain");
  String daysLinked(int n) => isAr
      ? (n == 0
          ? 'تبدأ اليوم'
          : '${_ar(n, 'يوم واحد', 'يومان', 'أيام', 'يومًا')} من المواظبة')
      : (n == 0 ? 'Starts today' : '${_en(n, 'day', 'days')} in a row');
  List<String> get weekDays => isAr
      ? const ['أحد', 'إثنين', 'ثلاثاء', 'أربعاء', 'خميس', 'جمعة', 'سبت']
      : const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  String weekdayName(DateTime d) => (isAr
      ? const ['الأحد', 'الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت']
      : const ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'])[d.weekday % 7];
  String seeMistakes(int n) => isAr
      ? 'راجع أخطاءك (${number(n)})'
      : 'See your mistakes ($n)';
  String get seeSession => _p('تفاصيل الجلسة', 'Session details');
  String pagesWeakening(int n) => isAr
      ? switch (n) {
          1 => 'صفحة واحدة تحتاج مراجعة',
          2 => 'صفحتان تحتاجان مراجعة',
          _ => '${_ar(n, '', '', 'صفحات', 'صفحة')} تحتاج مراجعة',
        }
      : (n == 1 ? '1 page needs revision' : '$n pages need revision');
  String reviseThem(int min) => isAr
      ? 'راجعها اليوم في نحو ${minutes(min)}.'
      : 'Revise them today in about ${minutes(min)}.';
  String get startWithThem => _p('ابدأ بها', 'Start with these');
  String get gridHint =>
      _p('كل معيّن صفحة من المصحف', 'Every diamond is a Mushaf page');
  String juzHeld(int j) =>
      isAr ? 'ثبت حفظك للجزء ${number(j)}' : 'You hold juz $j';
  String get juzHeldBody => _p('كل صفحاته متقنة اليوم، ما شاء الله.',
      'Every page of it is mastered today, ma sha Allah.');
  String juzCardLine(int j) => isAr
      ? 'أتممتُ مراجعة الجزء ${number(j)} وثبت حفظه'
      : 'I revised juz $j until I held all of it';
  String get khatmaCardLine =>
      _p('أتممتُ ختمة القرآن الكريم', 'I completed a khatma of the Quran');
  String get cardTitle => _p('الحمد لله', 'Alhamdulillah');
  String cardDate(DateTime d) => isAr
      ? '${number(d.day)} / ${number(d.month)} / ${number(d.year)}'
      : '${d.day} / ${d.month} / ${d.year}';
  String widgetOf(int done, int total) =>
      isAr ? '${number(done)} من ${number(total)}' : '$done of $total';
  String weakSurahs(int n) => isAr
      ? switch (n) {
          0 => 'حفظك ثابت',
          1 => 'سورة واحدة تحتاج مراجعة',
          2 => 'سورتان تحتاجان مراجعة',
          _ => '${_ar(n, '', '', 'سور', 'سورة')} تحتاج مراجعة',
        }
      : (n == 0 ? 'Your hifz is holding' : '$n surahs need revision');
  String juzRead(int n) => n == 0
      ? _p('حلقة لكل جزء تتمه', 'A link for every juz you finish')
      : isAr
      ? 'أتممت ${_ar(n, 'جزءًا واحدًا', 'جزأين', 'أجزاء', 'جزءًا')} من ${number(30)}'
      : '$n of 30 juz read';
  String get widgetsTitle => _p('ودجات الشاشة الرئيسية', 'Home screen widgets');
  String get widgetsRow =>
      _p('ضع مراجعتك أمامك كل يوم', 'Keep your revision in sight');
  String get widgetsHow => _p(
      'اضغط مطولًا على ما يعجبك، ثم اسحبه إلى مكانه في الشاشة الرئيسية.',
      'Hold the one you like, then drag it to its place on the home screen.');
  String get widgetsByHand => _p(
      'إن لم تظهر نافذة الإضافة: اضغط مطولًا على مكان فارغ في الشاشة الرئيسية، ثم «الأدوات»، ثم «تعاهَد».',
      'If no window opens: hold an empty place on the home screen, choose Widgets, then Taahad.');
  String get widgetPlaced => _p('على شاشتك', 'On your home screen');
  String widgetName(String w) => switch (w) {
        'today' => _p('مراجعة اليوم', "Today's revision"),
        'ramadan' => _p('مؤقّت رمضان', 'Ramadan timer'),
        'chain' => _p('سلسلة الأسبوع', 'This week'),
        _ => _p('محفوظي', 'My hifz'),
      };
  String get widgetVersesToday => _p('آية اليوم', 'verses today');
  String get widgetVerseTitle =>
      _p('من آيات مراجعتك', 'From your revision');
  String get startToday => _p('ابدأ مراجعة اليوم', "Start today's revision");
  String aboutMinutes(int n) =>
      isAr ? 'نحو ${minutes(n)}' : 'About ${minutes(n)}';
  String get doneTodayTitle => _p('أتممت مراجعة اليوم', "Today's revision is done");
  String doneTodayBody(int answered, int correct) => isAr
      ? 'أجبت عن ${_ar(answered, 'سؤال واحد', 'سؤالين', 'أسئلة', 'سؤالًا')}، وأصبت في ${number(correct)} منها. ما أخطأت فيه يعود إليك غدًا.'
      : 'You answered $answered and got $correct right. What you missed comes back tomorrow.';
  String get tomorrowLabel => _p('مراجعة الغد', "Tomorrow's revision");
  String tomorrowLine(int n) => n == 0
      ? _p('لا شيء مستحق بعد', 'Nothing due yet')
      : isAr
          ? '${_verses(n)}، ${aboutMinutes((n / 2).ceil())}'
          : '${_verses(n)}, ${aboutMinutes((n / 2).ceil())}';
  String get moreToday => _p('إن أردت المزيد اليوم', 'If you want more today');
  String get hifzState => _p('حال محفوظك', 'Your hifz');
  String get stripHint => _p(
      'كل مستطيل صفحة. الغامق متقن، والفاتح ثابت، والأحمر يحتاج مراجعة.',
      'Each bar is a page. Dark is mastered, light is steady, red needs revision.');
  String mistakesWaiting(int n) => isAr
      ? (n == 1 ? 'خطأ واحد ينتظرك' : n == 2 ? 'خطآن ينتظرانك' : '${number(n)} ${n <= 10 ? 'أخطاء' : 'خطأً'} تنتظرك')
      : '$n mistakes waiting';
  String get mistakesHint =>
      _p('أعدها الآن في دقيقة', 'Redo them now, in a minute');
  String get practiceHint => _p(
      'تمارين إضافية متى شئت. مراجعة اليوم في الصفحة الأولى تكفيك، وهذه زيادة.',
      "Extra drills, any time. Today's revision is enough; these are extra.");
  String get myMistakes => _p('أخطائي', 'My mistakes');
  String recentMistakes(int n) => isAr
      ? (n == 0 ? 'لا أخطاء الآن، أحسنت' : '${_verses(n)} أخطأت فيها مؤخرًا')
      : (n == 0 ? 'No mistakes right now' : '${_verses(n)} you missed recently');
  String get beforePrayer => _p('قبل الصلاة', 'Before prayer');
  String get beforePrayerHint =>
      _p('٣ أسئلة في دقيقتين', '3 questions in two minutes');
  String similarInPortionLine(int n) => isAr
      ? (n == 0 ? 'لا متشابهات في محفوظك' : '${_verses(n)} متشابهة في محفوظك')
      : (n == 0 ? 'No look-alikes in your portion' : '${_verses(n)} with look-alikes');
  String get listening => _p('استماع', 'Listening');
  String get listeningHint =>
      _p('استمع إلى آية، ثم اتلُ ما بعدها', 'Hear a verse, then recite the next');
  String get juzTest => _p('اختبار جزء', 'Juz test');
  String get juzTestHint => _p('٢٠ سؤالًا من جزء واحد، مثل اختبار الحلقة',
      '20 questions from one juz, like a class test');
  String get chooseJuz => _p('اختر جزءًا', 'Choose a juz');

  // page to page
  String get pageJoins => _p('وصل الصفحات', 'Page to page');
  String get pageJoinsHint => _p('آخر الصفحة أمامك، فاتلُ أول التي بعدها',
      'See how a page ends, recite how the next one begins');
  String get pageJoinsAsk =>
      _p('كيف تبدأ الصفحة التالية؟', 'How does the next page begin?');
  String get pageJoinsHow => _p('اتلُ أولها من حفظك، ثم اكشفه.',
      'Recite its beginning from memory, then reveal it.');
  String get pageJoinsReveal => _p('اكشف أول الصفحة', 'Reveal the next page');
  String get pageJoinsNone => _p(
      'يحتاج هذا التدريب إلى صفحتين متتاليتين من سورة واحدة في محفوظك.',
      'This needs two pages in a row, from one surah, in what you know.');
  String pageEnds(int p) =>
      _p('آخر الصفحة ${number(p)}', 'Page ${number(p)} ends');
  String pageBegins(int p) =>
      _p('أول الصفحة ${number(p)}', 'Page ${number(p)} begins');

  // in the phone's own player
  String get recitationChannel => _p('التلاوة', 'Recitation');
  String surahTitle(int s) =>
      isAr ? 'سورة ${surahName(s)}' : 'Surah ${surahName(s)}';
  String recitingTitle(VerseRef v) => isAr
      ? '${surahTitle(v.surah)} · الآية ${number(v.ayah)}'
      : '${surahTitle(v.surah)} · ${number(v.ayah)}';

  // listening
  String get listenTitle => _p('ما الآية التالية؟', 'What comes next?');
  String get listenInstruction => _p(
      'استمع إلى الآية، ثم اتلُ الآية التي بعدها من حفظك، ثم اكشفها.',
      'Listen to the verse, recite the next one from memory, then reveal it.');
  String get playVerse => _p('شغّل الآية', 'Play the verse');
  String get reveal => _p('اكشف الآية التالية', 'Reveal the next verse');
  String get iKnewIt => _p('تلوتها صحيحة', 'I recited it right');
  String get iMissedIt => _p('أخطأت فيها', 'I got it wrong');
  String get offline => _p('تحتاج الاستماع إلى اتصال بالإنترنت.',
      'Listening needs an internet connection.');

  // results
  String get firstSessionDone => _p('انتهت جلستك الأولى', 'Your first session is done');
  String get sessionDone => _p('انتهت الجلسة', 'Session done');
  String correctOf(int c, int n) => isAr
      ? '${_ar(c, 'إجابة صحيحة واحدة', 'إجابتان صحيحتان', 'إجابات صحيحة', 'إجابة صحيحة')} من ${number(n)}'
      : '$c of $n correct';
  String get whatNext => _p('ماذا بعد؟', 'What next?');
  String whatNextBody(int wrong, int right, int minDays, int maxDays) {
    final parts = <String>[];
    if (isAr) {
      if (wrong > 0) parts.add('${wrong == 1 ? 'الآية التي أخطأت فيها تعود' : wrong == 2 ? 'الآيتان اللتان أخطأت فيهما تعودان' : 'الآيات التي أخطأت فيها تعود'} إليك غدًا');
      if (right > 0) {
        final span = minDays == maxDays
            ? 'بعد ${_days(minDays)}'
            : 'بعد ${number(minDays)} إلى ${_days(maxDays)}';
        parts.add('${wrong > 0 ? 'والباقية' : 'والآيات'} تعود $span، ثم تتباعد كلما ثبتت');
      }
      return '${parts.join('، ')}.';
    }
    if (wrong > 0) parts.add('What you missed comes back tomorrow');
    if (right > 0) {
      parts.add(minDays == maxDays
          ? 'the rest in ${_days(minDays)}, then further apart as it holds'
          : 'the rest in $minDays to ${_days(maxDays)}, then further apart as it holds');
    }
    final t = parts.join('; ');
    return '${t[0].toUpperCase()}${t.substring(1)}.';
  }
  String _days(int n) => isAr
      ? _ar(n, 'يوم', 'يومين', 'أيام', 'يومًا')
      : _en(n, 'day', 'days');
  String retryN(int n) => isAr
      ? (n == 1 ? 'أعد السؤال الآن' : n == 2 ? 'أعد السؤالين الآن' : 'أعد أسئلة أخطائك الآن')
      : 'Retry ${n == 1 ? 'it' : 'these $n'} now';
  String get backToToday => _p('العودة إلى اليوم', 'Back to Today');

  // guide
  String guideOf(int i) => isAr ? '${number(i)} من ٣' : '$i of 3';
  String get guide1 => _p(
      'ابدأ من هنا. الجلسة الأولى تساعد تعاهَد على معرفة مستواك، فلا بأس إن أخطأت.',
      'Start here. The first session helps Taahad learn your level, so mistakes are fine.');
  String get guide2 => _p(
      'اقرأ الآية في نفسك، ثم اختر الآية التي تأتي بعدها في المصحف.',
      'Read the verse to yourself, then choose the verse that comes after it.');
  String get guide3 => _p(
      'ستعود إليك هذه الآية بعد أيام، أما الآية التي تخطئ فيها فتعود إليك غدًا.',
      'This verse comes back in a few days. A verse you miss comes back tomorrow.');
  String get skipGuide => _p('تخطَّ الجولة', 'Skip the tour');

  // my hifz
  String get retentionStat => _p('الثبات', 'Retention');
  String get masteredStat => _p('آية متقنة', 'mastered');
  String get streakStat => _p('أيام المواظبة', 'day streak');
  String get scaleIntro => _p(
      'كل مربع صفحة من المصحف، ولونه يبيّن مستوى حفظك لها اليوم حسب إجاباتك، من الأقوى إلى الأضعف:',
      'Each square is a Mushaf page. Its colour shows how well you know it today, from strongest to weakest:');
  String get pagesToRevise =>
      _p('صفحات تحتاج مراجعة في هذا الجزء', 'Pages to revise in this juz');
  String pageAndSurah(int page, String surah) =>
      isAr ? 'الصفحة ${number(page)}، $surah' : 'Page $page, $surah';
  String get reviseIt => _p('راجعها', 'Revise');
  String get noWeakPages =>
      _p('لا صفحات ضعيفة في هذا الجزء.', 'No weak pages in this juz.');
  String get memorizingNow => _p('أحفظ الآن', 'Memorizing now');
  String get memorizingNone => _p('لا شيء الآن', 'Nothing right now');
  String get memorizingHint => _p(
      'آيات من هذه السورة تدخل كل مراجعة يومية حتى تثبت.',
      'Verses from this surah join every daily revision until they hold.');
  String get moreStats => _p('الإحصاءات كاملة', 'All statistics');
  String get settingsTitle => _p('الإعدادات', 'Settings');
  String get dailyGoal => _p('الهدف اليومي', 'Daily goal');

  // ---- Mushaf reader ----------------------------------------------------------

  String get openMushaf => _p('افتح المصحف', 'Open the Mushaf');
  String get continueReading => _p('تابع القراءة', 'Continue reading');
  String get mushafHint => _p(
      'الآيات ملوّنة حسب حفظك، المس آية لتستمع إليها أو تراجعها.',
      'Verses are coloured by your memory. Tap one to listen or revise.');
  String get showColours => _p('ألوان الحفظ', 'Memory colours');

  // ---- Mushaf reader v2 -------------------------------------------------------

  String get navMushaf => _p('المصحف', 'Mushaf');
  String get mushafTitle => _p('المصحف', 'The Mushaf');
  String get searchQuran =>
      _p('ابحث عن سورة أو كلمات من آية', 'Search a surah or words of a verse');
  String get surahsTab => _p('السور', 'Surahs');
  String get juzTab => _p('الأجزاء', 'Juz');
  String get bookmarksTab => _p('العلامات', 'Bookmarks');
  String get makki => _p('مكية', 'Makki');
  String get madani => _p('مدنية', 'Madani');
  String pageShort(int p) => isAr ? 'ص ${number(p)}' : 'p. $p';
  String get noBookmarks => _p(
      'لا علامات بعد. المس آية في المصحف ثم «علامة» لتحفظ موضعها هنا.',
      'No bookmarks yet. Tap a verse in the Mushaf, then "Bookmark".');
  String get readFromStart => _p('ابدأ القراءة', 'Start reading');
  String juzAndPage(int j, int p) => isAr
      ? 'الجزء ${number(j)} · الصفحة ${number(p)}'
      : 'Juz $j · page $p';
  String get index => _p('الفهرس', 'Index');
  String get search => _p('بحث', 'Search');
  String get recite => _p('تلاوة', 'Recite');
  String get hideMode => _p('اختبر حفظك', 'Test yourself');
  String get hideModeHint => _p(
      'الكلمات مخفية. المس كلمة لتظهر، أو اضغط مطولًا لإظهار الآية كلها.',
      'Words are hidden. Tap a word to show it, or hold to show the verse.');
  String get coloursHint => _p(
      'ألوان الحفظ: الأحمر يحتاج مراجعة، والأخضر ثابت أو متقن.',
      'Memory colours: red needs revision, green is steady or mastered.');
  String get coloursOn => _p('إظهار ألوان الحفظ', 'Show memory colours');
  String get coloursOff => _p('إخفاء ألوان الحفظ', 'Hide memory colours');
  String get reciteFromHere => _p('تلاوة من هنا', 'Recite from here');
  String get bookmark => _p('علامة', 'Bookmark');
  String get bookmarked => _p('محفوظة', 'Saved');
  String get copy => _p('نسخ', 'Copy');
  String get copied => _p('نُسخت الآية', 'Verse copied');
  String get tafsirTitle => _p('التفسير والمعنى', 'Meaning and tafsir');
  String get tafsirNone => _p('لا يوجد نص لهذه الآية في هذا الكتاب.',
      'This book has no text for this verse.');
  String tafsirRange(int a, int b) => isAr
      ? 'تفسير الآيات ${number(a)} إلى ${number(b)}'
      : 'On verses $a to $b';
  String wholePassage(int a, int b) => isAr
      ? 'المقطع كاملًا: الآيات ${number(a)} إلى ${number(b)}'
      : 'The whole passage: verses $a to $b';
  String get readOn => _p('تابع القراءة', 'Read on');
  String get aboutSurah => _p('عن السورة', 'About the surah');
  String get pausedHint => _p('متوقف، اضغط للمتابعة', 'Paused, tap to go on');
  String get openSettings => _p('الإعدادات', 'Settings');
  String nextReminder(DateTime d, String time) {
    final now = DateTime.now();
    final days = DateTime(d.year, d.month, d.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    final day = days == 0
        ? _p('اليوم', 'today')
        : days == 1
            ? _p('غدًا', 'tomorrow')
            : weekdayName(d);
    return isAr ? 'التذكير القادم: $day، $time' : 'Next reminder: $day, $time';
  }

  String get noneScheduled => _p('لا تذكير مجدول', 'No reminder is scheduled');
  String get skipDoneToday => _p('أتممت مراجعة اليوم، فلا تذكير اليوم.',
      "Today's revision is done, so none today.");
  String get remindersBlocked =>
      _p('الإشعارات موقوفة في هاتفك', 'Notifications are off on your phone');
  String get remindersBlockedHint =>
      _p('اضغط هنا للسماح بها', 'Tap here to allow them');
  String get exactTitle => _p('تذكير في الدقيقة نفسها', 'Remind me on the minute');
  String get exactHint => _p(
      'قد يؤخّر هاتفك التذكير ساعة أو أكثر. اضغط للسماح بالمنبّهات الدقيقة.',
      'Your phone may delay reminders by an hour or more. Tap to allow exact alarms.');
  String get testReminder => _p('جرّب التذكير الآن', 'Try a reminder now');
  String get testReminderHint =>
      _p('يصلك إشعار خلال لحظات', 'A notification comes in a moment');
  String get testReminderBody =>
      _p('هكذا ستصلك تذكيرات تعاهَد.', 'This is how Taahad reminds you.');
  String get repeatLabel => _p('تكرار الآية', 'Repeat each verse');
  String repeatTimes(int n) => isAr
      ? (n == 1 ? 'مرة' : n == 2 ? 'مرتين' : '${number(n)} مرات')
      : '${n}x';
  String nowReciting(VerseRef v) => isAr
      ? '${surahName(v.surah)} · الآية ${number(v.ayah)}'
      : '${surahName(v.surah)} · ${v.ayah}';
  String get searchHint => _p(
      'اكتب اسم سورة، أو كلمات من آية، أو رقم صفحة.',
      'Type a surah name, words from a verse, or a page number.');
  String goToPage(int p) => isAr ? 'اذهب إلى الصفحة ${number(p)}' : 'Go to page $p';
  String resultsCount(int n) => isAr
      ? (n == 0 ? 'لا نتائج' : '${_ar(n, 'نتيجة واحدة', 'نتيجتان', 'نتائج', 'نتيجة')}')
      : (n == 0 ? 'No results' : _en(n, 'result', 'results'));
  String get moreResults => _p('أول ١٠٠ نتيجة فقط. زد كلمات البحث.',
      'Showing the first 100. Add words to narrow it.');
  String verseCount(int n) => _verses(n);
  String get recitationNote =>
      _p('التلاوة بصوت مشاري العفاسي', 'Recitation by Mishary Alafasy');

  // ---- reader text size and offline ------------------------------------------
  String get textSize => _p('حجم الخط', 'Text size');
  String get resetSize => _p('الصفحة الأصلية', 'Exact page');
  String get exactPage => _p('الصفحة الأصلية', 'Exact page');
  String get exactPageHint => _p(
      'الصفحة الآن كما في المصحف المطبوع سطرًا بسطر. إن كبّرت الخط أو صغّرته تنساب الآيات، ويعيدك زر «الصفحة الأصلية».',
      'The page is now exactly as printed, line by line. Change the size and the verses flow; "Exact page" brings it back.');
  String get flowingHint => _p(
      'الآيات تنساب بالحجم الذي اخترته. «الصفحة الأصلية» يعيد صفحة المصحف كما هي.',
      'Verses flow at your size. "Exact page" brings back the printed page.');
  String get offlineTitle => _p('المصحف دون إنترنت', 'Mushaf offline');
  String offlineHint(int saved) => isAr
      ? 'تُحمَّل كل صفحة أول مرة تفتحها. حمّل المصحف كله (نحو ٢١٠ ميغابايت) ليعمل دون إنترنت. المحفوظ: ${number(saved)} من ٦٠٤.'
      : 'Each page downloads the first time you open it. Download all (~210 MB) to read offline. Saved: $saved of 604.';
  String offlineProgress(int n) =>
      isAr ? 'جارٍ التحميل: ${number(n)} من ٦٠٤' : 'Downloading: $n of 604';
  String offlinePaused(int n) => isAr
      ? 'متوقف مؤقتًا: ${number(n)} من ٦٠٤ محفوظة.'
      : 'Paused: $n of 604 saved.';
  String offlineWaiting(int n) => isAr
      ? 'لا يوجد إنترنت. يتابع التحميل وحده حين يعود الاتصال. المحفوظ: ${number(n)} من ٦٠٤.'
      : 'No internet. The download goes on by itself when it is back. Saved: $n of 604.';
  String offlineOnMobile(int n) => isAr
      ? 'انقطع الواي فاي، فتوقف التحميل حفاظًا على باقتك. يتابع وحده حين يعود. المحفوظ: ${number(n)} من ٦٠٤.'
      : 'The Wi-Fi went, so the download stopped to save your mobile data. It goes on by itself when Wi-Fi is back. Saved: $n of 604.';
  String offlineFull(int n) => isAr
      ? 'لا توجد مساحة كافية على هاتفك. أفرغ بعض المساحة ثم تابع. المحفوظ: ${number(n)} من ٦٠٤.'
      : 'Your phone has no room left. Free some space, then go on. Saved: $n of 604.';
  String get offlineWaitingShort => _p('في انتظار الإنترنت', 'Waiting for the internet');
  String get offlineOnMobileShort => _p('في انتظار الواي فاي', 'Waiting for Wi-Fi');
  String get offlineUseMobile => _p('تابع ببيانات الهاتف', 'Use mobile data');
  String get offlineChannel => _p('تحميل المصحف', 'Mushaf download');
  String get offlinePause => _p('إيقاف مؤقت', 'Pause');
  String get offlineResume => _p('متابعة', 'Continue');
  String get offlineRemoveTitle =>
      _p('حذف صفحات المصحف المحفوظة؟', 'Remove the saved Mushaf pages?');
  String offlineRemoveBody(int mb) => isAr
      ? 'يوفّر هذا نحو ${number(mb)} ميغابايت. حفظك وتقدمك يبقيان كما هما، وتُحمَّل كل صفحة من الإنترنت حين تفتحها.'
      : 'This frees about $mb MB. Your hifz and progress stay as they are, and each page downloads again when you open it.';
  String get offlineDone => _p('المصحف كله محفوظ على هاتفك.', 'The whole Mushaf is on your phone.');
  String get download => _p('تحميل', 'Download');

  // ---- stage: 19 features ------------------------------------------------------

  // test yourself levels
  String get hideFirstWords =>
      _p('أوائل الأسطر: تظهر أول كلمة من كل سطر', 'First word of each line only');
  String get hideQuarter => _p('إخفاء ربع كل سطر', 'Hide a quarter of each line');
  String get hideHalf => _p('إخفاء نصف كل سطر', 'Hide half of each line');
  String get hideThreeQuarters =>
      _p('إخفاء ثلاثة أرباع كل سطر', 'Hide three quarters of each line');
  String get hideAll => _p('إخفاء الصفحة كلها', 'Hide the whole page');
  String get hideOff => _p('إظهار الصفحة', 'Show the page');

  // player
  String get speedLabel => _p('السرعة', 'Speed');
  String get repeatRange => _p('كرّر مقطعًا', 'Repeat a stretch');
  String rangeLine(VerseRef from, int end) => isAr
      ? '${surahName(from.surah)}: من الآية ${number(from.ayah)} إلى ${number(end)}'
      : '${surahName(from.surah)}: verse ${from.ayah} to $end';
  String get untilStopped => _p('حتى أوقفه', 'Until I stop');

  // look-alikes in the verse sheet
  String lookAlikesTitle(int n) => isAr
      ? (n == 1 ? 'آية تشبهها' : '${_ar(n, 'آية', 'آيتان', 'آيات', 'آية')} تشبهها')
      : (n == 1 ? '1 look-alike' : '$n look-alikes');
  String get lookAlikesHint => _p('الكلمات الملوّنة هي مواضع الاختلاف. المسها لتفتح موضعها.',
      'Coloured words are where they differ. Tap to open it.');

  // hifz wall
  String get wallTitle => _p('جدار المصحف', 'The Mushaf wall');
  String get wallHint => _p('الصفحات الستمئة كلها بألوان حفظك. قرّب بإصبعين، والمس صفحة لتفتحها.',
      'All 604 pages in your memory colours. Pinch to zoom, tap a page to open it.');
  String pagesInPortion(int n) => isAr
      ? 'في محفوظك ${_ar(n, 'صفحة واحدة', 'صفحتان', 'صفحات', 'صفحة')}'
      : '$n pages in your portion';

  // celebration
  String pagesMastered(List<int> pages) => isAr
      ? (pages.length == 1
          ? 'أصبحت الصفحة ${number(pages.first)} متقنة'
          : 'أصبحت ${_ar(pages.length, 'صفحة', 'صفحتان', 'صفحات', 'صفحة')} متقنة')
      : (pages.length == 1
          ? 'Page ${pages.first} is now mastered'
          : '${pages.length} pages are now mastered');

  // new memorization
  String get newHifz => _p('حفظ جديد', 'New memorization');
  String get newHifzHint => _p('ثلاث آيات في كل مرة: استمع، ثم اقرأ، ثم سمّع.',
      'Three verses at a time: listen, read, then recite.');
  String get surahLearned =>
      _p('أتممت هذه السورة. اختر سورة أخرى.', 'Surah finished. Choose another.');
  String chunkLine(int from, int to, int total) => isAr
      ? 'الآيات ${number(from)}–${number(to)} من ${number(total)}'
      : 'Verses $from–$to of $total';
  String get stepListen => _p('استمع', 'Listen');
  String get stepRead => _p('اقرأ', 'Read');
  String get stepRecite => _p('سمّع', 'Recite');
  String get stepListenHint => _p('استمع إلى الآيات ثلاث مرات وتابع بعينك.',
      'Listen three times and follow with your eyes.');
  String stepReadHint(int reads) => isAr
      ? 'اقرأها بصوتك ثلاث مرات. قرأتها ${number(reads)} من ٣.'
      : 'Read them aloud three times. Done $reads of 3.';
  String get stepReciteHint => _p('النص مخفي. سمّع الآيات من حفظك، ثم اكشفها لتتحقق.',
      'The text is hidden. Recite from memory, then reveal to check.');
  String get stop => _p('إيقاف', 'Stop');
  String get listenThree => _p('استمع ثلاث مرات', 'Listen three times');
  String readOnce(int n) => isAr ? 'قرأتها (${number(n)} من ٣)' : 'I read it ($n of 3)';
  String get revealToCheck => _p('اكشف لأتحقق', 'Reveal to check');
  String get againFromListening => _p('أعد من الاستماع', 'Again from listening');

  // hands-free
  String get handsFree => _p('دون شاشة', 'Hands-free');
  String get handsFreeHint => _p('للمشي أو السيارة: تسمع آية، فتتلو التي بعدها، ثم تسمعها لتتحقق.',
      'For walking or driving: hear a verse, recite the next, then hear it to check.');
  String get handsListen => _p('استمع…', 'Listen…');
  String handsRecite(int s) =>
      isAr ? 'اتلُ الآية التالية · ${number(s)}' : 'Recite the next verse · $s';
  String get handsCheck => _p('تحقّق مما تلوت', 'Check what you recited');
  String get handsReady => _p('جاهز حين تكون جاهزًا', 'Ready when you are');
  String get pauseLength => _p('وقت التلاوة بعد كل آية', 'Time to recite after each verse');
  String seconds(int s) => isAr ? '${number(s)} ث' : '${s}s';
  String get handsStart => _p('ابدأ', 'Start');

  // page to first verse
  String get pageToStart => _p('من الصفحة إلى أولها', 'Page to its first verse');
  String get pageToStartHint => _p('يُذكر رقم الصفحة، فتتذكر بأي آية تبدأ، كما يختبر المعلمون.',
      'You get a page number and recall how it starts, as teachers test.');

  // khatma
  String get khatmaTitle => _p('خطة ختمة', 'Khatma plan');
  String get khatmaHint => _p('اختر مدة الختمة، ويحسب تعاهَد وردك اليومي ويتابع ما قرأت.',
      'Pick a length; Taahad sets your daily portion and tracks what you read.');
  String khatmaIn(int d) => isAr ? 'ختمة في ${_ar(d, 'يوم', 'يومين', 'أيام', 'يومًا')}' : 'Finish in $d days';
  String pagesADay(int n) => isAr
      ? '${_ar(n, 'صفحة واحدة', 'صفحتان', 'صفحات', 'صفحة')} كل يوم'
      : '$n pages a day';
  String get khatmaStart => _p('ابدأ ختمة', 'Start a khatma');
  String get khatmaDone => _p('أتممت الختمة', 'Khatma complete');
  String get khatmaDoneHint => _p('تقبّل الله منك.', 'May Allah accept it from you.');
  String khatmaDayOf(int d, int n) =>
      isAr ? 'الختمة: اليوم ${number(d)} من ${number(n)}' : 'Khatma: day $d of $n';
  String get khatmaStop => _p('إنهاء الختمة', 'End the khatma');
  String khatmaOnTrack(int read) => isAr
      ? 'قرأت ${number(read)} من ٦٠٤ صفحة. أنت في موعدك.'
      : 'Read $read of 604 pages. You are on track.';
  String khatmaBehind(int read, int behind) => isAr
      ? 'قرأت ${number(read)} من ٦٠٤. بقي لورد اليوم ${_ar(behind, 'صفحة', 'صفحتان', 'صفحات', 'صفحة')}.'
      : 'Read $read of 604. $behind pages left for today.';
  String khatmaContinue(int page) =>
      isAr ? 'تابع من الصفحة ${number(page)}' : 'Continue from page $page';

  // settings
  String get cycleTitle => _p('دورة المراجعة', 'Revision cycle');
  String get cycleHint => _p('راجع محفوظك كله كل عدة أيام، ويزيد تعاهَد مراجعة اليوم عند الحاجة.',
      'Go through your whole portion every few days; Taahad raises the daily amount when needed.');
  String cycleOn(int days, int target) => isAr
      ? 'محفوظك كله كل ${_ar(days, 'يوم', 'يومين', 'أيام', 'يومًا')}: نحو ${_ar(target, 'سؤال', 'سؤالين', 'أسئلة', 'سؤالًا')} يوميًا.'
      : 'Whole portion every $days days: about $target questions a day.';
  String get off => _p('بلا', 'Off');
  String daysShort(int d) =>
      isAr ? _ar(d, 'يوم', 'يومان', 'أيام', 'يومًا') : '$d days';
  String get reciterTitle => _p('القارئ', 'Reciter');
  String get reciterHint => _p('تلاوة آية آية. ما تسمعه مرة يبقى على هاتفك ويعمل دون إنترنت.',
      'Verse by verse. What you hear once stays on your phone for offline use.');

  // stats
  String get yearTitle => _p('سنتك مع القرآن', 'Your year with the Quran');
  String yearLine(int days) => isAr
      ? 'راجعت في ${_ar(days, 'يوم واحد', 'يومين', 'أيام', 'يومًا')} خلال السنة الأخيرة'
      : 'You revised on $days days in the past year';

  // ---- stage 2: prayer, files, reports, Taraweeh --------------------------

  String prayerName(Prayer p) => switch (p) {
        Prayer.fajr => _p('الفجر', 'Fajr'),
        Prayer.dhuhr => _p('الظهر', 'Dhuhr'),
        Prayer.asr => _p('العصر', 'Asr'),
        Prayer.maghrib => _p('المغرب', 'Maghrib'),
        Prayer.isha => _p('العشاء', 'Isha'),
      };
  String beforePrayerTitle(Prayer p) =>
      isAr ? 'قبل ${prayerName(p)}: دقيقتان مع محفوظك' : 'Before ${prayerName(p)}: two minutes';
  String get beforePrayerBody => _p('ثلاثة أسئلة سريعة من محفوظك قبل الصلاة.',
      'Three quick questions from your portion before the prayer.');
  String get prayerTitle => _p('أوقات الصلاة', 'Prayer times');
  String get prayerCity => _p('المدينة', 'City');
  String get prayerCityHint => _p('اختر مدينتك لتظهر الصلاة القادمة، وتُحسب الأوقات على هاتفك.',
      'Pick your city to see the next prayer. Times are calculated on your phone.');
  String beforePrayerReminder(int m) =>
      isAr ? 'ذكّرني قبل كل صلاة بـ${number(m)} دقائق' : 'Remind me $m minutes before each prayer';
  String get beforePrayerReminderHint => _p('لمراجعة قصيرة قبل الصلاة.', 'For a short revision before prayer.');
  String get prayerMethodNote => _p('في السعودية بتقويم أم القرى، وفي غيرها بطريقة رابطة العالم الإسلامي.',
      'Umm al-Qura in Saudi Arabia, Muslim World League elsewhere.');
  String nextPrayerLine(Prayer p, int mins) {
    final h = mins ~/ 60, m = mins % 60;
    if (isAr) {
      final when = h > 0
          ? 'بعد ${_ar(h, 'ساعة', 'ساعتين', 'ساعات', 'ساعة')}${m > 0 ? ' و${number(m)} د' : ''}'
          : 'بعد ${_ar(m, 'دقيقة', 'دقيقتين', 'دقائق', 'دقيقة')}';
      return '${prayerName(p)} $when';
    }
    return '${prayerName(p)} in ${h > 0 ? '${h}h ' : ''}${m}m';
  }

  String get backupTitle => _p('نسخة احتياطية', 'Back up');
  String get backupHint => _p('احفظ تقدّمك كله في ملف، في Google Drive أو أي مكان.',
      'Save all your progress to a file, in Google Drive or anywhere.');
  String get restoreTitle => _p('استعادة', 'Restore');
  String get restoreHint => _p('افتح ملف نسخة احتياطية أو ملف طالب.', 'Open a backup or a student file.');
  String get restoreConfirm => _p('ستحل بيانات الملف محل بياناتك الحالية كلها. أتتابع؟',
      'The file will replace all your current data. Continue?');
  String get teacherFile => _p('ملف لمعلمك', 'File for your teacher');
  String get teacherFileHint => _p('أرسل حال محفوظك صفحة صفحة، ويفتحه معلمك في تعاهَد على هاتفه.',
      'Send your hifz page by page; your teacher opens it in Taahad on their phone.');
  String get yourName => _p('اسمك', 'Your name');
  String get send => _p('إرسال', 'Send');
  String get teacherShareText => _p('ملف تعاهَد: افتحه من الإحصاءات ← «افتح ملف طالب».',
      'Taahad file: open it from Statistics → "Open a student file".');
  String get notTaahadFile => _p('هذا ليس ملفًا من تعاهَد.', 'This is not a Taahad file.');
  String get openStudentFile => _p('افتح ملف طالب', 'Open a student file');
  String get openStudentFileHint => _p('للمعلمين: اعرض حفظ طالب أرسل إليك ملفه.',
      'For teachers: see the hifz of a student who sent you their file.');

  String get weekReport => _p('تقرير أسبوعك', 'Your week');
  String get weekReportHint => _p('أسبوعك مع القرآن في بطاقة تشاركها.', 'Your week with the Quran, as a card to share.');
  String get answersThisWeek => _p('إجابة هذا الأسبوع', 'answers this week');
  String activeDays(int n) => isAr
      ? 'راجعت في ${_ar(n, 'يوم واحد', 'يومين', 'أيام', 'يومًا')} من ٧'
      : 'Revised on $n of 7 days';
  String get shareImage => _p('شارك البطاقة', 'Share the card');
  String get studentFile => _p('ملف طالب', 'Student file');
  String reportDate(DateTime d) =>
      isAr ? 'بتاريخ ${number(d.day)}/${number(d.month)}/${number(d.year)}' : 'On ${d.day}/${d.month}/${d.year}';
  String get pagesTitle => _p('الصفحات', 'Pages');
  String get pagesToReviseAll => _p('صفحات تحتاج مراجعة', 'Pages to revise');

  String get taraweeh => _p('التراويح', 'Taraweeh');
  String get taraweehHint => _p('جزء كل ليلة: راجعه قبل الصلاة، أو اقرأه.',
      'A juz a night: revise it before the prayer, or read it.');
  String taraweehTonight(int n) =>
      isAr ? 'الليلة ${number(n)} من رمضان' : 'Night $n of Ramadan';
  String get taraweehOutside => _p('رمضان لم يبدأ بعد. جرّب الخطة بليلة تختارها.',
      'Ramadan has not started. Try the plan with a night you choose.');
  String get taraweehPick => _p('اختر الليلة', 'Choose the night');
  String taraweehNight(int n, int juz) => isAr
      ? 'الليلة ${number(n)}: ${juzName(juz)}'
      : 'Night $n: ${juzName(juz)}';
  String get reviseJuzShort => _p('راجعه', 'Revise');
  String get readJuzShort => _p('اقرأه', 'Read');

  // ---- hizb ----------------------------------------------------------------
  String get hizbTab => _p('الأحزاب', 'Hizb');
  String hizbName(int h) => isAr ? 'الحزب ${number(h)}' : 'Hizb $h';
  String get quartersTitle => _p('أرباع الحزب', 'Quarters');
  /// k: 1 = start of the hizb, 2 = quarter, 3 = half, 4 = three quarters.
  String quarterName(int k) => switch (k) {
        2 => _p('ربع الحزب', 'Quarter'),
        3 => _p('نصف الحزب', 'Half'),
        4 => _p('ثلاثة أرباع الحزب', 'Three quarters'),
        _ => _p('أول الحزب', 'Start'),
      };
  /// Quarter q (1..240) as "نصف الحزب ٥٧".
  String hizbLine(int q) {
    final h = (q - 1) ~/ 4 + 1, k = (q - 1) % 4 + 1;
    if (k == 1) return hizbName(h);
    return isAr ? '${quarterName(k)} ${number(h)}' : '${quarterName(k)} of hizb $h';
  }
  String juzHizbPage(int juz, int quarter, int page) => isAr
      ? 'الجزء ${number(juz)} · ${hizbLine(quarter)} · الصفحة ${number(page)}'
      : 'Juz $juz · ${hizbLine(quarter)} · page $page';

  String get readerHowTo => _p(
      'المس اسم السورة للتنقل، واضغط مطولًا على آية لخدماتها، وباعد بإصبعين لتكبير الخط.',
      'Tap the surah name to go anywhere, hold a verse for its options, pinch to enlarge.');
  // ---- How it works ----
  String get howTitle => _p('كيف يعمل تعاهَد', 'How Taahad works');
  String get howShort => _p('الألوان، والإتقان، والمراجعة اليومية', 'Colours, mastery and the daily revision');
  String get howIntro => _p(
      'يتابع تعاهَد كل آية في محفوظك: متى راجعتها، وهل أصبت فيها، وكم يُرجَّح أن تتذكرها اليوم. ومن ذلك يختار لك مراجعة اليوم، ويلوّن المصحف.',
      'Taahad follows every verse you have memorized: when you last revised it, whether you got it right, and how likely you are to remember it today. From that it picks today\'s revision and colours the Mushaf.');
  String get howColoursTitle => _p('ماذا تعني الألوان', 'What the colours mean');
  String get howWeakRule => _p(
      'أخطأت فيها، أو مضى عليها وقت حتى قلّ احتمال تذكّرها عن ٨٠٪. خطأ واحد يجعلها حمراء فورًا، حتى لو كانت متقنة.',
      'You got it wrong, or so much time passed that your chance of remembering it fell below 80%. One mistake turns it red at once, even if it was mastered.');
  String get howSteadyRule => _p(
      'أصبت فيها، وما زال تذكّرها مرجّحًا، لكنها لم تصمد بعد مدة طويلة.',
      'You got it right and probably still remember it, but it hasn\'t yet held over a long gap.');
  String get howMasteredRule => _p(
      'صمدت معك ثلاثة أسابيع أو أكثر بين المراجعات، واحتمال تذكّرها اليوم ٩٠٪ فأكثر.',
      'It has held for three weeks or more between revisions, and your chance of remembering it today is 90% or more.');
  String get howFreshRule => _p('في محفوظك، ولم تُسأل عنها بعد.', 'In your hifz, but not asked yet.');
  String get howPageRule => _p(
      'الصفحة تأخذ لون أضعف آية فيها: آية حمراء واحدة تجعل الصفحة حمراء، ولا تصير متقنة إلا إذا أُتقنت آياتها كلها.',
      'A page takes the colour of its weakest verse: one red verse makes the page red, and it is mastered only when all its verses are.');
  String get howPathTitle => _p('كيف تصير الآية متقنة', 'How a verse becomes mastered');
  String get howPathIntro => _p(
      'كل إجابة صحيحة تُبعد المراجعة التالية، لأن الحفظ يثبت بالمراجعة بعد فترة، لا بالتكرار المتتابع:',
      'Each right answer pushes the next revision further away, because memory is built by recalling after a gap, not by repeating in a row:');
  String get howStep1 => _p('أول إجابة صحيحة: ثابتة', 'First right answer: holding');
  String get howStep2 => _p('تعود بعد ٤ أيام', 'Back after 4 days');
  String get howStep3 => _p('تعود بعد ١٥ يومًا، فإن أصبت: متقنة', 'Back after 15 days; right again: mastered');
  String dayN(int d) => isAr ? 'اليوم ${number(d)}' : 'Day $d';
  String get howMistake => _p(
      'إن أخطأت تعود الآية في المراجعة نفسها، وتبدأ من جديد بفترات أقصر، فتحتاج مراجعة صحيحة إضافية حتى تُتقن.',
      'If you get it wrong, it comes back in the same session and starts again with shorter gaps, so it needs one more right review to be mastered.');
  String get howFairTitle => _p('ما يُحسب وما لا يُحسب', 'What counts and what doesn\'t');
  List<String> get howFairRules => isAr
      ? const [
          'كل تمرين يغذّي الذاكرة نفسها: مراجعة اليوم، والأخطاء، والمتشابهات، واختبار الجزء، والاستماع.',
          'تكرار الآية نفسها في اليوم نفسه لا يزيد حفظها شيئًا، لكن الخطأ فيها يُحسب دائمًا.',
          'مراجعة الآية قبل موعدها تُحسب بقدر ما انتظرت من الفترة فقط، فلا يصير التدريب اليومي إتقانًا مزيّفًا.',
          'التمرين لا يقرّب موعد المراجعة التالية أبدًا.',
          'تكتمل مراجعة اليوم حين لا يبقى ما هو مستحق، أو حين تراجع عددًا كافيًا من الآيات المختلفة؛ تكرار سورة واحدة لا يكملها.',
        ]
      : const [
          'Every exercise feeds the same memory: today\'s revision, mistakes, look-alikes, page to page, the juz test and listening.',
          'Repeating a verse on the same day adds nothing; getting it wrong always counts.',
          'Revising a verse before it is due counts only for the part of the gap you waited, so daily drilling can\'t fake mastery.',
          'A drill never brings the next revision earlier.',
          'Today\'s revision is done when nothing is due, or when you have revised enough different verses; repeating one surah doesn\'t complete it.',
        ];
  String get howDailyTitle => _p('مراجعة اليوم', 'Today\'s revision');
  String howDaily(int n) => isAr
      ? 'تبدأ بالآيات المستحقة، الأضعف أولًا، ثم آيات لم تُسأل عنها بعد، حتى نحو ${_verses(n)} بحسب هدفك اليومي (قرابة سؤالين في الدقيقة). تغيّر الهدف من الإعدادات.'
      : 'It starts with the verses that are due, weakest first, then verses not asked yet, up to about $n verses for your daily goal (roughly two questions a minute). Change the goal in Settings.';
  String get howRetentionTitle => _p('نسبة الثبات', 'The holding percentage');
  String get howRetention => _p(
      'متوسط احتمال تذكّرك لآيات محفوظك اليوم، من كل ما أجبت عنه. يرتفع كلما أصبت بعد فترة، وينخفض قليلًا كل يوم يمرّ بلا مراجعة، وينخفض فورًا مع الخطأ.',
      'The average chance that you remember the verses of your hifz today, from everything you have answered. It rises when you get verses right after a gap, drops a little each day without revision, and drops at once with a mistake.');
  String get howReadingTitle => _p('القراءة في المصحف', 'Reading in the Mushaf');
  String get howReading => _p(
      'تُحسب الصفحة مقروءة إذا بقيت عليها وقتًا يكفي لقراءتها (قرابة ١٥ حرفًا في الثانية). المرور السريع لا يُحسب. ونعدّ حروف ما قرأت، ونقدّر الحسنات بحسب الحديث:',
      'A page counts as read if you stay on it long enough to read it (about 15 letters a second). Swiping past doesn\'t count. We count the letters you read and estimate the reward from the hadith:');
  String get hasanatHadith =>
      '«مَنْ قَرَأَ حَرْفًا مِنْ كِتَابِ اللَّهِ فَلَهُ بِهِ حَسَنَةٌ، وَالْحَسَنَةُ بِعَشْرِ أَمْثَالِهَا»';
  String get hasanatSource => _p('رواه الترمذي (٢٩١٠) وقال: حسن صحيح', 'At-Tirmidhi (2910), graded hasan sahih');
  String get hasanatNote => _p(
      'العدد تقريبي للتشجيع فقط، والأجر عند الله وحده.',
      'The number is an estimate for encouragement only; the reward is with Allah alone.');

  // ---- Reading stats ----
  String get readingTitle => _p('القراءة', 'Reading');
  String get pagesReadStat => _p('صفحة مقروءة', 'pages read');
  String get lettersStat => _p('حرف', 'letters');
  String get hasanatStat => _p('حسنة تقريبًا', 'hasanat, est.');
  String get minutesStat => _p('دقيقة في المصحف', 'minutes in the Mushaf');
  String readingToday(int pages) => isAr
      ? 'اليوم: ${number(pages)} ${pages == 1 ? 'صفحة' : 'صفحات'}'
      : 'Today: $pages ${pages == 1 ? 'page' : 'pages'}';
  String compact(int n) {
    if (n >= 1000000) return isAr ? '${number((n / 1000000).round())} مليون' : '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 10000) return isAr ? '${number((n / 1000).round())} ألف' : '${(n / 1000).round()}k';
    return number(n);
  }

  String get pagesChanged => _p('صفحات تغيّر لونها', 'Pages that changed colour');
  String get offlineOffer => _p(
      'لتقليب أسرع: احفظ صفحات المصحف كلها على هاتفك (قرابة ٢١٠ م.ب، مرة واحدة).',
      'For instant page turns, save the whole Mushaf on your phone (about 210 MB, once).');
  String get recitationOptions => _p('خيارات التلاوة', 'Recitation options');
  String rangeFromTo(int surah, int a, int b) => isAr
      ? '${surahName(surah)}: من الآية ${number(a)} إلى ${number(b)}'
      : '${surahName(surah)}: verses $a to $b';
  String get rangeThisVerse => _p('هذه الآية', 'This verse');
  String get rangeFive => _p('خمس آيات', 'Five verses');
  String get rangeTen => _p('عشر آيات', 'Ten verses');
  String get rangeSurah => _p('السورة كلها', 'Whole surah');
  String get rangeRounds => _p('كرّر المقطع', 'Repeat the stretch');
  String get widgetRetention => _p('ثبات الحفظ', 'Hifz holding');
  String get widgetWeakTitle => _p('سور تحتاج مراجعة', 'Surahs to revise');
  String get widgetWeakEmpty => _p('حفظك ثابت، ما شاء الله', 'Your hifz is holding');
  String get groupHifz => _p('الحفظ', 'Hifz');
  String get groupTest => _p('اختبر نفسك', 'Test yourself');
  String get groupListen => _p('الاستماع', 'Listening');
  String get goToTitle => _p('انتقل إلى', 'Go to');
  String get searchVerses => _p('ابحث في الآيات', 'Search verses');
  String versesOf(int s) => isAr ? 'آيات ${surahName(s)}' : 'Verses of ${surahName(s)}';
  String get lensLegend => _p(
      'عدسة الحفظ: الأحمر يحتاج مراجعة، والأخضر الفاتح ثابت، والغامق متقن.',
      'Memory lens: red needs work, light green holds, dark green is mastered.');
  String get lensName => _p('عدسة الحفظ', 'Memory lens');
  String get closeReader => _p('خروج', 'Close');
  String get coloursShort => _p('ألوان الحفظ', 'Memory colours');
}

