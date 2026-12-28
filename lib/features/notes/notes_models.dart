// Notes (جزوه): what the app reads from the backend's notes API.

String? _text(Object? v) {
  final t = (v as String?)?.trim();
  return t == null || t.isEmpty ? null : t;
}

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

class NoteAuthor {
  const NoteAuthor({required this.id, required this.displayName, this.bio});
  final String id;
  final String displayName;
  final String? bio;

  factory NoteAuthor.fromJson(Map<String, dynamic> j) =>
      NoteAuthor(id: j['id'] as String, displayName: j['displayName'] as String? ?? '', bio: _text(j['bio']));
}

class NoteProgress {
  const NoteProgress({
    required this.pretestDone,
    required this.sectionsRead,
    required this.sectionCount,
    required this.percent,
    required this.boxCount,
    this.lastSectionKey,
    this.bestExamPercent,
    this.cardsInBox,
  });

  /// The note's cards with at least one review card in the box; null from
  /// servers that don't send it.
  final int? cardsInBox;
  final bool pretestDone;
  final int sectionsRead;
  final int sectionCount;
  final int percent;
  final int boxCount;
  final String? lastSectionKey;
  final int? bestExamPercent;

  factory NoteProgress.fromJson(Map<String, dynamic> j) => NoteProgress(
        pretestDone: j['pretestDone'] as bool? ?? false,
        sectionsRead: _int(j['sectionsRead']),
        sectionCount: _int(j['sectionCount']),
        percent: _int(j['percent']),
        boxCount: _int(j['boxCount']),
        lastSectionKey: _text(j['lastSectionKey']),
        bestExamPercent: (j['bestExamPercent'] as num?)?.toInt(),
        cardsInBox: (j['cardsInBox'] as num?)?.toInt(),
      );
}

class StoreNote {
  const StoreNote({
    required this.id,
    required this.code,
    required this.title,
    required this.subject,
    required this.grade,
    required this.priceToman,
    this.listPriceToman = 0,
    required this.sectionCount,
    required this.questionCount,
    required this.cardCount,
    required this.owned,
    this.subtitle,
    this.major,
    this.coverUrl,
    this.author,
    this.progress,
    this.isExam = false,
    this.comesWithNote = false,
    this.updatedAt = '',
    this.isPackage = false,
    this.isDeck = false,
    this.package,
    this.itemIds = const [],
    this.tags = const [],
  });

  /// What the author tagged it with (newer servers only).
  final List<NoteTag> tags;

  /// Its chapter, e.g. «فصل ۱ - حرکت بر خط راست»; empty without one.
  String get chapter => tags.where((t) => t.kind == NoteTagKind.chapter).firstOrNull?.title ?? '';

  /// Cards not yet in the box; 0 when unknown.
  int get cardsLeft {
    final inBox = progress?.cardsInBox;
    if (!owned || inBox == null) return 0;
    return (cardCount - inBox).clamp(0, cardCount);
  }

  final String id;

  /// A package: notes and exam sets sold together.
  final bool isPackage;

  /// A card deck: flashcards only, no lesson pages (newer servers only).
  final bool isDeck;

  /// For a package, what it holds; null from servers without packages.
  final PackageTotals? package;

  /// For an owned package: its parts, in order (newer servers only).
  final List<String> itemIds;
  final String code;

  /// When the published note last changed, as the server sent it.
  final String updatedAt;

  /// An exam set rather than a lesson note.
  final bool isExam;

  /// An exam that only comes with buying its note.
  final bool comesWithNote;
  final String title;
  final String? subtitle;
  final String subject;
  final int grade;
  final String? major;
  final String? coverUrl;
  final int priceToman;

  /// The price before the discount, 0 when there is none (newer servers only).
  final int listPriceToman;
  final NoteAuthor? author;
  final int sectionCount;
  final int questionCount;
  final int cardCount;
  final bool owned;
  final NoteProgress? progress;

  bool get isFree => priceToman == 0;

  /// Whole percent off [listPriceToman], never rounded up; 0 without a discount.
  int get discountPercent =>
      isFree || listPriceToman <= priceToman ? 0 : (listPriceToman - priceToman) * 100 ~/ listPriceToman;

  static const fields = 'id code kind comesWithNote title subtitle subject grade major coverURL priceToman '
      'author { id displayName bio } sectionCount questionCount cardCount owned updatedAt '
      'progress { pretestDone sectionsRead sectionCount percent lastSectionKey bestExamPercent boxCount }';

  /// [fields] plus package totals; only servers with packages know them.
  static const fieldsV2 = '$fields package { notes exams decks sections questions cards separateToman } progress { cardsInBox }';

  /// [fieldsV2] plus the tags; servers before 20 Dec 2026 refuse it.
  static const fieldsV3 = '$fieldsV2 tags { kind title }';

  /// The price before a discount; servers before 28 Dec 2026 refuse it.
  static const discount = 'listPriceToman';

