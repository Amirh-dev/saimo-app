// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/presentation/widgets/_widgets.dart';
import 'package:simo_learn/utils/_utils.dart';

import 'chat_format.dart';

// The chat's notices: what is not a message looks different from messages.
// Dates are dark capsules, events are low cards with a coloured icon, new
// messages get a blue band, typing is a bubble of moving dots.

/// «امروز»، «دیروز»، «۱۶ آذر» (with the year when it is not this year).
String chatDayLabel(DateTime day, {DateTime? now}) {
  final today = DateUtils.dateOnly(now ?? DateTime.now());
  // Server times are UTC; the day is the one on the phone's clock.
  final d = DateUtils.dateOnly(day.toLocal());
  final diff = today.difference(d).inDays;
  if (diff == 0) return 'امروز';
  if (diff == 1) return 'دیروز';
  final j = Jalali.fromDateTime(d);
  final thisYear = Jalali.fromDateTime(today).year == j.year;
  return faDigits(thisYear ? '${j.day} ${j.formatter.mN}' : '${j.day} ${j.formatter.mN} ${j.year}');
}

class ChatDayChip extends StatelessWidget {
  const ChatDayChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(99)),
          child: ReText(label, fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.onDark),
        ),
      ),
    );
  }
}

/// «۲ پیام تازه» above the first message that came while away.
class ChatUnreadDivider extends StatelessWidget {
  const ChatUnreadDivider({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final tint = AppColors.secondary.withOpacity(0.10);
    return Container(
      key: const ValueKey('chat-unread-divider'),
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [tint.withOpacity(0), tint, tint, tint.withOpacity(0)], stops: const [0, .2, .8, 1]),
      ),
      child: ReText(
        count == 1 ? 'یک پیام تازه' : '${faDigits(count)} پیام تازه',
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        color: AppColors.secondaryInk,
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// A low card for something that happened in the chat (deleted, pinned, …).
class ChatEventCard extends StatelessWidget {
  const ChatEventCard({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: AppColors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReText(title, fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.black1, textAlign: TextAlign.start, maxLines: 1),
                  if (subtitle != null)
                    ReText(subtitle!, fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.gray, textAlign: TextAlign.start, maxLines: 1),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three dots breathing on the other side's bubble while they type.
class ChatTypingBubble extends StatefulWidget {
  const ChatTypingBubble({super.key});

  @override
  State<ChatTypingBubble> createState() => _ChatTypingBubbleState();
}

class _ChatTypingBubbleState extends State<ChatTypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('chat-typing-bubble'),
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(4),
            ),
          ),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Opacity(
                    opacity: 0.35 + 0.65 * _pulse((_c.value - i * 0.18) % 1),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: AppColors.inverse, shape: BoxShape.circle),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static double _pulse(double t) => t < 0.5 ? t * 2 : (1 - t) * 2;
}
