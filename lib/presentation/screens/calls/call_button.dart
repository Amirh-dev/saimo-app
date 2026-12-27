import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/utils/colors.dart';

/// A round button of a call: mute, speaker, answer, hang up.
class CallButton extends StatelessWidget {
  const CallButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
    required this.onTap,
    this.size = 64,
  });

  /// Turns the student's own microphone off and on.
  CallButton.mute({Key? key, required CallStore store, double size = 64})
      : this(
          key: key,
          icon: store.muted ? IconsaxPlusBold.microphone_slash : IconsaxPlusBold.microphone_2,
          label: store.muted ? 'باز کردن میکروفون' : 'بستن میکروفون',
          size: size,
          color: store.muted ? AppColors.onDark : AppColors.black1,
          background: store.muted ? AppColors.inverse : AppColors.gray2,
          onTap: store.stage == CallStage.talking ? store.toggleMute : null,
        );

  /// Hangs up, or refuses a call that rings.
  CallButton.end({Key? key, required CallStore store, double size = 64})
      : this(
          key: key,
          icon: IconsaxPlusBold.call_slash,
          label: store.stage == CallStage.incoming ? 'رد کردن' : 'قطع تماس',
          size: size,
          color: AppColors.onDark,
          background: AppColors.errorColor,
          onTap: store.end,
        );

  final IconData icon;

  /// Read out by screen readers.
  final String label;
  final Color color;
  final Color background;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: background,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, color: color, size: size * 0.42),
            ),
          ),
        ),
      ),
    );
  }
}