  factory StoreNote.fromJson(Map<String, dynamic> j) {
    final author = j['author'];
    final progress = j['progress'];
    return StoreNote(
      id: j['id'] as String,
      code: j['code'] as String? ?? '',
      title: j['title'] as String? ?? '',
      subtitle: _text(j['subtitle']),
      subject: j['subject'] as String? ?? '',
      grade: _int(j['grade']),
      major: _text(j['major']),
      coverUrl: _text(j['coverURL']),
      priceToman: _int(j['priceToman']),
      listPriceToman: _int(j['listPriceToman']),
      author: author is Map<String, dynamic> ? NoteAuthor.fromJson(author) : null,
      sectionCount: _int(j['sectionCount']),
      questionCount: _int(j['questionCount']),
      cardCount: _int(j['cardCount']),
      owned: j['owned'] as bool? ?? false,
      progress: progress is Map<String, dynamic> ? NoteProgress.fromJson(progress) : null,
      isExam: j['kind'] == 'EXAM',
      isPackage: j['kind'] == 'PACKAGE',
      isDeck: j['kind'] == 'DECK',
      tags: NoteTag.list(j['tags']),
      itemIds: [for (final id in (j['itemIDs'] as List? ?? const [])) id as String],
      package: j['package'] is Map<String, dynamic> ? PackageTotals.fromJson(j['package'] as Map<String, dynamic>) : null,
      comesWithNote: j['comesWithNote'] as bool? ?? false,
      updatedAt: j['updatedAt'] as String? ?? '',
    );
  }
}

/// What a tag says about an item. The order is the store filter's.
enum NoteTagKind {
  grade('GRADE', 'پایه'),
  major('MAJOR', 'رشته'),
  subject('SUBJECT', 'درس'),
  chapter('CHAPTER', 'فصل'),
  type('TYPE', 'نوع');

  const NoteTagKind(this.api, this.label);
  final String api;
  final String label;
}

/// A tag the author put on a note, exam set, deck or package.
class NoteTag {
  const NoteTag(this.kind, this.title);
  final NoteTagKind kind;
  final String title;

  Map<String, dynamic> toJson() => {'kind': kind.api, 'title': title};

  /// Kinds this build doesn't know are left out.
  static List<NoteTag> list(Object? json) => [
        for (final t in (json as List? ?? const []))
          if (t is Map<String, dynamic>)
            for (final k in NoteTagKind.values)
              if (k.api == t['kind']) NoteTag(k, t['title'] as String? ?? ''),
      ];

  @override
  bool operator ==(Object other) => other is NoteTag && other.kind == kind && other.title == title;

  @override
  int get hashCode => Object.hash(kind, title);
}

/// What a package holds, counted over its parts.
class PackageTotals {
  const PackageTotals({this.notes = 0, this.exams = 0, this.decks = 0, this.sections = 0, this.questions = 0, this.cards = 0, this.separateToman = 0});
  final int notes;
  final int exams;
  final int decks;
  final int sections;
  final int questions;
  final int cards;

  /// The parts sold alone, together; 0 when some are only sold in packages.
  final int separateToman;

  factory PackageTotals.fromJson(Map<String, dynamic> j) => PackageTotals(
        notes: _int(j['notes']),
        exams: _int(j['exams']),
        decks: _int(j['decks']),
        sections: _int(j['sections']),
        questions: _int(j['questions']),
        cards: _int(j['cards']),
        separateToman: _int(j['separateToman']),
      );
}

/// One of a note's cards in the "which go into your box" pick.
class NoteCardPick {
  const NoteCardPick({
    required this.key,
    required this.sectionKey,
    required this.sectionTitle,
    required this.kind,
    required this.front,
    required this.back,
    required this.inBox,
    this.frontImageUrl,
    this.backImageUrl,
    this.masks = const [],
  });
  final String key;
  final String sectionKey;
  final String sectionTitle;
  final String kind;
  final String front;
  final String back;
  final bool inBox;

  /// The card's pictures; null in store previews and from older servers.
  final String? frontImageUrl;
  final String? backImageUrl;

  /// A picture card's hidden places.
  final List<ReviewMask> masks;

  /// A picture card with its picture here, not just the text about it.
  bool get isPicture => kind == 'occlusion' && frontImageUrl != null;

  NoteCardPick withInBox(bool v) => NoteCardPick(
        key: key,
        sectionKey: sectionKey,
        sectionTitle: sectionTitle,
        kind: kind,
        front: front,
        back: back,
        inBox: v,
        frontImageUrl: frontImageUrl,
        backImageUrl: backImageUrl,
        masks: masks,
      );

  factory NoteCardPick.fromJson(Map<String, dynamic> j) => NoteCardPick(
        key: j['key'] as String,
        sectionKey: j['sectionKey'] as String? ?? '',
        sectionTitle: j['sectionTitle'] as String? ?? '',
        kind: j['kind'] as String? ?? 'basic',
        front: j['front'] as String? ?? '',
        back: j['back'] as String? ?? '',
        inBox: j['inBox'] as bool? ?? false,
        frontImageUrl: _text(j['frontImageURL']),
        backImageUrl: _text(j['backImageURL']),
        masks: [
          for (final m in (j['masks'] as List? ?? const []))
            if (m is Map<String, dynamic>) ReviewMask.fromJson(m),
        ],
      );
}

