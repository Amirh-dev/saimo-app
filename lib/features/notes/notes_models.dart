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
  });

  final String id;
  final String code;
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

  static const fields = 'id code title subtitle subject grade major coverURL priceToman '
      'author { id displayName bio } sectionCount questionCount cardCount owned '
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

  factory NoteRunSummary.fromJson(Map<String, dynamic> j) =>
      NoteRunSummary(correct: _int(j['correct']), wrong: _int(j['wrong']), skipped: _int(j['skipped']));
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
  const NoteQuestion({required this.key, required this.typed, required this.text, required this.options, this.imageUrl});
  final String key;
  final bool typed;
  final String text;
  final String? imageUrl;
  final List<NoteOption> options;

  static const fields = 'key type text imageURL options { text imageURL }';

  factory NoteQuestion.fromJson(Map<String, dynamic> j) => NoteQuestion(
        key: j['key'] as String,
        typed: j['type'] == 'typed',
        text: j['text'] as String? ?? '',
        imageUrl: _text(j['imageURL']),
        options: [
          for (final o in (j['options'] as List? ?? const []))
            if (o is Map<String, dynamic>) NoteOption(text: _text(o['text']), imageUrl: _text(o['imageURL'])),
        ],
      );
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
    this.frontImageUrl,
    this.backNote,
  });

  final String id;
  final String noteId;
  final String noteTitle;
  final ReviewSource source;
  final String front;
  final String? frontImageUrl;
  final String back;
  final String? backNote;
  final int level;

  /// Seconds until the card returns, for ratings 1-4.
  final List<int> intervals;

  factory ReviewItem.fromJson(Map<String, dynamic> j) {
    final iv = j['intervals'] as Map<String, dynamic>? ?? const {};
    return ReviewItem(
      id: j['id'] as String,
      noteId: j['noteID'] as String,
      noteTitle: j['noteTitle'] as String? ?? '',
      source: j['source'] == 'QUESTION' ? ReviewSource.question : ReviewSource.card,
      front: j['front'] as String? ?? '',
      frontImageUrl: _text(j['frontImageURL']),
      back: j['back'] as String? ?? '',
      backNote: _text(j['backNote']),
      level: _int(j['level']).clamp(1, 5),
      intervals: [_int(iv['again']), _int(iv['hard']), _int(iv['good']), _int(iv['easy'])],
    );
  }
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
  });

  final int dueToday;
  final int total;
  final List<int> levels;
  final int streakDays;
  final int reviewedToday;
  final List<ReviewBoxNote> notes;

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
