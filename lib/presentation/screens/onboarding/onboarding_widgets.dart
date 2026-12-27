import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// A dark speech bubble pointing up at the control it is about. Tapping it
/// does what that control does.
class OnboardingHint extends StatelessWidget {
  const OnboardingHint({
    super.key,
    required this.text,
    required this.onTap,
    this.arrowAlignment = Alignment.centerLeft,
    this.arrowInset = 52,
  });

  final String text;
  final VoidCallback onTap;

  /// Which end of the bubble the arrow sits near.
  final Alignment arrowAlignment;

  /// How far the arrow's centre is from that end.
  final double arrowInset;

  @override
  Widget build(BuildContext context) {
    final fromLeft = arrowAlignment.x < 0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment:
            fromLeft ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Padding(
            padding: EdgeInsets.only(
              left: fromLeft ? arrowInset - 8 : 0,
              right: fromLeft ? 0 : arrowInset - 8,
            ),
            child: const CustomPaint(
              size: Size(16, 8),
              painter: _ArrowPainter(AppColors.black1),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.inverse,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.scrim.withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ReText(
              text,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: AppColors.onDark,
              textAlign: TextAlign.right,
              overflow: TextOverflow.visible,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(size.width / 2 - 2, -1, size.width / 2, 0)
      ..quadraticBezierTo(size.width / 2 + 2, -1, size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => oldDelegate.color != color;
}

/// After the first finished task: a short well done, then an offer to plan
/// with a counselor. Resolves to true when the student wants to see the
/// counselors.
Future<bool> showFirstTaskDoneSheet(
  BuildContext context, {
  required String title,
  required int minutes,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.whiteSec,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (_) => _FirstTaskDoneSheet(title: title, minutes: minutes),
  );
  return result ?? false;
}

class _FirstTaskDoneSheet extends StatelessWidget {
  const _FirstTaskDoneSheet({required this.title, required this.minutes});

  final String title;
  final int minutes;

  String get _summary {
    final name = title.trim();
    if (minutes <= 0) return name;
    final time = convertToPersianNumbers('$minutes دقیقه');
    return name.isEmpty ? time : '$time $name';
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SafeArea(
        top: false,
        child: Padding(
          key: const ValueKey('onboarding-first-task-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.gray2,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.done.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 34, color: AppColors.done),
                ),
              ),
              const SizedBox(height: 12),
              const ReText(
                'اولین تسک انجام شد',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.black1,
                textAlign: TextAlign.center,
              ),
              if (_summary.isNotEmpty) ...[
                const SizedBox(height: 4),
                ReText(
                  _summary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.gray,
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.gray1,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(SolarIconsBold.userSpeakRounded,
                              size: 20, color: AppColors.secondaryInk),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: ReText(
                            'برنامه‌ریزی با مشاور',
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: AppColors.black1,
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ReButton(
                      key: const ValueKey('onboarding-see-counselors'),
                      text: 'دیدن مشاوران',
                      onPressed: () => Navigator.of(context).pop(true),
                      background: AppColors.secondary,
                      color: AppColors.secondary,
                      textColor: AppColors.onDark,
                      height: 44,
                      borderRadius: 100,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              ReButton(
                key: const ValueKey('onboarding-first-task-continue'),
                text: 'ادامه',
                onPressed: () => Navigator.of(context).pop(false),
                background: AppColors.primary,
                color: AppColors.primary,
                textColor: AppColors.onDark,
                height: 54,
                borderRadius: 100,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