/// A question's pointer into a note section the student owns.
class NoteSectionLink {
  const NoteSectionLink({required this.noteId, required this.noteTitle, required this.sectionKey, required this.sectionTitle});
  final String noteId;
  final String noteTitle;
  final String sectionKey;
  final String sectionTitle;

  static NoteSectionLink? fromJson(Object? j) => j is Map<String, dynamic>
      ? NoteSectionLink(
          noteId: j['noteID'] as String? ?? '',
          noteTitle: j['noteTitle'] as String? ?? '',
          sectionKey: j['sectionKey'] as String? ?? '',
          sectionTitle: j['sectionTitle'] as String? ?? '',
        )
      : null;
}

class NoteSection {
  const NoteSection({required this.key, required this.title, required this.free, required this.read, required this.locked, this.chapter = ''});
  final String key;
  final String title;
  final bool free;
  final bool read;
  final bool locked;

  /// A binder note (chapters → topics): the title of this topic's chapter; '' otherwise.
  final String chapter;

  factory NoteSection.fromJson(Map<String, dynamic> j) => NoteSection(
        key: j['key'] as String,
        title: j['title'] as String? ?? '',
        free: j['free'] as bool? ?? false,
        read: j['read'] as bool? ?? false,
        locked: j['locked'] as bool? ?? true,
        chapter: (j['chapter'] as String? ?? '').trim(),
      );
}

class NoteRunSummary {
  const NoteRunSummary({required this.correct, required this.wrong, required this.skipped});
  final int correct;
  final int wrong;
  final int skipped;
  int get total => correct + wrong + skipped;
  int get percent => total == 0 ? 0 : (correct * 100 / total).round();

  factory NoteRunSummary.fromJson(Map<String, dynamic> j) => NoteRunSummary(correct: _int(j['correct']), wrong: _int(j['wrong']), skipped: _int(j['skipped']));
}

class NoteDetail {
  const NoteDetail({
    required this.note,
    required this.sections,
    required this.pretestCount,
    required this.examCount,
    required this.examMinutes,
    required this.practiceCount,
    required this.hasRecap,
    this.description,
    this.lastPretest,
    this.lastExam,
    this.packages = const [],
    this.items = const [],
    this.cardPreview = const [],
    this.samples = const [],
    this.cardSamples = const [],
  });

  final StoreNote note;

  /// For a deck, or a package with decks, not owned yet: a few whole cards of
  /// each deck, answers and pictures included. Empty from an older server.
  final List<NoteSample> cardSamples;

  /// For a package or exam set not owned yet: what to look at first.
  final List<NoteSample> samples;

  /// For a card deck: its first cards (backs only once owned).
  final List<NoteCardPick> cardPreview;

  /// Packages on sale that hold this note or exam set.
  final List<StoreNote> packages;

  /// For a package: its parts on sale, in order.
  final List<StoreNote> items;
  final String? description;
  final List<NoteSection> sections;
  final int pretestCount;
  final int examCount;
  final int examMinutes;
  final int practiceCount;
  final bool hasRecap;
  final NoteRunSummary? lastPretest;
  final NoteRunSummary? lastExam;

  bool get pretestPending => pretestCount > 0 && !(note.progress?.pretestDone ?? false);

  /// Where "continue" goes: the last opened section, else the first unread.
  NoteSection? get nextSection {
    if (sections.isEmpty) return null;
    final last = note.progress?.lastSectionKey;
    final lastIndex = sections.indexWhere((s) => s.key == last);
    if (lastIndex >= 0 && !sections[lastIndex].read) return sections[lastIndex];
    return sections.firstWhere((s) => !s.read, orElse: () => sections[lastIndex >= 0 ? lastIndex : 0]);
  }

  static String query = '''
query NoteDetail(\$id: ID!) {
  noteDetail(id: \$id) {
    note { ${StoreNote.fields} }
    description sections { key title free read locked }
    pretestCount examCount examMinutes practiceCount hasRecap
    lastPretest { correct wrong skipped } lastExam { correct wrong skipped }
  }
}''';

  /// [query] with packages; servers without them refuse it.
  static String queryV2 = '''
query NoteDetail(\$id: ID!) {
  noteDetail(id: \$id) {
    note { ${StoreNote.fieldsV2} }
    description sections { key title free read locked }
    pretestCount examCount examMinutes practiceCount hasRecap
    lastPretest { correct wrong skipped } lastExam { correct wrong skipped }
    packages { ${StoreNote.fieldsV2} } items { ${StoreNote.fieldsV2} }
    cardPreview { key sectionKey sectionTitle kind front back }
  }
}''';

  /// [queryV2] with each section's chapter (binder notes); older servers refuse it.
  static String queryV3 = queryV2.replaceFirst('sections { key title free read locked }', 'sections { key title free read locked chapter }');

  /// [queryV3] with tags and samples; servers before 20 Dec 2026 refuse it.
  static String queryV4 = queryV3.replaceAll(StoreNote.fieldsV2, StoreNote.fieldsV3).replaceFirst('cardPreview {', '''samples {
      noteID kind title sectionKey sectionTitle total
      questions { ${NoteQuestion.fields} }
      cards { key sectionKey sectionTitle kind front back }
    }
    cardPreview {''');

