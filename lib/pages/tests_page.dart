import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/strings.dart';
import '../core/theme.dart';
import '../data/quran_source.dart';
import '../models/parcel.dart';
import '../models/portion.dart';
import '../models/question.dart';
import '../models/verse_ref.dart';
import '../services/parcel_builder.dart';
import '../services/sharing.dart';
import '../state/app_state.dart';
import '../widgets/ask.dart';
import '../widgets/aura.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/mark.dart';
import '../widgets/portion_picker.dart';
import 'quiz_page.dart';
import 'reader_goto_page.dart';
import 'settings_page.dart' show openTaahadFile;

const _mist = Color(0xFFEAF6F4);

/// Asks for the user's name and keeps it. Null when they close the box.
Future<String?> askName(BuildContext context) async {
  final state = context.read<AppState>();
  final t = state.t;
  final ctrl = TextEditingController(text: state.userName);
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => BrandDialog(
      title: t.nameTitle,
      body: t.nameHint,
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text(t.save)),
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
      ],
      child: TextField(
        controller: ctrl,
        autofocus: true,
        maxLength: Parcel.nameMax,
        textAlign: TextAlign.center,
        decoration: InputDecoration(hintText: t.yourName, counterText: ''),
      ),
    ),
  );
  if (name != null) await state.setUserName(name);
  return name;
}

/// The name for what is about to be sent: asked for once.
Future<String?> _nameToSend(BuildContext context) async {
  final name = context.read<AppState>().userName;
  return name.isEmpty ? askName(context) : name;
}

/// «وفي ذلك فليتنافس المتنافسون»: the spirit of the whole thing, always read
/// from the app's own Mushaf text.
class CompeteVerse extends StatelessWidget {
  const CompeteVerse({super.key, required this.color, this.size = 22});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final words = QuranSource.verse(83, 26).split(' ');
    return Column(
      children: [
        // No brackets: phones and browsers draw this font's pair in opposite
        // directions, and the surah's name below already says what it is.
        Text(words.sublist(words.length - 4).join(' '),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: AppTheme.quran(context, size: size, color: color)),
        Text(t.surahName(83),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: color.withAlpha(190))),
      ],
    );
  }
}

/// Prepare a test for a friend, open one, and see what has arrived.
class TestsPage extends StatelessWidget {
  const TestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final list = state.parcels;
    return PushedPage(
      title: t.testsTitle,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Gap.radius),
          child: BrandPattern(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: Gap.xl, vertical: Gap.xl),
              child: SizedBox(
                width: double.infinity,
                child: CompeteVerse(color: _mist, size: 23),
              ),
            ),
          ),
        ),
        const SizedBox(height: Gap.l),
        Text(t.testsIntro,
            style: theme.textTheme.bodyLarge?.copyWith(color: p.muted)),
        const SizedBox(height: Gap.xl),
        FilledButton(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const PreparePage())),
          child: Text(t.prepareTest),
        ),
        const SizedBox(height: Gap.s),
        OutlinedButton(
          onPressed: () => openTaahadFile(context),
          child: Text(t.openTest),
        ),
        SectionLabel(t.received),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
            child: Text(t.noneReceived,
                style: theme.textTheme.bodyMedium?.copyWith(color: p.muted)),
          )
        else
          ListGroup(children: [
            for (final (parcel, result) in list)
              ListRow(
                icon: parcel.questions.isEmpty
                    ? Icons.verified_outlined
                    : Icons.mail_outline_rounded,
                title: parcel.questions.isEmpty
                    ? t.resultFrom(parcel.from)
                    : t.testFrom(parcel.from),
                subtitle: parcel.questions.isEmpty
                    ? t.correctOf(parcel.reply!.right, parcel.reply!.total)
                    : result == null
                        ? t.questionsLine(parcel.questions.length)
                        : '${t.alreadySolved}: ${t.correctOf(result.right, result.total)}',
                end: 2, // the cross sits 14px inside its button
                trailing: SizedBox.square(
                  dimension: 40,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: t.remove,
                    icon: Icon(Icons.close_rounded, size: 20, color: p.muted),
                    onPressed: () async {
                      await state.removeParcel(parcel.id);
                      if (!context.mounted) return;
                      notify(ScaffoldMessenger.of(context), t.removedNote,
                          action: t.undo,
                          onAction: () =>
                              state.keepParcel(parcel, result: result));
                    },
                  ),
                ),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => result == null || parcel.reply != null
                        ? ParcelPage(parcel: parcel)
                        : ParcelResultPage(parcel: parcel, result: result))),
              ),
          ]),
      ],
    );
  }
}

