/// Where a call stands, as the server says.
enum CallStatus {
  ringing,
  active,
  ended,
  missed,
  declined,
  cancelled;

  static CallStatus parse(Object? value) => values.firstWhere(
        (status) => status.name.toUpperCase() == value?.toString(),
        orElse: () => ended,
      );

  bool get isLive => this == ringing || this == active;
}

/// A voice call from the student's counselor.
class VoiceCall {
  const VoiceCall({
    required this.id,
    required this.status,
    required this.counselorID,
    required this.counselorName,
    required this.recorded,
    required this.ringsUntil,
    this.counselorAvatar,
    this.answeredAt,
  });

  factory VoiceCall.fromJson(Map<String, dynamic> json) {
    final counselor = json['counselor'] as Map? ?? const {};
    final name = counselor['fullName']?.toString().trim() ?? '';
    return VoiceCall(
      id: json['id'].toString(),
      status: CallStatus.parse(json['status']),
      counselorID: counselor['id']?.toString() ?? '',
      counselorName: name.isEmpty ? 'مشاور' : name,
      counselorAvatar: counselor['avatarURL']?.toString(),
      recorded: json['recorded'] == true,
      ringsUntil: DateTime.tryParse(json['ringsUntil']?.toString() ?? '') ?? DateTime.now(),
      answeredAt: DateTime.tryParse(json['answeredAt']?.toString() ?? ''),
    );
  }

  final String id;
  final CallStatus status;
  final String counselorID;
  final String counselorName;
  final String? counselorAvatar;

  /// Every call rings equally long, so this tells which of two came later.
  bool startedAfter(VoiceCall other) => ringsUntil.isAfter(other.ringsUntil);

  /// Whether both voices are recorded and posted in the chat afterwards.
  final bool recorded;
  final DateTime ringsUntil;
  final DateTime? answeredAt;
}

/// What it takes to enter the call's room.
class CallSession {
  const CallSession({required this.call, required this.url, required this.token});

  final VoiceCall call;
  final String url;
  final String token;
}

/// 65 seconds as «1:05», over an hour as «1:01:05».
String callClock(Duration length) {
  final total = length.isNegative ? 0 : length.inSeconds;
  String two(int n) => n.toString().padLeft(2, '0');
  final hours = total ~/ 3600;
  final minutes = total % 3600 ~/ 60;
  final seconds = two(total % 60);
  return hours > 0 ? '$hours:${two(minutes)}:$seconds' : '$minutes:$seconds';
}
