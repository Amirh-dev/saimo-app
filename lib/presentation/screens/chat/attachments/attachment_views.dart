// ignore_for_file: deprecated_member_use

import 'dart:io' show Directory, Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:simo_learn/data/http/app_http_client.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:simo_learn/utils/image_disk_cache.dart';
import 'package:url_launcher/url_launcher.dart';

import '../chat_models.dart';
import 'chat_format.dart';
import 'voice_player.dart';

/// Chat photos are kept on disk by file id: their signed links change every
/// few hours, the file never does.
final Map<String, String> _chatFileLinks = {};

final ImageDiskCache chatImageCache = ImageDiskCache(
  directory: () async {
    final base = await getApplicationCacheDirectory();
    return Directory('${base.path}${Platform.pathSeparator}chat_images');
  },
  fetch: (key, onProgress) async {
    final url = _chatFileLinks[key];
    if (url == null) throw StateError('no link for $key');
    final response = await appHttpClient.send(http.Request('GET', Uri.parse(url)));
    if (response.statusCode != 200) throw http.ClientException('HTTP ${response.statusCode}');
    final total = response.contentLength;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response.stream) {
      bytes.add(chunk);
      onProgress(bytes.length, total);
    }
    return bytes.takeBytes();
  },
);

/// How chat photos load; tests swap it for pictures on disk.
ImageProvider Function(ChatAttachment a) chatImageProvider = defaultChatImageProvider;

ImageProvider defaultChatImageProvider(ChatAttachment a) {
  if (kIsWeb) return NetworkImage(a.url!);
  final key = 'chat-file:${a.id}';
  _chatFileLinks[key] = a.url!;
  return CachedNetImage(key, cache: chatImageCache);
}

/// The size a photo takes in a bubble: its own shape, kept between tall and
/// wide limits, at most [maxWidth] wide.
Size chatPhotoSize({int? width, int? height, double maxWidth = 240}) {
  final w = (width ?? 4).toDouble(), h = (height ?? 3).toDouble();
  final ratio = (w / h).clamp(0.62, 1.7);
  final shownW = maxWidth;
  return Size(shownW, shownW / ratio);
}

/// A photo in a bubble; tap opens it full screen.
class ChatPhotoView extends StatelessWidget {
  const ChatPhotoView({
    super.key,
    required this.attachment,
    this.localBytes,
    this.uploadProgress,
    this.onCancelUpload,
    this.width = 240,
    this.radius = 16,
  });

  final ChatAttachment? attachment;

  /// How wide it is shown, and its corners (0 when the bubble rounds it).
  final double width;
  final double radius;

  /// The picture being sent, before it has a link.
  final Uint8List? localBytes;
  final double? uploadProgress;
  final VoidCallback? onCancelUpload;

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    final size = chatPhotoSize(width: a?.width, height: a?.height, maxWidth: width);
    final ImageProvider? image =
        localBytes != null ? MemoryImage(localBytes!) : (a?.url != null ? chatImageProvider(a!) : null);

    return GestureDetector(
      onTap: image == null || uploadProgress != null
          ? null
          : () => Navigator.of(context).push(PageRouteBuilder<void>(
                opaque: false,
                barrierColor: Colors.black,
                pageBuilder: (_, __, ___) => ChatPhotoViewer(image: image, heroTag: 'chat-photo-${a?.id}'),
                transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
              )),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: AppColors.gray2),
              if (image != null)
                Hero(
                  tag: 'chat-photo-${a?.id}',
                  child: Image(
                    image: image,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => const _MissingFile(),
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.gray),
                            ),
                          ),
                  ),
                )
              else
                const _MissingFile(),
              if (uploadProgress != null)
                ColoredBox(
                  color: AppColors.inverse.withOpacity(0.32),
                  child: Center(
                    child: UploadRing(progress: uploadProgress!, onCancel: onCancelUpload),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A round progress ring with a cancel cross in the middle.
class UploadRing extends StatelessWidget {
  const UploadRing({super.key, required this.progress, this.onCancel, this.dark = false});

  final double progress;
  final VoidCallback? onCancel;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? AppColors.black1 : AppColors.onDark;
    return GestureDetector(
      key: const ValueKey('upload-cancel'),
      onTap: onCancel,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: dark ? AppColors.gray1 : AppColors.inverse.withOpacity(0.45),
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                value: progress < 0.02 ? null : progress,
                strokeWidth: 2.6,
                color: fg,
                backgroundColor: fg.withOpacity(0.22),
              ),
            ),
            Icon(Icons.close_rounded, color: fg, size: 20),
          ],
        ),
      ),
    );
  }
}

class _MissingFile extends StatelessWidget {
  const _MissingFile();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Icon(Icons.image_not_supported_outlined, color: AppColors.gray, size: 28),
    );
  }
}

/// A photo full screen: pinch to zoom, tap or swipe down to close.
class ChatPhotoViewer extends StatelessWidget {
  const ChatPhotoViewer({super.key, required this.image, required this.heroTag});