// ---------------------------------------------------------------- prepare

enum _Scope { own, choose, pages }

/// Three steps: what it covers, the questions, and the words with them.
class PreparePage extends StatefulWidget {
  const PreparePage({super.key, this.reply, this.demoStep = 0});

  /// A test in return: how the user did in the one they were sent.
  final ParcelResult? reply;

  /// Demo mode only: open at this step.
  final int demoStep;

  @override
  State<PreparePage> createState() => _PreparePageState();
}

class _PreparePageState extends State<PreparePage> {
  final _builder = ParcelBuilder();
  var _step = 0;
  var _scope = _Scope.choose;
  var _portion = const Portion();
  final _from = TextEditingController(), _to = TextEditingController();
  var _count = 10;

  var _questions = <ParcelQuestion>[];
  int? _open;

  /// What the questions were made from, so going back and forth keeps them.
  String _madeFrom = '';
  String _id = Parcel.newId();

  late final Strings _t = context.read<AppState>().t;
  late final _intro = TextEditingController(
      text: widget.reply == null ? _t.introDefault : _t.introBack);
  late final _good = TextEditingController(text: _t.goodDefault);
  late final _more = TextEditingController(text: _t.moreDefault);

  static final _types = QuestionType.daily.toSet();

  @override
  void initState() {
    super.initState();
    if (widget.demoStep > 0) {
      _scope = _Scope.own;
      _questions = _builder.make(_verses()!, _count, _types);
      _step = widget.demoStep;
    }
  }

  @override
  void dispose() {
    for (final c in [_from, _to, _intro, _good, _more]) {
      c.dispose();
    }
    super.dispose();
  }

  static int? _page(String s) {
    final n = int.tryParse(s.trim().split('').map((c) {
      final i = '٠١٢٣٤٥٦٧٨٩'.indexOf(c);
      return i < 0 ? c : '$i';
    }).join());
    return n == null || n < 1 || n > QuranSource.pageCount ? null : n;
  }

  /// The verses to ask about; null when the pages make no sense.
  List<VerseRef>? _verses() {
    switch (_scope) {
      case _Scope.own:
        return context.read<AppState>().portionVerses;
      case _Scope.choose:
        return _portion.expand();
      case _Scope.pages:
        final a = _page(_from.text), b = _page(_to.text);
        if (a == null || b == null) return null;
        return [
          for (var i = a < b ? a : b; i <= (a < b ? b : a); i++)
            for (final v in QuranSource.versesOnPage(i)) VerseRef(v[0], v[1])
        ];
    }
  }