  /// [queryV4] with whole sample cards; servers before 28 Dec 2026 refuse it.
  static String queryV5 = queryV4.replaceFirst('cardPreview {', '''cardSamples {
      noteID kind title total
      cards { key sectionKey sectionTitle kind front back frontImageURL backImageURL masks { x y w h target label } }
    }
    cardPreview {''');

  /// [queryV5] with the price before a discount; servers before 28 Dec 2026
  /// refuse it.
  static String queryV6 = queryV5.replaceAll(StoreNote.fieldsV3, '${StoreNote.fieldsV3} ${StoreNote.discount}');

  /// A binder note: its sections grouped by chapter, in order. Null when no
  /// section has a chapter (a note of one topic).
  List<({String chapter, List<int> sections})>? get chapters {
    if (!sections.any((s) => s.chapter.isNotEmpty)) return null;
    final out = <({String chapter, List<int> sections})>[];
    for (var i = 0; i < sections.length; i++) {
      final c = sections[i].chapter;
      if (out.isEmpty || out.last.chapter != c) out.add((chapter: c, sections: <int>[]));
      out.last.sections.add(i);
    }
    return out;
  }

  factory NoteDetail.fromJson(Map<String, dynamic> j) {
    final pre = j['lastPretest'];
    final exam = j['lastExam'];
    return NoteDetail(
      note: StoreNote.fromJson(j['note'] as Map<String, dynamic>),
      description: _text(j['description']),
      sections: [
        for (final s in (j['sections'] as List? ?? const []))
          if (s is Map<String, dynamic>) NoteSection.fromJson(s),
      ],
      pretestCount: _int(j['pretestCount']),
      examCount: _int(j['examCount']),
      examMinutes: _int(j['examMinutes']),
      practiceCount: _int(j['practiceCount']),
      hasRecap: j['hasRecap'] as bool? ?? false,
      lastPretest: pre is Map<String, dynamic> ? NoteRunSummary.fromJson(pre) : null,
      lastExam: exam is Map<String, dynamic> ? NoteRunSummary.fromJson(exam) : null,
      packages: _notes(j['packages']),
      items: _notes(j['items']),
      cardPreview: [
        for (final c in (j['cardPreview'] as List? ?? const []))
          if (c is Map<String, dynamic>) NoteCardPick.fromJson(c),
      ],
      samples: [
        for (final s in (j['samples'] as List? ?? const []))
          if (s is Map<String, dynamic>) NoteSample.fromJson(s),
      ],
      cardSamples: [
        for (final s in (j['cardSamples'] as List? ?? const []))
          if (s is Map<String, dynamic>) NoteSample.fromJson(s),
      ],
    );
  }
}

/// Something to look at before buying: a lesson note's free section, an exam
/// set's first questions (no answers) or a deck's first cards (no backs).
class NoteSample {
  const NoteSample({
    required this.noteId,
    required this.title,
    this.sectionKey,
    this.sectionTitle = '',
    this.questions = const [],
    this.cards = const [],
    this.total = 0,
  });

  final String noteId;
  final String title;
  final String? sectionKey;
  final String sectionTitle;
  final List<NoteQuestion> questions;
  final List<NoteCardPick> cards;

  /// How many sections, questions or cards the part has in all.
  final int total;

  factory NoteSample.fromJson(Map<String, dynamic> j) => NoteSample(
        noteId: j['noteID'] as String,
        title: j['title'] as String? ?? '',
        sectionKey: _text(j['sectionKey']),
        sectionTitle: j['sectionTitle'] as String? ?? '',
        questions: [
          for (final q in (j['questions'] as List? ?? const []))
            if (q is Map<String, dynamic>) NoteQuestion.fromJson(q),
        ],
        cards: [
          for (final c in (j['cards'] as List? ?? const []))
            if (c is Map<String, dynamic>) NoteCardPick.fromJson(c),
        ],
        total: _int(j['total']),
      );
}

class NoteOption {
  const NoteOption({this.text, this.imageUrl});
  final String? text;
  final String? imageUrl;
}

class NoteQuestion {
  const NoteQuestion({
    required this.key,
    required this.typed,
    required this.text,
    required this.options,
    this.imageUrl,
    this.sourceLabel,
    this.difficulty,
    this.seeInNote,
  });
  final String key;

  /// In an exam result: the note section this question is about, only when
  /// the student owns that note.
  final NoteSectionLink? seeInNote;
  final bool typed;
  final String text;
  final String? imageUrl;
  final List<NoteOption> options;

  /// Optional, e.g. «کنکور ۱۴۰۲، تجربی داخل» (the server builds it).
  final String? sourceLabel;

  /// Optional; null when the author didn't set it.
  final NoteDifficulty? difficulty;

  static const fields = 'key type text imageURL options { text imageURL } source { label } difficulty';
  static const fieldsV2 = '$fields seeInNote { noteID noteTitle sectionKey sectionTitle }';

