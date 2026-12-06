import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/free_study/free_study.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Free study from an empty desk: only how long, at most
/// [kFreeStudyMaxChosenMinutes] minutes. Resolves to the minutes.
Future<int?> showDeskFreeSheet(BuildContext context) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const DeskFreeSheet(),
  );
}

class DeskFreeSheet extends StatefulWidget {
  const DeskFreeSheet({super.key});

  @override
  State<DeskFreeSheet> createState() => _DeskFreeSheetState();
}

class _DeskFreeSheetState extends State<DeskFreeSheet> {
  static const _step = 5;
  static const _presets = [15, 25, 45, 60, 90, 120];

  int _minutes = 45;

  void _set(int minutes) {
    final next = minutes.clamp(_step, kFreeStudyMaxChosenMinutes);
    if (next == _minutes) return;
    HapticFeedback.selectionClick();
    setState(() => _minutes = next);
  }

  void _start() => Navigator.of(context).pop(_minutes);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.zero,
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10),
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(color: const Color(0xFFDCDDE3), borderRadius: BorderRadius.circular(100)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const Expanded(
                        child: ReText('چند دقیقه می‌خونی؟', textAlign: TextAlign.right, fontSize: 18, fontWeight: 1000),
                      ),
                      Semantics(
                        button: true,
                        label: 'بستن',
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded, size: 20, color: AppColors.black1),
                          ),
                        ),
                      ),
                    ],
                  ),
                  ReText(
                    'حداکثر ${convertToPersianNumbers('$kFreeStudyMaxChosenMinutes')} دقیقه؛ آخرش تایمر خودش تموم می‌شه.',
                    textAlign: TextAlign.right,
                    fontSize: 12.5,
                    color: AppColors.gray,
                    fontWeight: FontWeight.w600,
                  ),
                  const SizedBox(height: 18),
                  // The length, with − and + in 5-minute steps.
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Round(
                        key: const ValueKey('desk-free-more'),
                        icon: Icons.add_rounded,
                        onTap: _minutes >= kFreeStudyMaxChosenMinutes ? null : () => _set(_minutes + _step),
                      ),
                      SizedBox(
                        width: 150,
                        child: Column(
                          children: [
                            ReText(
                              convertToPersianNumbers('$_minutes'),
                              key: const ValueKey('desk-free-minutes'),
                              fontSize: 44,
                              fontWeight: 1000,
                              textAlign: TextAlign.center,
                              lineHeight: 1.1,
                            ),
                            const ReText('دقیقه', fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.gray),
                          ],
                        ),
                      ),
                      _Round(
                        key: const ValueKey('desk-free-less'),
                        icon: Icons.remove_rounded,
                        onTap: _minutes <= _step ? null : () => _set(_minutes - _step),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final m in _presets)
                        GestureDetector(
                          key: ValueKey('desk-free-preset-$m'),
                          onTap: () => _set(m),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: m == _minutes ? AppColors.black1 : AppColors.gray1,
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: ReText(
                              convertToPersianNumbers('$m'),
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: m == _minutes ? AppColors.white : AppColors.black1,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      key: const ValueKey('desk-free-start'),
                      onPressed: _start,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: const StadiumBorder()),
                      child: ReText(
                        'شروع ${convertToPersianNumbers('$_minutes')} دقیقه',
                        fontSize: 15,
                        fontWeight: 1000,
                        color: AppColors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: onTap == null ? AppColors.gray1 : AppColors.white,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.gray2),
        ),
        child: Icon(icon, color: onTap == null ? AppColors.gray2 : AppColors.black1),
      ),
    );
  }
}