  void _say(String s) => notify(ScaffoldMessenger.of(context), s);

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      final v = _verses();
      if (v == null) return _say(_t.pagesWrong);
      if (v.isEmpty) return _say(_t.pickSomething);
      final key = '$_scope $_count ${v.length} ${v.first} ${v.last} '
          '${Object.hashAll(v)}';
      if (key != _madeFrom) {
        _questions = _builder.make(v, _count, _types);
        _madeFrom = key;
        _open = null;
      }
    } else {
      if (_questions.isEmpty) return _say(_t.atLeastOne);
      _questions = _builder.settle(_questions);
      _id = Parcel.newId();
    }
    setState(() => _step++);
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step--);
    }
  }

  void _swap(int i) {
    final old = _questions[i];
    // Another verse from the same choice; else another question on this one.
    final used = {for (final q in _questions) q.verse};
    final others =
        (_verses() ?? const <VerseRef>[]).where((v) => !used.contains(v));
    final made = _builder.make(others, 1, _types).firstOrNull ??
        _builder.one(old.verse, _types.difference({QuestionType.whichSurah}),
            notThis: old.type);
    if (made != null) setState(() => _questions[i] = made);
  }

  Future<void> _add() async {
    if (_questions.length >= Parcel.maxQuestions) return;
    final start = _questions.lastOrNull?.verse.surah ??
        _verses()?.firstOrNull?.surah ??
        1;
    final r = await Navigator.of(context).push<(int, VerseRef?)>(
        MaterialPageRoute(
            builder: (_) => ReaderGoToPage(surah: start, exact: true)));
    if (r == null || !mounted) return;
    final v = r.$2 ??
        VerseRef(QuranSource.versesOnPage(r.$1).first[0],
            QuranSource.versesOnPage(r.$1).first[1]);
    final q =
        _builder.one(v, _types.difference({QuestionType.whichSurah}));
    if (q == null) return _say(_t.noQuestionFits);
    setState(() {
      _questions.add(q);
      _open = _questions.length - 1;
    });
  }

  Parcel _parcel(String name) => Parcel(
        id: _id,
        from: name,
        at: DateTime.now(),
        questions: _questions,
        intro: Parcel.clean(_intro.text, Parcel.messageMax),
        good: Parcel.clean(_good.text, Parcel.messageMax),
        more: Parcel.clean(_more.text, Parcel.messageMax),
        reply: widget.reply?.named(name),
      );

  void _try() {
    final parcel = _parcel(context.read<AppState>().userName);
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ParcelPage(parcel: parcel, trying: true)));
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final name = await _nameToSend(context);
    if (name == null) return;
    await Sharing.shareJson(_parcel(name).toJson(), 'taahad-test.json',
        text: _t.parcelText(name));
  }

  @override
  Widget build(BuildContext context) {
    context.watch<AppState>();
    final (title, hint) = switch (_step) {
      0 => (_t.prepareStep1, _t.prepareStep1Hint),
      1 => (_t.prepareStep2, _t.prepareStep2Hint),
      _ => (_t.prepareStep3, _t.prepareStep3Hint),
    };
    final theme = Theme.of(context);
    final p = Palette.of(context);
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did) _back();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const PageBack(),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(top: Gap.s),
                        child: Text(_t.stepOf(_step + 1, 3),
                            style: theme.textTheme.bodySmall),
                      ),
                    ]),
                    const SizedBox(height: Gap.xs),
                    Text(title, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: Gap.xs),
                    Text(hint,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: p.muted)),
                    const SizedBox(height: Gap.l),
                  ],
                ),
              ),
              Expanded(
                child: switch (_step) {
                  0 => _scopeStep(),
                  1 => _questionsStep(),
                  _ => _wordsStep(),
                },
              ),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_step == 0) ...[
                  Text(_t.howMany, style: theme.textTheme.labelMedium),
                  const SizedBox(height: Gap.s),
                  _Segments(
                    labels: [for (final n in _counts) _t.number(n)],
                    selected: _counts.indexOf(_count),
                    onTap: (i) => setState(() => _count = _counts[i]),
                  ),
                  const SizedBox(height: Gap.m),
                ],
                FilledButton(
                  onPressed: _step == 2 ? _send : _next,
                  child: Text(_step == 2 ? _t.sendTest : _t.next),
                ),
                if (_step == 2)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.xs),
                    child:
                        TextButton(onPressed: _try, child: Text(_t.preview)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _counts = [5, 10, 15, 20];

  Widget _scopeStep() {
    final state = context.read<AppState>();
    final theme = Theme.of(context);
    final p = Palette.of(context);
    final scopes = [
      _Scope.choose,
      _Scope.pages,
      if (!state.portion.isEmpty) _Scope.own,
    ];
    Widget field(TextEditingController c, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: Gap.xs),
              TextField(
                controller: c,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 3,
                style: theme.textTheme.titleLarge,
                decoration: InputDecoration(
                    counterText: '',
                    hintText: _t.number(c == _from ? 582 : 604)),
              ),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: _Segments(
            labels: [
              for (final s in scopes)
                switch (s) {
                  _Scope.own => _t.myOwn,
                  _Scope.choose => _t.bySelection,
                  _Scope.pages => _t.byPages,
                }
            ],
            selected: scopes.indexOf(_scope),
            onTap: (i) => setState(() => _scope = scopes[i]),
          ),
        ),
        Expanded(
          child: switch (_scope) {
            _Scope.own => Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Panel(
                    child: Row(
                      children: [
                        DiamondDot(p.accent),
                        const SizedBox(width: Gap.m),
                        Expanded(
                          child: Text(
                              _t.versesSelected(state.portionVerses.length),
                              style: theme.textTheme.titleMedium),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            _Scope.choose => PortionPicker(
                initial: _portion, onChanged: (v) => _portion = v),
            _Scope.pages => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Gap.page),
                child: Row(
                  children: [
                    field(_from, _t.fromPage),
                    const SizedBox(width: Gap.m),
                    field(_to, _t.toPage),
                  ],
                ),
              ),
          },
        ),
      ],
    );
  }

  Widget _questionsStep() {
    final surahs = {for (final q in _questions) q.verse.surah};
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
      children: [
        for (final (i, pq) in _questions.indexed)
          if (ParcelBuilder.open(pq, surahs) case final q?)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.s),
              child: _QuestionCard(
                number: i + 1,
                question: q,
                open: _open == i,
                onTap: () => setState(() => _open = _open == i ? null : i),
                onSwap: () => _swap(i),
                onRemove: () => setState(() {
                  _questions.removeAt(i);
                  _open = null;
                }),
              ),
            ),
        if (_questions.length < Parcel.maxQuestions) ...[
          const SizedBox(height: Gap.xs),
          OutlinedButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(_t.addVerse),
          ),
        ],
      ],
    );
  }

  Widget _wordsStep() {
    Widget field(String label, TextEditingController c) => Padding(
          padding: const EdgeInsets.only(bottom: Gap.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: Gap.s),
              TextField(
                controller: c,
                minLines: 2,
                maxLines: 5,
                maxLength: Parcel.messageMax,
                style: Theme.of(context).textTheme.bodyLarge,
                decoration: const InputDecoration(counterText: ''),
              ),
            ],
          ),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
      children: [
        if (widget.reply != null) ...[
          Text(_t.cardIncluded, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: Gap.l),
        ],
        field(_t.beforeIt, _intro),
        field(_t.ifMost, _good),
        field(_t.ifMore, _more),
      ],
    );
  }
}

