import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// Says that the call is being recorded: a quiet pill, with only its small
/// dot in red.
class RecordingBadge extends StatefulWidget {
  const RecordingBadge({super.key});

  @override
  State<RecordingBadge> createState() => _RecordingBadgeState();
}

class _RecordingBadgeState extends State<RecordingBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    lowerBound: 0.35,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: AppColors.gray2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          FadeTransition(
            opacity: _pulse,
            child: const DecoratedBox(
              decoration: BoxDecoration(color: AppColors.errorColor, shape: BoxShape.circle),
              child: SizedBox.square(dimension: 8),
            ),
          ),
          const SizedBox(width: 8),
          const ReText('در حال ضبط', fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.black1),
        ],
      ),
    );
  }
}
