// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:solar_icons/solar_icons.dart';
import 'package:simo_learn/utils/_utils.dart';

import '../chat_models.dart';
import 'chat_format.dart';

/// A short line describing a message: its text, or what it carries.
String chatMessagePreview(ChatMessage m) {
  final text = m.displayText.trim();
  if (text.isNotEmpty) return text;
  final a = m.attachment;
  if (a == null) return m.content;
  return switch (a.kind) {
    ChatAttachmentKind.image => 'عکس',
    ChatAttachmentKind.voice => 'پیام صوتی',
    ChatAttachmentKind.file => a.fileName,
  };
}

/// The pinned message, under the chat's header. Tap jumps to it.
class ChatPinnedBar extends StatelessWidget {
  const ChatPinnedBar({super.key, required this.message, required this.onTap, required this.onUnpin});

  final ChatMessage message;
  final VoidCallback onTap;
  final VoidCallback onUnpin;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('chat-pinned-bar'),
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 8, 14, 0),
        padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: AppColors.black.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          children: [
            Container(
                width: 3,
                height: 32,
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ReText('پیام سنجاق‌شده', fontSize: 10.5, fontWeight: FontWeight.w900, color: AppColors.primary),
                  ReText(
                    chatMessagePreview(message),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black1.withOpacity(0.8),
                    maxLines: 1,
                    textAlign: TextAlign.start,
                  ),
                ],
              ),
            ),
            GestureDetector(
              key: const ValueKey('chat-unpin'),
              onTap: onUnpin,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(Icons.push_pin_outlined, size: 18, color: AppColors.black1.withOpacity(0.45)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The header while searching the chat.
class ChatSearchHeader extends StatelessWidget {
  const ChatSearchHeader({
    super.key,
    required this.controller,
    required this.onClose,
    required this.position,
    required this.total,
    required this.loading,
    this.onOlder,
    this.onNewer,
  });

  final TextEditingController controller;
  final VoidCallback onClose;

  /// Up to the older result, down to the newer one; null at the ends.
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;

  /// 1-based; 0 with no results.
  final int position;
  final int total;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final hasQuery = controller.text.trim().length >= 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(38), bottomRight: Radius.circular(38)),
      ),
      child: Row(
        children: [
          GestureDetector(
            key: const ValueKey('chat-search-close'),
            onTap: onClose,
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(SolarIconsOutline.altArrowRight, color: AppColors.black1.withOpacity(0.72), size: 18),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(22)),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 19, color: AppColors.black1.withOpacity(0.45)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      key: const ValueKey('chat-search-field'),
                      controller: controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: AppFonts.iranSansVar,
                        fontSize: 12.5,
                        fontVariations: [FontVariation.weight(700)],
                        color: AppColors.black1,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'جستجو در گفتگو',
                        hintStyle: TextStyle(
                          fontFamily: AppFonts.iranSansVar,
                          fontSize: 12,
                          color: AppColors.black1.withOpacity(0.36),
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  if (loading)
                    const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.8))
                  else if (hasQuery)
                    ReText(
                      total == 0 ? 'پیدا نشد' : '${faDigits(position)} از ${faDigits(total)}',
                      key: const ValueKey('chat-search-count'),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black1.withOpacity(0.5),
                    ),
                ],
              ),
            ),
          ),
          if (total > 1) ...[
            const SizedBox(width: 4),
            _arrow(const ValueKey('chat-search-older'), Icons.keyboard_arrow_up_rounded, onOlder),
            _arrow(const ValueKey('chat-search-newer'), Icons.keyboard_arrow_down_rounded, onNewer),
          ],
        ],
      ),
    );
  }

  Widget _arrow(Key key, IconData icon, VoidCallback? onTap) => GestureDetector(
        key: key,
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 34,
          height: 42,
          child: Icon(icon, color: AppColors.black1.withOpacity(onTap == null ? 0.25 : 0.85), size: 26),
        ),
      );
}

/// [text] with every match of [query] marked, for search results.
List<TextSpan> highlightSpans(String text, String query, {required TextStyle style, required TextStyle mark}) {
  final q = query.trim();
  if (q.isEmpty) return [TextSpan(text: text, style: style)];
  final lower = text.toLowerCase(), lq = q.toLowerCase();
  final spans = <TextSpan>[];
  var start = 0;
  while (true) {
    final i = lower.indexOf(lq, start);
    if (i < 0) break;
    if (i > start) spans.add(TextSpan(text: text.substring(start, i), style: style));
    spans.add(TextSpan(text: text.substring(i, i + q.length), style: mark));
    start = i + q.length;
  }
  if (start < text.length) spans.add(TextSpan(text: text.substring(start), style: style));
  return spans;
}