  factory NoteQuestion.fromJson(Map<String, dynamic> j) => NoteQuestion(
        key: j['key'] as String,
        typed: j['type'] == 'typed',
        text: j['text'] as String? ?? '',
        imageUrl: _text(j['imageURL']),
        options: [
          for (final o in (j['options'] as List? ?? const []))
            if (o is Map<String, dynamic>) NoteOption(text: _text(o['text']), imageUrl: _text(o['imageURL'])),
        ],
        sourceLabel: j['source'] is Map<String, dynamic> ? _text((j['source'] as Map<String, dynamic>)['label']) : null,
        difficulty: NoteDifficulty.parse(j['difficulty']),
        seeInNote: NoteSectionLink.fromJson(j['seeInNote']),
      );
}

enum NoteDifficulty {
  easy('آسون'),
  medium('متوسط'),
  hard('سخت');

  const NoteDifficulty(this.label);
  final String label;

  static NoteDifficulty? parse(Object? v) {
    for (final d in values) {
      if (d.name == v) return d;
    }
    return null;
  }
}

enum NoteTestKind { pretest, exam }

extension NoteTestKindName on NoteTestKind {
  String get api => this == NoteTestKind.pretest ? 'PRETEST' : 'EXAM';
}

List<StoreNote> _notes(Object? list) => [
      for (final n in (list as List? ?? const []))
        if (n is Map<String, dynamic>) StoreNote.fromJson(n),
    ];

class NoteTest {
  const NoteTest({required this.kind, required this.questions, required this.minutes});
  final NoteTestKind kind;
  final List<NoteQuestion> questions;
  final int minutes;
}

/// One answer the student gave: an option index or typed text, or nothing.
class NoteAnswer {
  const NoteAnswer({this.choice, this.text});
  final int? choice;
  final String? text;
  bool get empty => choice == null && (text == null || text!.trim().isEmpty);
}

class NoteAnswerResult {
  const NoteAnswerResult({
    required this.question,
    required this.correct,
    required this.skipped,
    required this.correctLabel,
    required this.inBox,
    this.choice,
    this.correctChoice,
    this.answerLabel,
    this.explanation,
    this.solutionUrl,
  });

  final NoteQuestion question;
  final bool correct;
  final bool skipped;
  final int? choice;
  final int? correctChoice;
  final String? answerLabel;
  final String correctLabel;
  final String? explanation;
  final String? solutionUrl;
  final bool inBox;

  factory NoteAnswerResult.fromJson(Map<String, dynamic> j) => NoteAnswerResult(
        question: NoteQuestion.fromJson(j['question'] as Map<String, dynamic>),
        correct: j['correct'] as bool? ?? false,
        skipped: j['skipped'] as bool? ?? false,
        choice: (j['choice'] as num?)?.toInt(),
        correctChoice: (j['correctChoice'] as num?)?.toInt(),
        answerLabel: _text(j['answerLabel']),
        correctLabel: j['correctLabel'] as String? ?? '',
        explanation: _text(j['explanation']),
        solutionUrl: _text(j['solutionURL']),
        inBox: j['inBox'] as bool? ?? false,
      );
}

class NoteRunResult {
  const NoteRunResult({
    required this.kind,
    required this.correct,
    required this.wrong,
    required this.skipped,
    required this.durationSeconds,
    required this.items,
    this.recapUrl,
  });

  final NoteTestKind kind;
  final int correct;
  final int wrong;
  final int skipped;
  final int durationSeconds;
  final List<NoteAnswerResult> items;
  final String? recapUrl;

  int get total => correct + wrong + skipped;

  factory NoteRunResult.fromJson(Map<String, dynamic> j) => NoteRunResult(
        kind: j['kind'] == 'EXAM' ? NoteTestKind.exam : NoteTestKind.pretest,
        correct: _int(j['correct']),
        wrong: _int(j['wrong']),
        skipped: _int(j['skipped']),
        durationSeconds: _int(j['durationSeconds']),
        recapUrl: _text(j['recapURL']),
        items: [
          for (final i in (j['items'] as List? ?? const []))
            if (i is Map<String, dynamic>) NoteAnswerResult.fromJson(i),
        ],
      );
}

class NotePage {
  const NotePage({required this.url, required this.title, this.sectionKey});
  final String url;
  final String title;
  final String? sectionKey;

  factory NotePage.fromJson(Map<String, dynamic> j) =>
      NotePage(url: j['url'] as String, title: j['title'] as String? ?? '', sectionKey: _text(j['sectionKey']));
}

enum ReviewSource { card, question }

/// The deck id of cards made without a note (the server's nil uuid).
const freeDeckId = '00000000-0000-0000-0000-000000000000';

/// The cards a picture's places make: one per place (that place asked, the
/// rest gray), or [together] one card asking every place.
List<List<ReviewMask>> occlusionCards(List<ReviewMask> masks, {required bool together}) {
  ReviewMask as(ReviewMask m, bool t) => ReviewMask(x: m.x, y: m.y, w: m.w, h: m.h, label: m.label, target: t);
  if (masks.isEmpty) return const [];
  if (together) {
    return [
      [for (final m in masks) as(m, true)],
    ];
  }
  return [
    for (var i = 0; i < masks.length; i++) [for (var j = 0; j < masks.length; j++) as(masks[j], i == j)],
  ];
}

