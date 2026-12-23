import 'package:simo_learn/features/profile/user_major.dart';
import 'package:simo_learn/utils/helpers.dart';

/// Data model for the consultants flow (screens 1-7).
class ConsultantResumeItem {
  const ConsultantResumeItem({required this.title, this.count = 1});

  final String title;
  final int count;
}

class Consultant {
  const Consultant({
    required this.id,
    required this.name,
    required this.specialty,
    required this.rating,
    required this.maxRating,
    required this.avatar,
    required this.resume,
    this.ratingCount = 0,
    this.major,
    this.bio = '',
    this.intro = '',
    this.experienceYears,
    this.education = const [],
    this.skills = const [],
    this.traits = const [],
    this.studentCardUrl,
  });

  final String id;
  final String name;
  final String specialty;
  final String rating;
  final String maxRating;
  final String avatar;
  final List<ConsultantResumeItem> resume;

  /// How many students rated this counselor; 0 means no rating to show yet.
  final int ratingCount;
  final UserMajor? major;

  /// The counselor's longer story, «داستان من» on the details page.
  final String bio;

  /// Details page («جزئیات»). Empty values hide their section.
  /// [intro] is the short pitch at the top.
  final String intro;
  final int? experienceYears;
  final List<CounselorEducation> education;
  final List<CounselorSkill> skills;
  final List<String> traits;

  /// The student-card photo, sent only once an administrator verified it;
  /// its presence is what the «تأیید شده» badge means.
  final String? studentCardUrl;

  bool get isVerified => studentCardUrl != null;
}

/// One step on a counselor's academic timeline.
class CounselorEducation {
  const CounselorEducation({required this.title, this.detail = ''});

  final String title;
  final String detail;
}

/// One thing a student gets from counseling, with a short explanation.
class CounselorSkill {
  const CounselorSkill({required this.title, this.description = ''});

  final String title;
  final String description;
}

/// Shown when the server refuses the counseling section to this account
/// (e.g. an admin account, which is not a student).
const String kCounselingNoAccessTitle = 'به این بخش دسترسی نداری';
const String kCounselingNoAccessMessage =
    'برای استفاده از بخش مشاوره، با پشتیبانی تماس بگیر.';

/// Whether [error] is the server's role check rejecting this account.
bool isCounselingAccessDenied(Object error) =>
    error.toString().toLowerCase().contains('forbidden');

/// One student review as the app shows it. The server sends only a display
/// name (first name and last initial, or a name set by an admin), and a photo
/// only for reviews an admin wrote.
class CounselorReview {
  const CounselorReview({
    required this.id,
    required this.authorName,
    required this.score,
    required this.createdAt,
    this.comment,
    this.authorAvatarUrl,
    this.edited = false,
  });

  factory CounselorReview.fromJson(Map<String, dynamic> json) {
    final comment = (json['comment'] as String?)?.trim();
    final author = (json['authorName'] as String?)?.trim();
    final avatar = (json['authorAvatarURL'] as String?)?.trim();
    return CounselorReview(
      id: (json['id'] as String?) ?? '',
      authorName:
          (author == null || author.isEmpty) ? 'دانش‌آموز سایمو' : author,
      score: ((json['score'] as num?)?.toInt() ?? 0).clamp(1, 5),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
              DateTime.now(),
      comment: (comment == null || comment.isEmpty) ? null : comment,
      authorAvatarUrl:
          (avatar != null && avatar.startsWith('http')) ? avatar : null,
      edited: json['edited'] == true,
    );
  }

  final String id;
  final String authorName;
  final String? authorAvatarUrl;
  final int score;
  final DateTime createdAt;
  final String? comment;

  /// The student changed it after writing it (only read for their own).
  final bool edited;
}

/// The student's own review of one counselor and whether they may write it.
class MyCounselorReview {
  const MyCounselorReview({
    this.review,
    this.canReview = false,
    this.availableAt,
  });

  factory MyCounselorReview.fromJson(Map<String, dynamic> json) {
    final review = json['review'];
    return MyCounselorReview(
      review: review is Map<String, dynamic>
          ? CounselorReview.fromJson(review)
          : null,
      canReview: json['canReview'] == true,
      availableAt:
          DateTime.tryParse(json['availableAt'] as String? ?? '')?.toLocal(),
    );
  }

