import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:simo_learn/data/graphql/graphql_endpoints.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/http/app_http_client.dart';
import 'package:simo_learn/features/counselor_exam/counselor_exam.dart';

import '../chat_models.dart';
import 'chat_upload_transport.dart';

/// Limits the server enforces; checked here first so the user hears at once.
const int chatAttachmentMaxBytes = 15 * 1024 * 1024;
const Duration chatVoiceMaxDuration = Duration(minutes: 5);

/// A failed chat upload, with a message ready to show.
class ChatUploadException implements Exception {
  const ChatUploadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One upload in progress: watch [progress] (0-1), await [done] for the
/// attachment id, or [cancel] it.
class ChatUpload {
  ChatUpload._();

  final _progress = StreamController<double>.broadcast();
  final _done = Completer<String>();
  bool _cancelled = false;
  void Function()? _abort;

  Stream<double> get progress => _progress.stream;
  Future<String> get done => _done.future;
  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled || _done.isCompleted) return;
    _cancelled = true;
    _abort?.call();
    _done.completeError(const ChatUploadException('لغو شد'));
    _progress.close();
  }
}

/// Photos, voice notes and files in chats, the pinned message, typing and
/// search. Uses raw GraphQL: the generated Ferry documents predate these
/// fields.
class ChatMediaApi {
  ChatMediaApi(this._graphql, {http.Client? client})
      : _client = client ?? appHttpClient,
        _browser = browserUploads && client == null;

  final GraphQLRepository _graphql;
  final http.Client _client;
  final bool _browser;

  static Uri _endpoint(String path) => Uri.parse(GraphQLEndpoints.http).replace(path: path, query: null);

  /// Uploads a file for [chatID]. With [teamUserID] an administrator sends
  /// as the team (not used in the app, kept for parity with the panel).
  ChatUpload upload({
    required String chatID,
    required Uint8List bytes,
    required String fileName,
    required ChatAttachmentKind kind,
    Duration? duration,
    List<int> waveform = const [],
  }) {
    final upload = ChatUpload._();
    if (bytes.length > chatAttachmentMaxBytes) {
      upload._done.completeError(const ChatUploadException('حجم فایل بیشتر از ۱۵ مگابایته.'));
      return upload;
    }
    unawaited(_send(upload, chatID, bytes, fileName, kind, duration, waveform));
    return upload;
  }

