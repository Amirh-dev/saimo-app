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
  });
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
  });

  final String id;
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
  final NoteAuthor? author;
  final int sectionCount;
  final int questionCount;
  final int cardCount;
  final bool owned;
  final NoteProgress? progress;

  bool get isFree => priceToman == 0;

  static const fields = 'id code kind comesWithNote title subtitle subject grade major coverURL priceToman '
      'author { id displayName bio } sectionCount questionCount cardCount owned updatedAt '
      'progress { pretestDone sectionsRead sectionCount percent lastSectionKey bestExamPercent boxCount }';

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
      author: author is Map<String, dynamic> ? NoteAuthor.fromJson(author) : null,
      sectionCount: _int(j['sectionCount']),
      questionCount: _int(j['questionCount']),
      cardCount: _int(j['cardCount']),
      owned: j['owned'] as bool? ?? false,
      progress: progress is Map<String, dynamic> ? NoteProgress.fromJson(progress) : null,
      isExam: j['kind'] == 'EXAM',
      comesWithNote: j['comesWithNote'] as bool? ?? false,
      updatedAt: j['updatedAt'] as String? ?? '',
    );
  }
}

class NoteSection {
  const NoteSection({required this.key, required this.title, required this.free, required this.read, required this.locked});
  final String key;
  final String title;
  final bool free;
  final bool read;
  final bool locked;

  factory NoteSection.fromJson(Map<String, dynamic> j) => NoteSection(
        key: j['key'] as String,
        title: j['title'] as String? ?? '',
        free: j['free'] as bool? ?? false,
        read: j['read'] as bool? ?? false,
        locked: j['locked'] as bool? ?? true,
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
  });

  final StoreNote note;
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
    );
  }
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
  });
  final String key;
  final bool typed;
  final String text;
  final String? imageUrl;
  final List<NoteOption> options;

  /// Optional, e.g. «کنکور ۱۴۰۲، تجربی داخل» (the server builds it).
  final String? sourceLabel;

  /// Optional; null when the author didn't set it.
  final NoteDifficulty? difficulty;

  static const fields = 'key type text imageURL options { text imageURL } source { label } difficulty';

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
    this.backNote,
    this.accepted = const [],
    this.options = const [],
    this.correctChoice,
    this.cloze = const [],
    this.masks = const [],
  });

  final String id;
  final String noteId;
  final String noteTitle;
  final ReviewSource source;
  final ReviewKind kind;
  final String front;
  final String? frontImageUrl;
  final String back;
  final String? backImageUrl;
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
    );
  }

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
  const ReviewBoxNote({required this.noteId, required this.title, required this.total, required this.due});
  final String noteId;
  final String title;
  final int total;
  final int due;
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
  });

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
      notes: [
        for (final n in (j['notes'] as List? ?? const []))
          if (n is Map<String, dynamic>)
            ReviewBoxNote(noteId: n['noteID'] as String, title: n['title'] as String? ?? '', total: _int(n['total']), due: _int(n['due'])),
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