  /// Null until the student has written one.
  final CounselorReview? review;

  /// True when the student can write or edit the review now.
  final bool canReview;

  /// When an active counseling becomes reviewable (3 days after it starts).
  final DateTime? availableAt;

  /// The student had this counselor: show them their review spot.
  bool get hadCounselor => canReview || review != null || availableAt != null;
}

/// A recent good review from any counselor's student, with that counselor's
/// name (the counseling page's «دانش‌آموزان چه می‌گویند؟»).
class PublicCounselingReview {
  const PublicCounselingReview({
    required this.review,
    required this.counselorName,
  });

  factory PublicCounselingReview.fromJson(Map<String, dynamic> json) =>
      PublicCounselingReview(
        review: CounselorReview.fromJson(json),
        counselorName: ((json['counselorName'] as String?) ?? '').trim(),
      );

  final CounselorReview review;
  final String counselorName;
}

/// The score filters above the review list.
enum ReviewScoreFilter {
  all('همه'),
  five('۵ ستاره', minScore: 5, maxScore: 5),
  four('۴ ستاره', minScore: 4, maxScore: 4),
  low('۳ ستاره و کمتر', maxScore: 3);

  const ReviewScoreFilter(this.label, {this.minScore, this.maxScore});

  final String label;
  final int? minScore;
  final int? maxScore;
}

/// One line of a team review: the problem and what a counselor does about it.
class StudentAlertItem {
  const StudentAlertItem({required this.problem, required this.action});

  final String problem;

  /// May be empty.
  final String action;
}

/// The review the Saimo team sent a student without a counselor («تیم سایمو
/// هفتهٔ شما را بررسی کرد»): what they noticed and the counselor they suggest.
class StudentAlert {
  const StudentAlert({
    required this.id,
    required this.seen,
    required this.items,
    this.counselor,
    this.counselorReason,
  });

  factory StudentAlert.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final counselor = json['counselor'];
    final reason = (json['counselorReason'] as String?)?.trim();
    return StudentAlert(
      id: (json['id'] as String?) ?? '',
      seen: json['status'] == 'SEEN',
      items: [
        if (rawItems is List)
          for (final item in rawItems.whereType<Map<String, dynamic>>())
            if (((item['problem'] as String?) ?? '').trim().isNotEmpty)
              StudentAlertItem(
                problem: (item['problem'] as String).trim(),
                action: ((item['action'] as String?) ?? '').trim(),
              ),
      ],
      counselor: counselor is Map<String, dynamic>
          ? _alertCounselor(counselor)
          : null,
      counselorReason: (reason == null || reason.isEmpty) ? null : reason,
    );
  }

  final String id;

  /// The student opened it before; the header no longer marks it.
  final bool seen;
  final List<StudentAlertItem> items;

  /// The suggested counselor, as far as the alert knows them.
  final Consultant? counselor;
  final String? counselorReason;

  StudentAlert asSeen() => StudentAlert(
        id: id,
        seen: true,
        items: items,
        counselor: counselor,
        counselorReason: counselorReason,
      );

  static Consultant _alertCounselor(Map<String, dynamic> json) {
    final rating = json['ratingAverage'];
    final highlight = (json['highlight'] as String?)?.trim();
    final avatar = (json['avatarURL'] as String?)?.trim();
    return Consultant(
      id: (json['profileID'] as String?) ?? '',
      name: ((json['name'] as String?) ?? 'مشاور سایمو').trim(),
      specialty: ((json['title'] as String?) ?? '').trim(),
      rating: rating is num
          ? convertToPersianNumbers(rating == rating.roundToDouble()
              ? rating.toStringAsFixed(0)
              : rating.toStringAsFixed(1))
          : '۰',
      maxRating: '۵',
      avatar: (avatar != null && avatar.isNotEmpty) ? avatar : '',
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      major: UserMajor.fromApi(json['major']),
      resume: [
        if (highlight != null && highlight.isNotEmpty)
          ConsultantResumeItem(title: highlight),
      ],
    );
  }
}