  Future<void> _send(
    ChatUpload upload,
    String chatID,
    Uint8List bytes,
    String fileName,
    ChatAttachmentKind kind,
    Duration? duration,
    List<int> waveform,
  ) async {
    var authRetried = false, connectionRetried = false;
    try {
      while (true) {
        final token = await _graphql.ensureValidAccessToken(forceRefresh: authRetried);
        if (token == null || token.isEmpty) {
          throw const ChatUploadException('لطفاً دوباره وارد حسابت شو.');
        }
        final form = http.MultipartRequest('POST', _endpoint('/uploads/chat/$chatID'))
          ..fields['kind'] = switch (kind) {
            ChatAttachmentKind.image => 'IMAGE',
            ChatAttachmentKind.voice => 'VOICE',
            ChatAttachmentKind.file => 'FILE',
          }
          ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));
        if (duration != null) form.fields['durationMs'] = '${duration.inMilliseconds}';
        if (waveform.isNotEmpty) form.fields['waveform'] = waveform.join(',');

        // finalize() first: it creates the multipart boundary and puts it in
        // the content-type header; without it the server cannot read the file.
        final body = await form.finalize().toBytes();
        final headers = {...form.headers, 'Authorization': 'Bearer $token'};
        void sentSoFar(int sent) {
          if (upload.isCancelled || upload._progress.isClosed || body.isEmpty) return;
          // The last part waits for the server's answer that it kept the file.
          upload._progress.add(math.min(.95, sent / body.length));
        }

        // Cancel and the time limit stop only this request: the connection
        // is shared with the rest of the app.
        final stop = Completer<void>();
        void abort() {
          if (!stop.isCompleted) stop.complete();
        }

        upload._abort = abort;
        if (upload.isCancelled) return;
        final limit = Timer(const Duration(minutes: 10), abort);
        final http.Response response;
        try {
          // Progress counts the bytes the connection has taken, not the ones
          // handed to it: otherwise the ring is full long before the file is.
          response = _browser
              ? await browserUpload(
                  url: form.url,
                  headers: headers,
                  body: body,
                  onSent: sentSoFar,
                  abortTrigger: stop.future,
                )
              : await http.Response.fromStream(
                  await _client.send(_PulledUpload(form.url, body, sentSoFar, stop.future)..headers.addAll(headers)),
                );
        } catch (_) {
          // A kept-open connection the network dropped fails before any
          // answer: try once more, on a new one.
          if (stop.isCompleted || connectionRetried) rethrow;
          connectionRetried = true;
          continue;
        } finally {
          limit.cancel();
        }
        if (upload.isCancelled) return;
        if (response.statusCode == 401) {
          if (authRetried) throw const ChatUploadException('لطفاً دوباره وارد حسابت شو.');
          authRetried = true;
          continue;
        }
        final id = _uploadedID(response);
        if (!upload._done.isCompleted) upload._done.complete(id);
        return;
      }
    } catch (error) {
      if (upload._done.isCompleted) return;
      upload._done.completeError(error is ChatUploadException
          ? error
          : const ChatUploadException('فرستادن فایل ناموفق بود. دوباره امتحان کن.'));
    } finally {
      if (!upload._progress.isClosed) unawaited(upload._progress.close());
    }
  }

  static String _uploadedID(http.Response response) {
    Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } catch (_) {}
    final json = body is Map<String, dynamic> ? body : const <String, dynamic>{};
    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = json['data'];
      final id = data is Map ? data['id'] : null;
      if (id is String && id.isNotEmpty) return id;
    }
    final message = json['message'];
    if (message is String && message.isNotEmpty && RegExp(r'[؀-ۿ]').hasMatch(message)) {
      throw ChatUploadException(message);
    }
    throw ChatUploadException(switch (response.statusCode) {
      413 => 'حجم فایل بیشتر از ۱۵ مگابایته.',
      403 => 'تو این گفتگو نمی‌تونی فایل بفرستی.',
      _ => 'فرستادن فایل ناموفق بود. دوباره امتحان کن.',
    });
  }

  /// One page of a chat's messages, newest first, each with its attachment:
  /// one request, so a message never shows without its photo or voice.
  Future<List<ChatMessage>> messages({
    required String chatID,
    int limit = 30,
    int offset = 0,
  }) async {
    final data = await _graphql.rawRequest(
      query: '''
query ChatMessages(\$chatID: UUID!, \$limit: Int, \$offset: Int) {
  getChatMessages(chatID: \$chatID, limit: \$limit, offset: \$offset) { $_messageFields }
}''',
      variables: {'chatID': chatID, 'limit': limit, 'offset': offset},
    );
    final list = data['getChatMessages'];
    return [
      if (list is List)
        for (final raw in list)
          if (raw is Map) ChatMessage.fromJson(raw.cast<String, dynamic>()),
    ];
  }

  /// The attachments of one page of messages, by message ID.
  Future<Map<String, ChatAttachment>> attachments({
    required String chatID,
    int limit = 30,
    int offset = 0,
  }) async {
    final data = await _graphql.rawRequest(
      query: '''
query ChatAttachments(\$chatID: UUID!, \$limit: Int, \$offset: Int) {
  getChatMessages(chatID: \$chatID, limit: \$limit, offset: \$offset) { id $chatAttachmentFields }
}''',
      variables: {'chatID': chatID, 'limit': limit, 'offset': offset},
    );
    final list = data['getChatMessages'];
    return {
      if (list is List)
        for (final raw in list)
          if (raw is Map && ChatAttachment.fromJson(raw['attachment']) != null)
            raw['id'].toString(): ChatAttachment.fromJson(raw['attachment'])!,
    };
  }

  /// Sends a message, with an uploaded attachment when [attachmentID] is set.
  Future<ChatMessage> send({
    required String chatID,
    required String content,
    String? replyToID,
    String? attachmentID,
  }) async {
    final data = await _graphql.rawRequest(
      query: '''
mutation SendChatMessage(\$input: SendMessageInput!) {
  sendMessage(input: \$input) { $_messageFields }
}''',
      variables: {
        'input': {
          'chatID': chatID,
          'content': content,
          if (replyToID != null && replyToID.isNotEmpty) 'replyToID': replyToID,
          if (attachmentID != null) 'attachmentID': attachmentID,
        },
      },
    );
    final sent = data['sendMessage'];
    if (sent is Map) return ChatMessage.fromJson(sent.cast<String, dynamic>());
    throw const GraphQLRawException('ارسال پیام ناموفق بود');
  }

  /// Changes the text of the user's own message, or an attachment's caption
  /// (which may become empty), within [ChatMessage.editWindow].
  Future<ChatMessage> edit(String messageID, String content) async {
    final data = await _graphql.rawRequest(
      query: '''
mutation EditChatMessage(\$messageID: UUID!, \$content: String!) {
  editMessage(messageID: \$messageID, content: \$content) { $_messageFields }
}''',
      variables: {'messageID': messageID, 'content': content},
    );
    final edited = data['editMessage'];
    if (edited is Map) return ChatMessage.fromJson(edited.cast<String, dynamic>());
    throw const GraphQLRawException('ویرایش پیام ناموفق بود');
  }

  Future<ChatMessage?> pinnedMessage(String chatID) async {
    final data = await _graphql.rawRequest(
      query: '''
query ChatPinned(\$chatID: UUID!) { chatPinnedMessage(chatID: \$chatID) { $_messageFields } }''',
      variables: {'chatID': chatID},
    );
    final raw = data['chatPinnedMessage'];
    return raw is Map ? ChatMessage.fromJson(raw.cast<String, dynamic>()) : null;
  }

  /// When the other side last read the chat (null: not yet); my messages up
  /// to it show two ticks. Servers before Dec 2026 lack the field and throw.
  Future<String?> peerReadAt(String chatID) async {
    final data = await _graphql.rawRequest(
      query: r'''
query ChatPeerReadAt($chatID: UUID!) { chatPeerReadAt(chatID: $chatID) }''',
      variables: {'chatID': chatID},
    );
    final raw = data['chatPeerReadAt']?.toString();
    return raw == null || raw.isEmpty ? null : raw;
  }

  /// Pins [messageID], or unpins with null.
  Future<void> pin(String chatID, String? messageID) => _graphql.rawRequest(
        query: r'''
mutation PinChatMessage($chatID: UUID!, $messageID: UUID) {
  pinChatMessage(chatID: $chatID, messageID: $messageID) { id }
}''',
        variables: {'chatID': chatID, 'messageID': messageID},
      );

  Future<void> typing(String chatID) => _graphql.rawRequest(
        query: r'mutation ChatTyping($chatID: UUID!) { setChatTyping(chatID: $chatID) }',
        variables: {'chatID': chatID},
      );

  Future<List<ChatMessage>> search(String chatID, String query) async {
    final data = await _graphql.rawRequest(
      query: '''
query SearchChat(\$chatID: UUID!, \$query: String!) {
  searchChatMessages(chatID: \$chatID, query: \$query, limit: 50) { $_messageFields }
}''',
      variables: {'chatID': chatID, 'query': query},
    );
    final list = data['searchChatMessages'];
    return [
      if (list is List)
        for (final raw in list)
          if (raw is Map) ChatMessage.fromJson(raw.cast<String, dynamic>()),
    ];
  }

  static const String _messageFields =
      'id content type chatID senderID replyToID isDeleted deletedAt createdAt updatedAt editedAt '
      'replyTo { id content senderID createdAt } sender { id } $chatAttachmentFields $chatCallFields $chatExamFields';
}

/// A request body handed over in pieces only as fast as the connection takes
/// them, so [onSent] follows the bytes that have really left.
class _PulledUpload extends http.BaseRequest with http.Abortable {
  _PulledUpload(Uri url, this._body, this._onSent, this.abortTrigger) : super('POST', url) {
    contentLength = _body.length;
  }

  @override
  final Future<void> abortTrigger;

  static const int _piece = 32 * 1024;

  final Uint8List _body;
  final void Function(int sent) _onSent;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(_pieces());
  }

  Stream<List<int>> _pieces() async* {
    for (var from = 0; from < _body.length; from += _piece) {
      final to = math.min(from + _piece, _body.length);
      // Resumes once the reader wants more, so the piece before has gone.
      yield Uint8List.sublistView(_body, from, to);
      _onSent(to);
    }
  }
}