/// What a card made or edited in the box says (see the server's CardInput).
class CardDraft {
  const CardDraft.basic({required String this.front, required String this.back, this.image, this.subject})
      : cloze = const [],
        masks = const [];
  const CardDraft.cloze({required this.cloze, this.image, this.subject})
      : front = null,
        back = null,
        masks = const [];

  /// A picture with places hidden on it; [front] is an optional question.
  const CardDraft.occlusion({required String this.image, required this.masks, this.front, this.subject})
      : back = null,
        cloze = const [];

  final String? front;
  final String? back;
  final List<ReviewClozePart> cloze;

  /// A picture card's hidden places (percent of the picture).
  final List<ReviewMask> masks;

  bool get isOcclusion => masks.isNotEmpty;

  /// A picture key from the upload, or null to keep the card's picture.
  final String? image;
  final String? subject;

  bool get isCloze => cloze.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'kind': isOcclusion ? 'occlusion' : (isCloze ? 'cloze' : 'basic'),
        if (isOcclusion) 'masks': [
          for (final m in masks) {'x': m.x, 'y': m.y, 'w': m.w, 'h': m.h, if (m.label != null) 'label': m.label, 'target': m.target},
        ],
        if (isOcclusion && (front ?? '').isNotEmpty) 'front': front,
        if (!isCloze && !isOcclusion) 'front': front,
        if (!isCloze && !isOcclusion) 'back': back,
        if (isCloze) 'cloze': [
          for (final p in cloze) {'text': p.text, 'blank': p.blank},
        ],
        if (image != null) 'image': image,
        if (subject != null) 'subject': subject,
      };
}

/// How a review card is drawn, after Anki's note types.
enum ReviewKind { basic, typed, cloze, occlusion, choice }

ReviewKind _reviewKind(Object? v) => switch (v) {
      'typed' => ReviewKind.typed,
      'cloze' => ReviewKind.cloze,
      'occlusion' => ReviewKind.occlusion,
      'choice' => ReviewKind.choice,
      _ => ReviewKind.basic,
    };

/// A piece of a cloze text; blank parts are what this card asks for.
class ReviewClozePart {
  const ReviewClozePart({required this.text, required this.blank, this.hint});
  final String text;
  final bool blank;
  final String? hint;
}

/// A box over an occlusion picture, in percents from its top-left corner.
class ReviewMask {
  const ReviewMask({required this.x, required this.y, required this.w, required this.h, required this.target, this.label});
  final double x;
  final double y;
  final double w;
  final double h;
  final bool target;
  final String? label;

  factory ReviewMask.fromJson(Map<String, dynamic> j) {
    double d(Object? v) => v is num ? v.toDouble() : 0;
    return ReviewMask(x: d(j['x']), y: d(j['y']), w: d(j['w']), h: d(j['h']), target: j['target'] == true, label: _text(j['label']));
  }
}