  final ImageProvider image;
  final String heroTag;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0).abs() > 600) Navigator.of(context).pop();
                },
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(child: Hero(tag: heroTag, child: Image(image: image, fit: BoxFit.contain))),
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 12,
              left: 16,
              child: GestureDetector(
                key: const ValueKey('photo-viewer-close'),
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.14), shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A document in a bubble: its type, name and size; tap opens it.
class ChatFileView extends StatelessWidget {
  const ChatFileView({
    super.key,
    required this.fileName,
    required this.size,
    this.attachment,
    this.uploadProgress,
    this.onCancelUpload,
    this.isMine = false,
  });

  final String fileName;
  final int size;
  final ChatAttachment? attachment;
  final double? uploadProgress;
  final VoidCallback? onCancelUpload;
  final bool isMine;

  String get _ext {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return 'FILE';
    final e = fileName.substring(dot + 1).toUpperCase();
    return e.length > 4 ? e.substring(0, 4) : e;
  }

  /// The tile's colours by kind of document: PDF red, Word blue, Excel
  /// green, PowerPoint amber, anything else grey.
  (Color, Color) get _tone => switch (_ext) {
        'PDF' => (const ThemeColor(0xFFFFE4DF, 0xFF3B2A39), const Color(0xFFD6402A)),
        'DOC' || 'DOCX' => (const ThemeColor(0xFFE1E8FF, 0xFF212C53), const Color(0xFF3758D6)),
        'XLS' || 'XLSX' => (const ThemeColor(0xFFDCF5E6, 0xFF214344), const Color(0xFF1D8A4A)),
        'PPT' || 'PPTX' => (const ThemeColor(0xFFFFF0D6, 0xFF493C36), const Color(0xFFB7791F)),
        _ => (AppColors.gray1, AppColors.black1),
      };

  Future<void> _open(BuildContext context) async {
    final url = attachment?.url;
    if (url == null) return;
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showReToast(context, 'باز کردن فایل ناموفق بود. دوباره امتحان کن.', ReToastType.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expired = attachment?.expired == true;
    return GestureDetector(
      key: const ValueKey('chat-file'),
      onTap: uploadProgress != null || expired ? null : () => _open(context),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 232,
        child: Row(
          children: [
            if (uploadProgress != null)
              UploadRing(progress: uploadProgress!, onCancel: onCancelUpload, dark: !isMine)
            else
              Container(
                width: 46,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _tone.$1,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: ReText(
                  _ext,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: _tone.$2,
                  textDirection: TextDirection.ltr,
                ),
              ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReText(
                    fileName,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: isMine ? AppColors.onDark : AppColors.black1,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                  ),
                  const SizedBox(height: 2),
                  ReText(
                    expired
                        ? 'این فایل دیگه در دسترس نیست'
                        : uploadProgress != null
                            ? 'در حال فرستادن، ${faDigits((uploadProgress! * 100).round())}٪'
                            : '${fileSizeLabel(size)}، بزن تا باز بشه',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isMine ? AppColors.onDark.withOpacity(0.75) : AppColors.gray,
                    maxLines: 1,
                    textAlign: TextAlign.right,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A photo or voice note whose file is gone.
class ChatExpiredView extends StatelessWidget {
  const ChatExpiredView({super.key, required this.kind, this.isMine = false});

  final ChatAttachmentKind kind;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          kind == ChatAttachmentKind.voice ? Icons.mic_off_rounded : Icons.image_not_supported_outlined,
          size: 18,
          color: isMine ? AppColors.onDark.withOpacity(0.75) : AppColors.gray,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: ReText(
            kind == ChatAttachmentKind.voice ? 'این پیام صوتی دیگه در دسترس نیست' : 'این عکس دیگه در دسترس نیست',
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isMine ? AppColors.onDark.withOpacity(0.75) : AppColors.gray,
            maxLines: 2,
          ),
        ),
      ],
    );
  }
}

/// What a message's attachment shows in its bubble, by kind.
class ChatAttachmentContent extends StatelessWidget {
  const ChatAttachmentContent({
    super.key,
    required this.attachment,
    required this.isMine,
    this.localBytes,
    this.uploadProgress,
    this.onCancelUpload,
    this.photoWidth = 240,
    this.photoRadius = 16,
  });

  final ChatAttachment attachment;
  final bool isMine;
  final double photoWidth;
  final double photoRadius;
  final Uint8List? localBytes;
  final double? uploadProgress;
  final VoidCallback? onCancelUpload;

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    if (a.expired && localBytes == null) {
      return a.kind == ChatAttachmentKind.file
          ? ChatFileView(fileName: a.fileName, size: a.size, attachment: a, isMine: isMine)
          : ChatExpiredView(kind: a.kind, isMine: isMine);
    }
    return switch (a.kind) {
      ChatAttachmentKind.image => ChatPhotoView(
          attachment: a,
          localBytes: localBytes,
          uploadProgress: uploadProgress,
          onCancelUpload: onCancelUpload,
          width: photoWidth,
          radius: photoRadius,
        ),
      ChatAttachmentKind.voice => VoiceNoteView(attachment: a, isMine: isMine, uploadProgress: uploadProgress),
      ChatAttachmentKind.file => ChatFileView(
          fileName: a.fileName,
          size: a.size,
          attachment: a,
          isMine: isMine,
          uploadProgress: uploadProgress,
          onCancelUpload: onCancelUpload,
        ),
    };
  }
}
