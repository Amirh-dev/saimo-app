import 'package:simo_learn/features/calls/voice_call.dart';
import 'package:simo_learn/features/counselor_exam/counselor_exam.dart';

enum InboxConnectionStatus {
  idle,
  connecting,
  connected,
  reconnecting,
  disconnected,
  error,
}

class ChatUser {
  const ChatUser({
    required this.id,
  });

  final String id;

  factory ChatUser.fromJson(Map<String, dynamic> json) {
    return ChatUser(id: json['id']?.toString() ?? '');
  }

  Map<String, dynamic> toJson() => {
        '__typename': 'User',
        'id': id,
      };
}

class ChatReplyMessage {
  const ChatReplyMessage({
    required this.id,
    required this.content,
    required this.senderID,
    required this.createdAt,
  });

  final String id;
  final String content;
  final String senderID;
  final String createdAt;

  factory ChatReplyMessage.fromJson(Map<String, dynamic> json) {
    return ChatReplyMessage(
      id: json['id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      senderID: json['senderID']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }

  ChatReplyMessage withContent(String content) =>
      ChatReplyMessage(id: id, content: content, senderID: senderID, createdAt: createdAt);

  Map<String, dynamic> toJson() => {
        '__typename': 'Message',
        'id': id,
        'content': content,
        'senderID': senderID,
        'createdAt': createdAt,
      };
}

/// What kind of file a message carries.
enum ChatAttachmentKind { image, voice, file }

/// A photo, voice note or file in a message. [url] is a signed link that
/// works for about 12 hours; null once the file has expired.
class ChatAttachment {
  const ChatAttachment({
    required this.id,
    required this.kind,
    required this.fileName,
    required this.mime,
    required this.size,
    this.url,
    this.durationMs,
    this.width,
    this.height,
    this.waveform = const [],
    this.caption,
    this.expired = false,
  });

  final String id;
  final ChatAttachmentKind kind;
  final String? url;
  final String fileName;
  final String mime;
  final int size;
  final int? durationMs;
  final int? width;
  final int? height;

  /// Voice notes: loudness 0-100 per bar.
  final List<int> waveform;
  final String? caption;
  final bool expired;

  static ChatAttachment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = raw.cast<String, dynamic>();
    final id = json['id']?.toString() ?? '';
    if (id.isEmpty) return null;
    final kind = switch (json['kind']?.toString()) {
      'IMAGE' => ChatAttachmentKind.image,
      'VOICE' => ChatAttachmentKind.voice,
      _ => ChatAttachmentKind.file,
    };
    final wave = json['waveform'];
    final caption = json['caption']?.toString().trim();
    return ChatAttachment(
      id: id,
      kind: kind,
      url: json['url']?.toString(),
      fileName: json['fileName']?.toString() ?? '',
      mime: json['mime']?.toString() ?? '',
      size: (json['size'] as num?)?.toInt() ?? 0,
      durationMs: (json['durationMs'] as num?)?.toInt(),
      width: (json['width'] as num?)?.toInt(),
      height: (json['height'] as num?)?.toInt(),
      waveform: wave is List ? [for (final v in wave) if (v is num) v.toInt()] : const [],
      caption: caption == null || caption.isEmpty ? null : caption,
      expired: json['expired'] == true,
    );
  }

  /// The file's extension in capitals («PDF»), for the file icon.
  String get extension {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return 'FILE';
    return fileName.substring(dot + 1).toUpperCase();
  }
}

/// The GraphQL selection for [ChatMessage.callStatus].
const String chatCallFields = 'call { status }';

/// The GraphQL selection for [ChatAttachment].
const String chatAttachmentFields =
    'attachment { id kind url fileName mime size durationMs width height waveform caption expired }';

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.content,
    required this.type,
    required this.chatID,
    required this.senderID,
    required this.isDeleted,
    required this.createdAt,
    required this.updatedAt,
    this.replyToID,
    this.deletedAt,
    this.replyTo,
    this.sender,
    this.isSending = false,
    this.isFailed = false,
    this.seenAt,
    this.editedAt,
    this.attachment,
    this.counselorExam,
    this.callStatus,
  });

  final String id;
  final String content;
  final String type;
  final String chatID;
  final String senderID;
  final String? replyToID;
  final bool isDeleted;
  final String? deletedAt;
  final String createdAt;
  final String updatedAt;
  final ChatReplyMessage? replyTo;
  final ChatUser? sender;
  final bool isSending;
  final bool isFailed;
  final String? seenAt;

  /// When the sender last changed the text; null when never.
  final String? editedAt;

  /// The photo, voice note or file; its caption replaces [content], which
  /// then only holds a label for app builds that cannot show attachments.
  final ChatAttachment? attachment;

  /// An exam the counselor sent; [content] then only holds a label for app
  /// builds that cannot open it.
  final ChatExam? counselorExam;

  /// How the voice call went that this message is about; null for all others.
  /// With an [attachment] the message is the call's recording.
  final CallStatus? callStatus;

  /// The text to show: the caption for an attachment, else the content.
  String get displayText => attachment == null ? chatExamPreview(content) : (attachment!.caption ?? '');

  /// How long after sending the text can change (the server's limit).
  static const Duration editWindow = Duration(hours: 48);

  /// Whether its sender can still change the text (the caption of a photo,
  /// voice note or file).
  bool get isEditable {
    if (isLocal || isDeleted || type != 'TEXT' || counselorExam != null || callStatus != null) return false;
    final at = DateTime.tryParse(createdAt);
    return at != null && DateTime.now().difference(at) < editWindow;
  }

  bool get isLocal => id.startsWith('local-');

  ChatMessage copyWith({
    String? id,
    String? content,
    String? type,
    String? chatID,
    String? senderID,
    String? replyToID,
    bool? isDeleted,
    String? deletedAt,
    String? createdAt,
    String? updatedAt,
    ChatReplyMessage? replyTo,
    ChatUser? sender,
    bool? isSending,
    bool? isFailed,
    String? seenAt,
    String? editedAt,
    ChatAttachment? attachment,
    ChatExam? counselorExam,
    CallStatus? callStatus,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      content: content ?? this.content,
      type: type ?? this.type,
      chatID: chatID ?? this.chatID,
      senderID: senderID ?? this.senderID,
      replyToID: replyToID ?? this.replyToID,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      replyTo: replyTo ?? this.replyTo,
      sender: sender ?? this.sender,
      isSending: isSending ?? this.isSending,
      isFailed: isFailed ?? this.isFailed,
      seenAt: seenAt ?? this.seenAt,
      editedAt: editedAt ?? this.editedAt,
      attachment: attachment ?? this.attachment,
      counselorExam: counselorExam ?? this.counselorExam,
      callStatus: callStatus ?? this.callStatus,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final replyToJson = json['replyTo'];
    final senderJson = json['sender'];
    final callJson = json['call'];
    return ChatMessage(
      id: json['id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      chatID: json['chatID']?.toString() ?? '',
      senderID: json['senderID']?.toString() ?? '',
      replyToID: json['replyToID']?.toString(),
      isDeleted: json['isDeleted'] == true,
      deletedAt: json['deletedAt']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
      replyTo: replyToJson is Map<String, dynamic>
          ? ChatReplyMessage.fromJson(replyToJson)
          : null,
      sender: senderJson is Map<String, dynamic>
          ? ChatUser.fromJson(senderJson)
          : null,
      seenAt: json['seenAt']?.toString(),
      editedAt: json['editedAt']?.toString(),
      attachment: ChatAttachment.fromJson(json['attachment']),
      counselorExam: ChatExam.fromJson(json['counselorExam']),
      callStatus: callJson is Map ? CallStatus.parse(callJson['status']) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        '__typename': 'Message',
        'id': id,
        'content': content,
        'type': type,
        'chatID': chatID,
        'senderID': senderID,
        'replyToID': replyToID,
        'isDeleted': isDeleted,
        'deletedAt': deletedAt,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'replyTo': replyTo?.toJson(),
        // GetChatMessages selects a non-null sender. Delete events only carry
        // IDs, so retain a normalizable User reference from senderID.
        'sender': (sender ?? ChatUser(id: senderID)).toJson(),
      };
}

class ChatContact {
  const ChatContact({
    required this.friendshipID,
    required this.targetUserID,
    required this.status,
    required this.isPending,
    this.targetFullName,
    this.targetUsername,
    this.targetAvatarURL,
  });

  final String friendshipID;
  final String targetUserID;
  final String status;
  final bool isPending;
  final String? targetFullName;
  final String? targetUsername;
  final String? targetAvatarURL;

  bool get hasFullName => targetFullName?.trim().isNotEmpty == true;

  String? get usernameLabel {
    final username = targetUsername?.trim();
    return username == null || username.isEmpty ? null : '@$username';
  }

  String get displayName {
    final fullName = targetFullName?.trim();
    if (fullName != null && fullName.isNotEmpty) return fullName;

    final username = usernameLabel;
    if (username != null) return username;

    return 'کاربر سایمو';
  }

  String get subtitle {
    if (isPending) return 'در انتظار تأیید درخواست';
    return 'برای شروع گفتگو بزن';
  }
}

sealed class InboxEvent {
  const InboxEvent(this.typename);

  final String typename;

  factory InboxEvent.fromJson(Map<String, dynamic> json) {
    final typename = json['__typename']?.toString() ?? '';
    return switch (typename) {
      'NewMessageEvent' => NewMessageInboxEvent(
          message: ChatMessage.fromJson(
            (json['message'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{},
          ),
        ),
      'MessageEditedEvent' => MessageEditedInboxEvent(
          message: ChatMessage.fromJson(
            (json['message'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{},
          ),
        ),
      'MessageDeletedEvent' => MessageDeletedInboxEvent(
          messageID: json['messageID']?.toString() ?? '',
          chatID: json['chatID']?.toString() ?? '',
        ),
      'MessageSeenEvent' => MessageSeenInboxEvent(
          chatID: json['chatID']?.toString() ?? '',
          userID: json['userID']?.toString() ?? '',
          readAt: json['readAt']?.toString() ?? '',
        ),
      'ChatTypingEvent' => ChatTypingInboxEvent(
          chatID: json['chatID']?.toString() ?? '',
          userID: json['userID']?.toString() ?? '',
        ),
      'ChatPinnedEvent' => ChatPinnedInboxEvent(
          chatID: json['chatID']?.toString() ?? '',
          message: json['pinnedMessage'] is Map
              ? ChatMessage.fromJson((json['pinnedMessage'] as Map).cast<String, dynamic>())
              : null,
        ),
      'UserActivityEvent' => UserActivityInboxEvent(
          userID: json['userID']?.toString() ?? '',
          isOnline: json['isOnline'] == true,
          currentTaskName: json['currentTaskName']?.toString(),
        ),
      'CallUpdatedEvent' => CallUpdatedInboxEvent(
          VoiceCall.fromJson((json['call'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{}),
        ),
      _ => UnknownInboxEvent(typename),
    };
  }
}

/// A voice call started, was answered or ended.
class CallUpdatedInboxEvent extends InboxEvent {
  const CallUpdatedInboxEvent(this.call) : super('CallUpdatedEvent');

  final VoiceCall call;
}

class NewMessageInboxEvent extends InboxEvent {
  const NewMessageInboxEvent({
    required this.message,
  }) : super('NewMessageEvent');

  final ChatMessage message;
}

/// The sender changed the text of a message.
class MessageEditedInboxEvent extends InboxEvent {
  const MessageEditedInboxEvent({required this.message}) : super('MessageEditedEvent');

  final ChatMessage message;
}

class MessageDeletedInboxEvent extends InboxEvent {
  const MessageDeletedInboxEvent({
    required this.messageID,
    required this.chatID,
  }) : super('MessageDeletedEvent');

  final String messageID;
  final String chatID;
}

class MessageSeenInboxEvent extends InboxEvent {
  const MessageSeenInboxEvent({
    required this.chatID,
    required this.userID,
    required this.readAt,
  }) : super('MessageSeenEvent');

  final String chatID;
  final String userID;
  final String readAt;
}

class UserActivityInboxEvent extends InboxEvent {
  const UserActivityInboxEvent({
    required this.userID,
    required this.isOnline,
    this.currentTaskName,
  }) : super('UserActivityEvent');

  final String userID;
  final bool isOnline;
  final String? currentTaskName;
}

/// Someone in the chat is typing.
class ChatTypingInboxEvent extends InboxEvent {
  const ChatTypingInboxEvent({required this.chatID, required this.userID})
      : super('ChatTypingEvent');

  final String chatID;
  final String userID;
}

/// The chat's pinned message changed; [message] is null when unpinned.
class ChatPinnedInboxEvent extends InboxEvent {
  const ChatPinnedInboxEvent({required this.chatID, this.message})
      : super('ChatPinnedEvent');

  final String chatID;
  final ChatMessage? message;
}

class UnknownInboxEvent extends InboxEvent {
  const UnknownInboxEvent(super.typename);
}

class UserActivity {
  const UserActivity({
    required this.isOnline,
    this.currentTaskName,
  });

  final bool isOnline;
  final String? currentTaskName;
}
