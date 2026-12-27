import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Shown over the tasks once one is created: it is in, and the next one is a
/// tap away, where the thumb already is.
class TaskAddedBar extends StatelessWidget {
  const TaskAddedBar(
      {super.key, required this.detail, required this.onAddAnother});

  /// When and how long: «برای امروز، ۴۵ دقیقه».
  final String detail;
  final VoidCallback onAddAnother;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: Colors.transparent,
        child: Container(
          key: const ValueKey('task-added-bar'),
          height: 64,
          padding: const EdgeInsetsDirectional.only(start: 18, end: 8),
          decoration: BoxDecoration(
            color: AppColors.inverse,
            borderRadius: BorderRadius.circular(100),
            boxShadow: [
              BoxShadow(
                color: AppColors.scrim.withValues(alpha: 0.2),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  size: 26, color: AppColors.done),
              const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ReText(
                        'تسک ساخته شد',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.onDark,
                        maxLines: 1,
                        textAlign: TextAlign.right,
                      ),
                      ReText(
                        detail,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onDark.withValues(alpha: 0.7),
                        maxLines: 1,
                        textAlign: TextAlign.right,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                child: GestureDetector(
                  key: const ValueKey('task-added-another'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onAddAnother,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded,
                            size: 19, color: AppColors.onDark),
                        SizedBox(width: 5),
                        ReText(
                          'ساخت یه تسک دیگه',
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: AppColors.onDark,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
