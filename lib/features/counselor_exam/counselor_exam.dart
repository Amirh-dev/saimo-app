import 'package:simo_learn/data/graphql/graphql_repository.dart';

/// The label an exam message carries for old app builds is two lines; lists
/// and previews show only the first («📝 آزمون: …»).
String chatExamPreview(String content) =>
    content.startsWith('📝 آزمون: ') ? content.split('\n').first : content;

/// Where a student is with an exam the counselor sent in the chat.
enum ChatExamState { notStarted, inProgress, finished }

/// The exam a chat message carries: what the card in the chat shows.
class ChatExam {
  const ChatExam({
    required this.attemptID,
    required this.messageID,
    required this.title,
    required this.questionCount,
    required this.durationMinutes,
    required this.state,
    this.startedAt,
    this.deadline,
    this.finishedAt,
    this.correct = 0,
    this.wrong = 0,
    this.blank = 0,
    this.percent,
    this.percentWithoutNegative,
  });

  final String attemptID;
  final String messageID;
  final String title;
  final int questionCount;
  final int durationMinutes;
  final ChatExamState state;
  final DateTime? startedAt;

  /// When the time is up; null before the start.
  final DateTime? deadline;
  final DateTime? finishedAt;
  final int correct;
  final int wrong;
  final int blank;

  /// With negative marking (3 wrong cancel 1 right); may be negative.
  final int? percent;
  final int? percentWithoutNegative;

  bool get finished => state == ChatExamState.finished;

  static ChatExam? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final id = json['attemptID']?.toString() ?? '';
    if (id.isEmpty) return null;
    DateTime? time(String key) {
      final v = json[key]?.toString();
      return v == null || v.isEmpty ? null : DateTime.tryParse(v)?.toLocal();
    }

    int number(String key) => (json[key] as num?)?.toInt() ?? 0;
    return ChatExam(
      attemptID: id,
      messageID: json['messageID']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      questionCount: number('questionCount'),
      durationMinutes: number('durationMinutes'),
      state: switch (json['state']?.toString()) {
        'FINISHED' => ChatExamState.finished,
        'IN_PROGRESS' => ChatExamState.inProgress,
        _ => ChatExamState.notStarted,
      },
      startedAt: time('startedAt'),
      deadline: time('deadline'),
      finishedAt: time('finishedAt'),
      correct: number('correct'),
      wrong: number('wrong'),
      blank: number('blank'),
      percent: (json['percent'] as num?)?.toInt(),
      percentWithoutNegative: (json['percentWithoutNegative'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() => {
        '__typename': 'ChatExam',
        'attemptID': attemptID,
        'messageID': messageID,
        'title': title,
        'questionCount': questionCount,
        'durationMinutes': durationMinutes,
        'state': switch (state) {
          ChatExamState.finished => 'FINISHED',
          ChatExamState.inProgress => 'IN_PROGRESS',
          ChatExamState.notStarted => 'NOT_STARTED',
        },
        'startedAt': startedAt?.toUtc().toIso8601String(),
        'deadline': deadline?.toUtc().toIso8601String(),
        'finishedAt': finishedAt?.toUtc().toIso8601String(),
        'correct': correct,
        'wrong': wrong,
        'blank': blank,
        'percent': percent,
        'percentWithoutNegative': percentWithoutNegative,
      };
}

/// The GraphQL selection for [ChatExam] on a message.
const String chatExamFields =
    'counselorExam { attemptID messageID title questionCount durationMinutes state startedAt deadline finishedAt correct wrong blank percent percentWithoutNegative }';

class ChatExamQuestion {
  const ChatExamQuestion({
    required this.id,
    required this.text,
    required this.options,
    this.imageUrl,
    this.answer,
    this.explanation,
    this.chosen = 0,
  });

  final String id;
  final String text;
  final List<String> options;
  final String? imageUrl;

  /// 1-based right option; only once the exam is finished.
  final int? answer;
  final String? explanation;

  /// The student's choice once finished; 0 = blank.
  final int chosen;

  factory ChatExamQuestion.fromJson(Map<String, dynamic> json) {
    final options = json['options'];
    final explanation = json['explanation']?.toString().trim();
    final image = json['imageURL']?.toString();
    return ChatExamQuestion(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      options: options is List ? [for (final o in options) o.toString()] : const [],
      imageUrl: image == null || image.isEmpty ? null : image,
      answer: (json['answer'] as num?)?.toInt(),
      explanation: explanation == null || explanation.isEmpty ? null : explanation,
      chosen: (json['chosen'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The student's run: questions without answers while it runs, with answers
/// and choices once finished.
class ChatExamRun {
  const ChatExamRun({
    required this.exam,
    required this.counselorName,
    required this.questions,
    required this.answers,
    required this.serverNow,
  });

  final ChatExam exam;
  final String counselorName;
  final List<ChatExamQuestion> questions;

  /// One per question, 0 = blank.
  final List<int> answers;
  final DateTime serverNow;

  factory ChatExamRun.fromJson(Map<String, dynamic> json) {
    final questions = json['questions'];
    final answers = json['answers'];
    final list = [
      if (questions is List)
        for (final q in questions)
          if (q is Map) ChatExamQuestion.fromJson(q.cast<String, dynamic>()),
    ];
    return ChatExamRun(
      exam: ChatExam.fromJson(json['exam'])!,
      counselorName: json['counselorName']?.toString() ?? '',
      questions: list,
      answers: [
        for (var i = 0; i < list.length; i++)
          answers is List && i < answers.length ? (answers[i] as num?)?.toInt() ?? 0 : 0,
      ],
      serverNow: DateTime.tryParse(json['serverNow']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
    );
  }
}

class CounselorExamApi {
  CounselorExamApi(this._graphql);

  final GraphQLRepository _graphql;

  static const String _runFields = '''
exam { attemptID messageID title questionCount durationMinutes state startedAt deadline finishedAt correct wrong blank percent percentWithoutNegative }
counselorName
questions { id text imageURL options answer explanation chosen }
answers
serverNow''';

  /// The run of the exam in [messageID], without starting it.
  Future<ChatExamRun> run(String messageID) => _run(
        'query ChatExamRun(\$m: UUID!) { result: chatExamRun(messageID: \$m) { $_runFields } }',
        {'m': messageID},
      );

  /// Starts the exam (or continues it once started).
  Future<ChatExamRun> start(String messageID) => _run(
        'mutation StartChatExam(\$m: UUID!) { result: startChatExam(messageID: \$m) { $_runFields } }',
        {'m': messageID},
      );

  /// Finishes and grades.
  Future<ChatExamRun> submit(String messageID, List<int> answers) => _run(
        'mutation SubmitChatExam(\$m: UUID!, \$a: [Int!]!) { result: submitChatExam(messageID: \$m, answers: \$a) { $_runFields } }',
        {'m': messageID, 'a': answers},
      );

  /// Keeps the choices so far, so a closed app loses nothing.
  Future<void> save(String messageID, List<int> answers) => _graphql.rawRequest(
        query: r'mutation SaveChatExamAnswers($m: UUID!, $a: [Int!]!) { saveChatExamAnswers(messageID: $m, answers: $a) }',
        variables: {'m': messageID, 'a': answers},
      );

  Future<ChatExamRun> _run(String query, Map<String, dynamic> variables) async {
    final data = await _graphql.rawRequest(query: query, variables: variables);
    final raw = data['result'];
    if (raw is! Map) throw const GraphQLRawException('آزمون باز نشد');
    return ChatExamRun.fromJson(raw.cast<String, dynamic>());
  }
}