/// A few choices side by side, one of them on.
class _Segments extends StatelessWidget {
  const _Segments(
      {required this.labels, required this.selected, required this.onTap});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: p.sunken, borderRadius: BorderRadius.circular(Gap.radiusSmall)),
      child: Row(
        children: [
          for (final (i, l) in labels.indexed)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: Material(
                  color: i == selected ? p.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(Gap.radiusSmall - 4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Gap.radiusSmall - 4),
                    onTap: () => onTap(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Text(l,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
                              ?.copyWith(
                                  color:
                                      i == selected ? p.accent : p.muted)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One question as its maker sees it: a tap shows the choices.
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
    required this.open,
    required this.onTap,
    required this.onSwap,
    required this.onRemove,
  });
  final int number;
  final Question question;
  final bool open;
  final VoidCallback onTap, onSwap, onRemove;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final t = state.t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final q = question;
    Widget action(IconData icon, String label, VoidCallback onTap) => SizedBox(
          width: 40,
          height: 40,
          child: IconButton(
            padding: EdgeInsets.zero,
            tooltip: label,
            onPressed: onTap,
            icon: Icon(icon, size: 20, color: p.muted),
          ),
        );
    return Panel(
      padding: const EdgeInsetsDirectional.fromSTEB(Gap.l, Gap.s, 2, Gap.l),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${t.number(number)}. ${t.questionTitle(q.type)}',
                    style: theme.textTheme.titleMedium),
              ),
              action(Icons.autorenew_rounded, t.swap, onSwap),
              action(Icons.close_rounded, t.remove, onRemove),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: Gap.l - 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(t.verseRef(q.anchor), style: theme.textTheme.bodySmall),
                const SizedBox(height: Gap.xs),
                if (q.page == null)
                  Text(q.prompt,
                      maxLines: open ? null : 2,
                      overflow: open ? null : TextOverflow.ellipsis,
                      textDirection: TextDirection.rtl,
                      style: AppTheme.quran(context, size: 19))
                else
                  Text(t.pageLabel(q.page!), style: theme.textTheme.bodyLarge),
                if (open)
                  for (final (i, o) in q.options.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.s),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 9),
                            child: DiamondDot(
                                i == q.correctIndex ? p.accent : p.linkOff),
                          ),
                          const SizedBox(width: Gap.s),
                          Expanded(
                            child: Text(
                                q.optionsAreSurahs
                                    ? t.surahName(int.parse(o))
                                    : o,
                                textDirection: q.optionsAreSurahs
                                    ? null
                                    : TextDirection.rtl,
                                style: q.optionsAreSurahs
                                    ? theme.textTheme.titleMedium
                                    : AppTheme.quran(context,
                                        size: 17,
                                        color: i == q.correctIndex
                                            ? null
                                            : p.muted)),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- opening

/// What a friend sent: their test, the result of yours, or both.
class ParcelPage extends StatelessWidget {
  const ParcelPage({super.key, required this.parcel, this.trying = false});
  final Parcel parcel;

  /// The maker looking at their own test: nothing is kept.
  final bool trying;

  void _start(BuildContext context) {
    final state = context.read<AppState>();
    final qs = ParcelBuilder.openAll(parcel.questions);
    if (qs.isEmpty) {
      notify(ScaffoldMessenger.of(context), state.t.notTaahadFile);
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => QuizPage(
        questions: qs,
        record: !trying,
        onDone: (answers) {
          final result = ParcelResult(
              testId: parcel.id,
              by: state.userName,
              marks: [
                for (final a in answers) (a.question.anchor, a.isCorrect)
              ]);
          if (!trying) state.keepParcel(parcel, result: result);
          return ParcelResultPage(
              parcel: parcel, result: result, trying: trying);
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) =>
      parcel.reply == null || trying ? _invite(context) : _reply(context);

  /// A test: the brand's green, their name and their words.
  Widget _invite(BuildContext context) {
    final t = context.watch<AppState>().t;
    final theme = Theme.of(context);
    return BrandCover(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                      Gap.xxl, Gap.xxl * 2, Gap.xxl, Gap.xl),
                  child: Column(
                    children: [
                      // Two people, two dots: apart until the test is done.
                      const TaahadMark(
                          from: 0,
                          closeness: 0.45,
                          apart: 2.4,
                          width: 220,
                          ink: MarkInk.reverse,
                          duration: Duration(milliseconds: 1200)),
                      const SizedBox(height: Gap.xl),
                      Text(t.preparedForYou(parcel.from),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium
                              ?.copyWith(color: Colors.white)),
                      const SizedBox(height: Gap.xs),
                      Text(t.questionsLine(parcel.questions.length),
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: _mist.withAlpha(205))),
                      if (parcel.intro.isNotEmpty) ...[
                        const SizedBox(height: Gap.xl),
                        _Words(parcel.intro, onCover: true),
                      ],
                      const SizedBox(height: Gap.xxl),
                      const CompeteVerse(color: _mist, size: 21),
                    ],
                  ),
                ),
              ),
              const _CoverClose(),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
            child: FilledButton(
              style: coverButton,
              onPressed: () => _start(context),
              child: Text(t.bismillahStart),
            ),
          ),
        ),
      ),
    );
  }

  /// How they did in your test, their words, and their test if they made one.
  Widget _reply(BuildContext context) {
    final t = context.watch<AppState>().t;
    final hasTest = parcel.questions.isNotEmpty;
    final solved = context
        .watch<AppState>()
        .parcels
        .where((e) => e.$1.id == parcel.id)
        .firstOrNull
        ?.$2;
    return Aura(
      strength: 0.8,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
            children: [
              const PageBack(),
              PageHeader(title: t.solvedYours(parcel.from)),
              ResultCard(result: parcel.reply!),
              if (parcel.intro.isNotEmpty) ...[
                const SizedBox(height: Gap.l),
                _Words(parcel.intro, from: t.saysTo(parcel.from)),
              ],
              if (hasTest) ...[
                const SizedBox(height: Gap.xl),
                Center(
                    child: CompeteVerse(
                        color: Palette.of(context).headline, size: 20)),
              ],
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.m),
            child: hasTest
                ? FilledButton(
                    onPressed: solved == null
                        ? () => _start(context)
                        : () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ParcelResultPage(
                                parcel: parcel, result: solved))),
                    child: Text(solved == null ? t.startTheirs : t.seeResults))
                : FilledButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                            builder: (_) => const PreparePage())),
                    child: Text(t.sendTestBack(parcel.from))),
          ),
        ),
      ),
    );
  }
}