class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.noteId,
    required this.noteTitle,
    required this.source,
    required this.front,
    required this.back,
    required this.level,
    required this.intervals,
    this.kind = ReviewKind.basic,
    this.frontImageUrl,
    this.backImageUrl,
    this.backAudioUrl,
    this.backNote,
    this.accepted = const [],
    this.options = const [],
    this.correctChoice,
    this.cloze = const [],
    this.masks = const [],
    this.itemKey = '',
    this.sectionKey,
    this.ownNote = false,
    this.free = false,
    this.subject = '',
    this.edited = false,
    this.due = true,
    this.hard = false,
    this.linked = false,
  });

  final String id;
  final String noteId;
  final String noteTitle;
  final ReviewSource source;

  /// The card's or question's key inside its note (for reports).
  final String itemKey;

  /// The section the card comes from, when the server knows it.
  final String? sectionKey;

  /// The card comes from a note the student wrote (source OWN).
  final bool ownNote;

  /// A card the student made without a note («کارت‌های آزاد»).
  final bool free;

  /// The subject the card is filed under (its note's, or the student's own).
  final String subject;

  /// The student changed it in the box.
  final bool edited;

  /// It is waiting for review today.
  final bool due;

  /// Forgotten after review and still in a low compartment.
  final bool hard;

  /// Its note section still exists and the student has it, so «تو جزوه ببین»
  /// can open it. Never shown when false.
  final bool linked;
  final ReviewKind kind;
  final String front;
  final String? frontImageUrl;
  final String back;
  final String? backImageUrl;

  /// A voice on the back: the student's own explanation (own-note voice
  /// blocks).
  final String? backAudioUrl;
  final String? backNote;
  final int level;

  /// typed: answers that count as right.
  final List<String> accepted;

  /// choice: the question's options and the right one (0-based).
  final List<NoteOption> options;
  final int? correctChoice;

  final List<ReviewClozePart> cloze;
  final List<ReviewMask> masks;

  /// Seconds until the card returns, for ratings 1-4.
  final List<int> intervals;

  static const fields = 'id noteID noteTitle source itemKey kind front frontImageURL back backImageURL backNote '
      'accepted options { text imageURL } correctChoice cloze { text blank hint } masks { x y w h label target } '
      'sectionKey level intervals { again hard good easy }';

  /// [fields] plus what servers since Dec 2026 send (copies, free cards).
  static const fieldsV2 = '$fields subject edited due hard linked';

  /// With the voice on the back (servers from Dec 2026, voice blocks).
  static const fieldsV3 = '$fieldsV2 backAudioURL';

  factory ReviewItem.fromJson(Map<String, dynamic> j) {
    final iv = j['intervals'] as Map<String, dynamic>? ?? const {};
    double d(Object? v) => (v as num?)?.toDouble() ?? 0;
    return ReviewItem(
      id: j['id'] as String,
      noteId: j['noteID'] as String,
      noteTitle: j['noteTitle'] as String? ?? '',
      source: j['source'] == 'QUESTION' ? ReviewSource.question : ReviewSource.card,
      kind: _reviewKind(j['kind']),
      front: j['front'] as String? ?? '',
      frontImageUrl: _text(j['frontImageURL']),
      back: j['back'] as String? ?? '',
      backImageUrl: _text(j['backImageURL']),
      backAudioUrl: _text(j['backAudioURL']),
      backNote: _text(j['backNote']),
      accepted: [
        for (final a in (j['accepted'] as List? ?? const []))
          if (a is String) a
      ],
      options: [
        for (final o in (j['options'] as List? ?? const []))
          if (o is Map<String, dynamic>) NoteOption(text: _text(o['text']), imageUrl: _text(o['imageURL'])),
      ],
      correctChoice: (j['correctChoice'] as num?)?.toInt(),
      cloze: [
        for (final p in (j['cloze'] as List? ?? const []))
          if (p is Map<String, dynamic>) ReviewClozePart(text: p['text'] as String? ?? '', blank: p['blank'] == true, hint: _text(p['hint'])),
      ],
      masks: [
        for (final m in (j['masks'] as List? ?? const []))
          if (m is Map<String, dynamic>)
            ReviewMask(x: d(m['x']), y: d(m['y']), w: d(m['w']), h: d(m['h']), target: m['target'] == true, label: _text(m['label'])),
      ],
      level: _int(j['level']).clamp(1, 5),
      intervals: [_int(iv['again']), _int(iv['hard']), _int(iv['good']), _int(iv['easy'])],
      itemKey: j['itemKey'] as String? ?? '',
      sectionKey: _text(j['sectionKey']),
      ownNote: j['source'] == 'OWN',
      free: j['source'] == 'FREE',
      subject: j['subject'] as String? ?? '',
      edited: j['edited'] == true,
      due: j['due'] as bool? ?? true,
      hard: j['hard'] == true,
      // Older servers don't say; a known section meant it could be opened.
      linked: j['linked'] as bool? ?? _text(j['sectionKey']) != null,
    );
  }

  /// This card after an answer: it waits for another day, in compartment
  /// [level].
  ReviewItem answered(int level) => ReviewItem(
        id: id, noteId: noteId, noteTitle: noteTitle, source: source, front: front, back: back, level: level.clamp(1, 5), intervals: intervals, //
        kind: kind, frontImageUrl: frontImageUrl, backImageUrl: backImageUrl, backAudioUrl: backAudioUrl, backNote: backNote,
        accepted: accepted, options: options, correctChoice: correctChoice, cloze: cloze, masks: masks, itemKey: itemKey, sectionKey: sectionKey,
        ownNote: ownNote, free: free, subject: subject, edited: edited, due: false, hard: hard, linked: linked,
      );

  /// Whether a typed answer matches one of [accepted], with the server's rules.
  bool checkTyped(String answer) {
    final n = normalizeAnswer(answer);
    return n.isNotEmpty && accepted.any((a) => normalizeAnswer(a) == n);
  }
}

/// Folds what students type the same way the server does: Persian and Arabic
/// digits to ASCII, Arabic letter forms to Persian, the decimal mark and slash
/// to ".", no diacritics, tatweel, ZWNJ or direction marks, single spaces,
/// lower case.
String normalizeAnswer(String s) {
  final b = StringBuffer();
  var space = false;
  for (var r in s.runes) {
    if (r >= 0x06F0 && r <= 0x06F9) {
      r = 0x30 + (r - 0x06F0);
    } else if (r >= 0x0660 && r <= 0x0669) {
      r = 0x30 + (r - 0x0660);
    } else if (r == 0x064A || r == 0x0649) {
      r = 0x06CC; // ی
    } else if (r == 0x0643) {
      r = 0x06A9; // ک
    } else if (r == 0x0629) {
      r = 0x0647; // ه
    } else if (r == 0x0623 || r == 0x0625 || r == 0x0622) {
      r = 0x0627; // ا
    } else if (r == 0x066B || r == 0x2F) {
      r = 0x2E;
    }
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || r == 0x0640 || (r >= 0x200C && r <= 0x200F)) continue;
    final ch = String.fromCharCode(r);
    if (ch.trim().isEmpty) {
      space = true;
      continue;
    }
    if (space && b.isNotEmpty) b.write(' ');
    space = false;
    b.write(ch.toLowerCase());
  }
  return b.toString();
}

class ReviewBoxNote {
  const ReviewBoxNote({
    required this.noteId,
    required this.title,
    required this.total,
    required this.due,
    this.subject = '',
    this.cover,
    this.levels = const [0, 0, 0, 0, 0],
    this.reviewedToday = 0,
    this.hard = 0,
  });
  final String noteId;
  final String title;
  final int total;
  final int due;
  final String subject;

