// ignore_for_file: deprecated_member_use

import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';

import 'chat_media_api.dart';

enum ChatAttachSource { camera, gallery, file }

/// The + sheet: camera, gallery or a file.
Future<ChatAttachSource?> showChatAttachSheet(BuildContext context) {
  return showReModalBottomSheet<ChatAttachSource>(
    context: context,
    builder: (context) => const ChatAttachSheet(),
  );
}

class ChatAttachSheet extends StatelessWidget {
  const ChatAttachSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(30), topRight: Radius.circular(30)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100)),
                ),
              ),
              const SizedBox(height: 16),
              const ReText('فرستادن',
                  fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.black1, textAlign: TextAlign.start),
              const SizedBox(height: 14),
              Row(
                children: [
                  _SourceTile(
                    key: const ValueKey('attach-camera'),
                    icon: Icons.photo_camera_outlined,
                    label: 'دوربین',
                    onTap: () => Navigator.of(context).pop(ChatAttachSource.camera),
                  ),
                  const SizedBox(width: 10),
                  _SourceTile(
                    key: const ValueKey('attach-gallery'),
                    icon: Icons.image_outlined,
                    label: 'گالری',
                    onTap: () => Navigator.of(context).pop(ChatAttachSource.gallery),
                  ),
                  const SizedBox(width: 10),
                  _SourceTile(
                    key: const ValueKey('attach-file'),
                    icon: Icons.description_outlined,
                    label: 'فایل',
                    onTap: () => Navigator.of(context).pop(ChatAttachSource.file),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ReText(
                'هر فایل تا ۱۵ مگابایت، عکس‌ها خودکار کم‌حجم می‌شن',
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.black1.withOpacity(0.45),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 92,
          decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(color: AppColors.white, shape: BoxShape.circle),
                child: Icon(icon, color: AppColors.black1, size: 21),
              ),
              const SizedBox(height: 8),
              ReText(label, fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.black1),
            ],
          ),
        ),
      ),
    );
  }
}

/// A file chosen to send.
class PickedChatFile {
  const PickedChatFile({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// A photo from the camera or gallery as it was taken: the editor works on
/// it at full size and shrinks it once, when it is sent.
Future<Uint8List?> pickChatPhoto(ChatAttachSource source) async {
  final file = await ImagePicker().pickImage(
    source: source == ChatAttachSource.camera ? ImageSource.camera : ImageSource.gallery,
  );
  return file?.readAsBytes();
}

/// Any document; throws [ChatUploadException] when it is over 15 MB.
Future<PickedChatFile?> pickChatFile() async {
  final result = await FilePicker.platform.pickFiles(withData: true);
  final file = result?.files.singleOrNull;
  if (file == null) return null;
  if (file.size > chatAttachmentMaxBytes) {
    throw const ChatUploadException('حجم فایل بیشتر از ۱۵ مگابایته.');
  }
  final bytes = file.bytes;
  if (bytes == null) throw const ChatUploadException('خوندن فایل ناموفق بود.');
  return PickedChatFile(bytes: bytes, name: file.name);
}
