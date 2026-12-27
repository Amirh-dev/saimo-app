import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:simo_learn/features/calls/call_store.dart';
import 'package:simo_learn/utils/colors.dart';

import 'call_button.dart';

/// What can be done with the call at this moment, as small round buttons:
/// answer or come back, mute, and hang up.
class CallActions extends StatelessWidget {
  const CallActions({super.key, required this.store, required this.size});

  final CallStore store;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (store.stage == CallStage.over) {
      return SizedBox.square(
        dimension: size,
        child: Icon(IconsaxPlusBold.call_slash, size: size * 0.48, color: AppColors.errorColor),
      );
    }
    final incoming = store.stage == CallStage.incoming;
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      children: [
        if (incoming || store.stage == CallStage.away) ...[
          CallButton(
            icon: IconsaxPlusBold.call,
            label: incoming ? 'جواب دادن' : 'برگشت به تماس',
            size: size,
            color: AppColors.onDark,
            background: AppColors.success,
            onTap: incoming ? store.answer : store.rejoin,
          ),
          const SizedBox(width: 8),
        ] else if (store.stage == CallStage.talking) ...[
          CallButton.mute(store: store, size: size),
          const SizedBox(width: 8),
        ],
        CallButton.end(store: store, size: size),
      ],
    );
  }
}
