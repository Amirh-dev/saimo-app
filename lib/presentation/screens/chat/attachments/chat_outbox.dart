import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat_models.dart';
import 'chat_media_api.dart';

/// A photo, voice note or file on its way: kept for retry.
class ChatOutgoingAttachment {
  ChatOutgoingAttachment({
    required this.kind,
    required this.bytes,
    required this.fileName,
    this.duration,
    this.waveform = const [],
    this.width,
    this.height,
    this.caption,
  });

  final ChatAttachmentKind kind;
  final Uint8List bytes;
  final String fileName;
  final Duration? duration;
  final List<int> waveform;
  final int? width;
  final int? height;
  final String? caption;

  /// The same stand-in text the server stores for old app versions.
  String get fallbackText =>
      caption ??
      switch (kind) {
        ChatAttachmentKind.image => '🖼 عکس',
        ChatAttachmentKind.voice => '🎤 پیام صوتی',
        ChatAttachmentKind.file => '📄 $fileName',
      };
}

/// One message in the outbox: its local bubble and how far the upload is.
class ChatOutboxItem {
  ChatOutboxItem._(this.chatID, this.attachment, this.message);

  final String chatID;
  final ChatOutgoingAttachment attachment;

  /// The local bubble: sending, or failed with a retry.
  ChatMessage message;

  /// 0-1 while uploading.
  double progress = 0;

  /// Why the last try failed.
  Object? error;

  ChatUpload? _upload;

  String get localID => message.id;
  bool get uploading => message.isSending && !message.isFailed;

  void cancel() => _upload?.cancel();
}

/// Uploads outlive the chat screen: closing the chat mid-upload keeps it
/// going, and opening the chat again shows it with its progress (or sent).
class ChatOutbox extends ChangeNotifier {
  ChatOutbox._();

  static final ChatOutbox instance = ChatOutbox._();

  final _items = <String, ChatOutboxItem>{};

  /// The server's message for each local one that went out.
  final _sent = <String, ChatMessage>{};

  /// Photos sent from this phone, by server message ID: shown from memory
  /// instead of downloaded again.
  final _sentImages = <String, Uint8List>{};

  List<ChatOutboxItem> itemsFor(String chatID) => [
        for (final item in _items.values)
          if (item.chatID == chatID) item,
      ];

  ChatOutboxItem? operator [](String localID) => _items[localID];

  ChatMessage? sentFor(String localID) => _sent[localID];

  Uint8List? sentImage(String messageID) => _sentImages[messageID];

  /// Shows [local] at once and sends it in the background.
  void send({
    required ChatMediaApi media,
    required ChatMessage local,
    required ChatOutgoingAttachment attachment,
  }) {
    _items[local.id]?.cancel();
    final item = ChatOutboxItem._(
      local.chatID,
      attachment,
      local.copyWith(isSending: true, isFailed: false),
    );
    _items[local.id] = item;
    notifyListeners();
    unawaited(_run(media, item));
  }

  /// Sends a failed item again.
  void retry(ChatMediaApi media, String localID) {
    final item = _items[localID];
    if (item == null || item.uploading) return;
    item
      ..message = item.message.copyWith(isSending: true, isFailed: false)
      ..progress = 0
      ..error = null;
    notifyListeners();
    unawaited(_run(media, item));
  }

  /// Stops and forgets an item (its bubble goes away).
  void discard(String localID) {
    final item = _items.remove(localID);
    if (item == null) return;
    item.cancel();
    notifyListeners();
  }

  Future<void> _run(ChatMediaApi media, ChatOutboxItem item) async {
    final a = item.attachment;
    final upload = media.upload(
      chatID: item.chatID,
      bytes: a.bytes,
      fileName: a.fileName,
      kind: a.kind,
      duration: a.duration,
      waveform: a.waveform,
    );
    item._upload = upload;
    final progress = upload.progress.listen((value) {
      item.progress = value;
      notifyListeners();
    });
    try {
      final attachmentID = await upload.done;
      final sent = await media.send(
        chatID: item.chatID,
        content: a.caption ?? '',
        replyToID: item.message.replyToID,
        attachmentID: attachmentID,
      );
      if (a.kind == ChatAttachmentKind.image) _sentImages[sent.id] = a.bytes;
      _sent[item.localID] = sent;
      if (identical(_items[item.localID], item)) _items.remove(item.localID);
    } catch (error) {
      if (!identical(_items[item.localID], item)) return;
      if (upload.isCancelled) {
        _items.remove(item.localID);
      } else {
        item
          ..message = item.message.copyWith(isSending: false, isFailed: true)
          ..error = error;
      }
    } finally {
      unawaited(progress.cancel());
      notifyListeners();
    }
  }

  @visibleForTesting
  void reset() {
    for (final item in _items.values) {
      item.cancel();
    }
    _items.clear();
    _sent.clear();
    _sentImages.clear();
  }
}