/// Someone's own words, set apart from the app's.
class _Words extends StatelessWidget {
  const _Words(this.text, {this.from, this.onCover = false});
  final String text;
  final String? from;
  final bool onCover;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Gap.l),
      decoration: BoxDecoration(
        color: onCover ? Colors.white.withAlpha(22) : p.accentSoft.withAlpha(150),
        borderRadius: BorderRadius.circular(Gap.radiusButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (from != null) ...[
            Text(from!,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: onCover ? _mist.withAlpha(200) : null)),
            const SizedBox(height: Gap.xs),
          ],
          Text(text,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(height: 1.75, color: onCover ? _mist : p.ink)),
        ],
      ),
    );
  }
}

class _CoverClose extends StatelessWidget {
  const _CoverClose();

  @override
  Widget build(BuildContext context) => PositionedDirectional(
        top: Gap.s,
        start: Gap.page - 13,
        child: SizedBox.square(
          dimension: 40,
          child: InkResponse(
            onTap: () => Navigator.of(context).maybePop(),
            radius: 22,
            child: const Icon(Icons.close_rounded, color: _mist),
          ),
        ),
      );
}

// ---------------------------------------------------------------- result

/// How someone did: their name, the score, the chain, and what to revisit.
/// The same card is seen by both.
class ResultCard extends StatelessWidget {
  const ResultCard({super.key, required this.result});
  final ParcelResult result;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final missed = [
      for (final (v, ok) in result.marks)
        if (!ok) v
    ]..sort((a, b) =>
        a.surah != b.surah ? a.surah - b.surah : a.ayah - b.ayah);
    return Panel(
      color: p.surface,
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                    result.by.isEmpty ? t.resultCard : t.resultFrom(result.by),
                    style: theme.textTheme.labelMedium),
              ),
              Wordmark(width: 44, latin: !t.isAr, color: p.headline),
            ],
          ),
          const SizedBox(height: Gap.s),
          Text(t.correctOf(result.right, result.total),
              style: theme.textTheme.titleLarge),
          const SizedBox(height: Gap.l),
          Chain(
            count: result.total,
            maxHeight: 56,
            done: {
              for (final (i, m) in result.marks.indexed)
                if (m.$2) i
            },
          ),
          if (missed.isNotEmpty) ...[
            const SizedBox(height: Gap.l),
            Text(t.revisitThese, style: theme.textTheme.labelMedium),
            const SizedBox(height: Gap.xs),
            for (final v in missed.take(6))
              Text(t.verseRef(v), style: theme.textTheme.bodyMedium),
            if (missed.length > 6)
              Text('+ ${t.number(missed.length - 6)}',
                  style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

/// After a friend's test: their word that fits, the card, and two ways to
/// answer. Mostly right: the dots meet on green. Otherwise: a calm light
/// page with the dots on their way, never red.
class ParcelResultPage extends StatelessWidget {
  const ParcelResultPage(
      {super.key,
      required this.parcel,
      required this.result,
      this.trying = false});
  final Parcel parcel;
  final ParcelResult result;
  final bool trying;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<AppState>().t;
    final p = Palette.of(context);
    final theme = Theme.of(context);
    final most = result.most;
    final words = most ? parcel.good : parcel.more;

    final page = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              Gap.page, Gap.xxl, Gap.page, Gap.xl),
          children: [
            Center(
              child: TaahadMark(
                  from: 0,
                  closeness: most ? 1 : 0.7,
                  apart: 2.4,
                  width: 230,
                  ink: most ? MarkInk.reverse : null,
                  duration: const Duration(milliseconds: 1200)),
            ),
            const SizedBox(height: Gap.l),
            Text(most ? t.goodHeading : t.moreHeading,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(color: most ? Colors.white : null)),
            const SizedBox(height: Gap.xl),
            if (words.isNotEmpty) ...[
              _Words(words, from: t.saysTo(parcel.from), onCover: most),
              const SizedBox(height: Gap.m),
            ],
            ResultCard(result: result),
            if (!trying) ...[
              const SizedBox(height: Gap.m),
              Text(t.cardIncluded,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: most ? _mist.withAlpha(200) : p.muted)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding:
              const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.s),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: trying
                ? [
                    FilledButton(
                      style: most ? coverButton : null,
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(t.back),
                    ),
                  ]
                : [
                    FilledButton(
                      style: most ? coverButton : null,
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => PreparePage(reply: result))),
                      child: Text(t.sendTestBack(parcel.from)),
                    ),
                    const SizedBox(height: Gap.xs),
                    TextButton(
                      style: most
                          ? TextButton.styleFrom(foregroundColor: _mist)
                          : null,
                      onPressed: () => _sendResult(context),
                      child: Text(t.sendResultOnly),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor:
                              most ? _mist.withAlpha(200) : p.muted),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(t.done),
                    ),
                  ],
          ),
        ),
      ),
    );
    return most ? BrandCover(child: page) : Aura(child: page);
  }

  Future<void> _sendResult(BuildContext context) async {
    final t = context.read<AppState>().t;
    final ctrl = TextEditingController(text: t.replyDefault);
    final words = await showDialog<String>(
      context: context,
      builder: (ctx) => BrandDialog(
        title: t.sendResultOnly,
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(t.send)),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
        ],
        child: TextField(
          controller: ctrl,
          minLines: 2,
          maxLines: 5,
          maxLength: Parcel.messageMax,
          decoration: const InputDecoration(counterText: ''),
        ),
      ),
    );
    if (words == null || !context.mounted) return;
    final name = await _nameToSend(context);
    if (name == null) return;
    await Sharing.shareJson(
        Parcel(
          id: Parcel.newId(),
          from: name,
          at: DateTime.now(),
          intro: Parcel.clean(words, Parcel.messageMax),
          reply: result.named(name),
        ).toJson(),
        'taahad-result.json',
        text: t.resultText(name));
  }
}