  /// An image URL, a `preset:` key (own notes), or null.
  final String? cover;

  /// This note's cards in compartments 1-5.
  final List<int> levels;

  /// Ratings given to this note's cards today.
  final int reviewedToday;

  /// Cards of this deck the student keeps forgetting.
  final int hard;

  /// The deck of cards made without a note (one per subject).
  bool get free => noteId == freeDeckId;

  /// The name to show: free cards go by their category (دسته) name alone.
  String get displayTitle => !free ? title : (subject.isEmpty ? 'کارت‌های آزاد' : subject);

  /// For a free deck, the subject its review is asked by.
  String? get reviewSubject => free ? subject : null;

  /// Its cards in compartment 5, as a share of all.
  double get learnedShare => total == 0 ? 0 : levels[4] / total;

  /// All of today's cards of this note are reviewed.
  bool get doneToday => due == 0 && reviewedToday > 0;
}

class ReviewBox {
  const ReviewBox({
    required this.dueToday,
    required this.total,
    required this.levels,
    required this.streakDays,
    required this.reviewedToday,
    required this.notes,
    this.forecast = const [0, 0, 0, 0, 0, 0, 0],
    this.spread = 0,
    this.spreadDays = 0,
    this.hard = 0,
  });

  /// Cards the student keeps forgetting (see [ReviewItem.hard]).
  final int hard;

  /// Leftover cards spread today, and over how many days (today included).
  final int spread;
  final int spreadDays;

  final int dueToday;
  final int total;
  final List<int> levels;
  final int streakDays;
  final int reviewedToday;
  final List<ReviewBoxNote> notes;

  /// Cards due on each of the next 7 days, today first.
  final List<int> forecast;

  /// Compartment 5 («یاد گرفتم»).
  int get learned => levels.length >= 5 ? levels[4] : 0;

  /// What the student will see tomorrow.
  int get tomorrow => forecast.length > 1 ? forecast[1] : 0;

  /// A rough time for today's review, 15 seconds a card.
  int get minutesToday => (dueToday * 15 / 60).ceil().clamp(1, 999);

  static const empty = ReviewBox(dueToday: 0, total: 0, levels: [0, 0, 0, 0, 0], streakDays: 0, reviewedToday: 0, notes: []);

  factory ReviewBox.fromJson(Map<String, dynamic> j) {
    final levels = [for (final l in (j['levels'] as List? ?? const [])) _int(l)];
    while (levels.length < 5) {
      levels.add(0);
    }
    return ReviewBox(
      dueToday: _int(j['dueToday']),
      total: _int(j['total']),
      levels: levels,
      streakDays: _int(j['streakDays']),
      reviewedToday: _int(j['reviewedToday']),
      forecast: [
        for (final f in (j['forecast'] as List? ?? const [0, 0, 0, 0, 0, 0, 0])) _int(f),
      ],
      spread: _int(j['spread']),
      spreadDays: _int(j['spreadDays']),
      hard: _int(j['hard']),
      notes: [
        for (final n in (j['notes'] as List? ?? const []))
          if (n is Map<String, dynamic>)
            ReviewBoxNote(
              noteId: n['noteID'] as String,
              title: n['title'] as String? ?? '',
              total: _int(n['total']),
              due: _int(n['due']),
              subject: n['subject'] as String? ?? '',
              cover: _text(n['cover']),
              levels: [for (var i = 0; i < 5; i++) i < (n['levels'] as List? ?? const []).length ? _int((n['levels'] as List)[i]) : 0],
              reviewedToday: _int(n['reviewedToday']),
              hard: _int(n['hard']),
            ),
      ],
    );
  }
}

class NotePurchaseResult {
  const NotePurchaseResult({required this.purchaseId, required this.status, required this.owned, this.redirectUrl});
  final String purchaseId;
  final String status;
  final bool owned;
  final String? redirectUrl;

  factory NotePurchaseResult.fromJson(Map<String, dynamic> j) => NotePurchaseResult(
        purchaseId: j['purchaseID'] as String,
        status: j['status'] as String? ?? 'PENDING',
        owned: j['owned'] as bool? ?? false,
        redirectUrl: _text(j['redirectURL']),
      );
}

enum NoteReportReason { wrongAnswer, typo, image, explanation, other }

extension NoteReportReasonApi on NoteReportReason {
  String get api => const {
        NoteReportReason.wrongAnswer: 'WRONG_ANSWER',
        NoteReportReason.typo: 'TYPO',
        NoteReportReason.image: 'IMAGE',
        NoteReportReason.explanation: 'EXPLANATION',
        NoteReportReason.other: 'OTHER',
      }[this]!;

  String get label => const {
        NoteReportReason.wrongAnswer: 'جواب درست اشتباهه',
        NoteReportReason.typo: 'متن سوال غلط داره',
        NoteReportReason.image: 'عکس مشکل داره',
        NoteReportReason.explanation: 'پاسخ تشریحی ناقصه',
        NoteReportReason.other: 'یه چیز دیگه',
      }[this]!;
}
