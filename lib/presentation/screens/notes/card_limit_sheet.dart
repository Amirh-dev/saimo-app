import 'package:flutter/material.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/features/notes/card_limits.dart';
import 'package:simo_learn/presentation/screens/notes/free_card_sheet.dart' show FreeCardKind;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/utils/_utils.dart';

// The lock on «کارت تازه»: the free cards of a kind are used up (or the
// cards about to be made would pass them). Premium makes them unlimited;
// cards already made stay and reviewing stays free.

const _gold = Color(0xFFF0C040);
const _goldSoft = ThemeColor(0xFFFFF6DC, 0xFF483B36);
const _goldInk = ThemeColor(0xFF7A5A00, 0xFFF4D27B);

/// Shows the lock for [kind]. [wanted]: how many cards the student tried to
/// make at once (more than 1 for several blanks or places).
Future<void> showCardLimitSheet(
  BuildContext context, {
  required FreeCardKind kind,
  required Map<String, FreeCardLimit> limits,
  int wanted = 1,
  bool together = true,
}) async {
  AppAnalytics.instance.premiumGateShown('cards');
  final premium = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: CardLimitSheet(kind: kind, limits: limits, wanted: wanted, together: together),
    ),
  );
  if (premium == true && context.mounted) await openPremium(context, source: 'cards');
}

class CardLimitSheet extends StatelessWidget {
  const CardLimitSheet({super.key, required this.kind, required this.limits, this.wanted = 1, this.together = true});
  final FreeCardKind kind;
  final Map<String, FreeCardLimit> limits;
  final int wanted;

  /// Whether «همه در یک کارت» is there to suggest (the «کارت تازه» sheet).
  final bool together;

  @override
  Widget build(BuildContext context) {
    final left = limits[kind.serverKind]?.left ?? 0;
    final title = left == 0 ? 'کارت‌های رایگان ${kind.label} تمام شد' : 'فقط ${faNum(left)} کارت ${kind.label} رایگان مانده';
    final body = left == 0
        ? 'با اشتراک ویژه هر چقدر بخواهید کارت می‌سازید.'
        : kind == FreeCardKind.question || !together
            ? 'با اشتراک ویژه هر چقدر بخواهید کارت می‌سازید.'
            : 'این‌ها ${faNum(wanted)} کارت می‌شوند. می‌توانید «همه در یک کارت» را روشن کنید، یا با اشتراک ویژه بی‌حساب بسازیدید.';
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(10))),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: _goldSoft, shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, size: 34, color: _gold),
            ),
          ),
          const SizedBox(height: 14),
          NText(title, size: 18, weight: 1000, align: TextAlign.center, maxLines: 2),
          const SizedBox(height: 6),
          NText(body, size: 13.5, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 3),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(20)),
            child: Column(children: [
              for (final (i, k) in FreeCardKind.values.indexed) ...[
                if (i > 0) const SizedBox(height: 10),
                _UseRow(kind: k, limit: limits[k.serverKind], current: k == kind),
              ],
            ]),
          ),
          const SizedBox(height: 12),
          const Row(children: [
            Icon(Icons.check_circle_rounded, size: 17, color: kRightInk),
            SizedBox(width: 6),
            Expanded(
              child: NText('کارت‌هایی که ساخته‌اید سر جایشان می‌مانند و مرورشان همیشه رایگان است.', size: 12, weight: 700, color: AppColors.gray, maxLines: 2),
            ),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: _SheetButton(label: 'اشتراک ویژه', filled: true, icon: Icons.workspace_premium_rounded, onTap: () => Navigator.of(context).pop(true)),
            ),
            const SizedBox(width: 10),
            _SheetButton(label: 'باشه', filled: false, onTap: () => Navigator.of(context).pop(false)),
          ]),
        ]),
      ),
    );
  }
}

/// One kind: its name, a thin bar of what's used and «۴۸ از ۵۰».
class _UseRow extends StatelessWidget {
  const _UseRow({required this.kind, required this.limit, required this.current});
  final FreeCardKind kind;
  final FreeCardLimit? limit;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final l = limit;
    final max = l?.limit;
    final used = l?.used ?? 0;
    final full = max != null && used >= max;
    final ink = current ? AppColors.black1 : AppColors.gray;
    return Row(children: [
      Icon(kind.icon, size: 17, color: ink),
      const SizedBox(width: 6),
      SizedBox(width: 82, child: NText(kind.label, size: 12.5, weight: current ? 900 : 700, color: ink, maxLines: 1, align: TextAlign.right)),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: max == null || max == 0 ? 0 : (used / max).clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: AppColors.whiteSec,
            color: full ? AppColors.black1 : AppColors.black1.withValues(alpha: .4),
          ),
        ),
      ),
      const SizedBox(width: 10),
      SizedBox(
        width: 58,
        child: NText(max == null ? faNum(used) : '${faNum(used)} از ${faNum(max)}', size: 12, weight: full ? 900 : 700, color: ink, maxLines: 1, align: TextAlign.left),
      ),
    ]);
  }
}

class _SheetButton extends StatelessWidget {
  const _SheetButton({required this.label, required this.filled, required this.onTap, this.icon});
  final String label;
  final bool filled;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            decoration: BoxDecoration(color: filled ? AppColors.primary : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
            child: Center(
              widthFactor: 1,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 19, color: filled ? Colors.white : AppColors.black1), const SizedBox(width: 5)],
                NText(label, size: filled ? 15 : 14, weight: 900, color: filled ? Colors.white : AppColors.black1, maxLines: 1),
              ]),
            ),
          ),
        ),
      );
}

/// Under the kind bar while limited: how many free cards of [kind] are
/// left; nothing until ten or fewer remain (pictures: always).
class CardsLeftHint extends StatelessWidget {
  const CardsLeftHint({super.key, required this.kind, required this.limit, required this.onPremium});
  final FreeCardKind kind;
  final FreeCardLimit? limit;
  final VoidCallback onPremium;

  static bool shows(FreeCardLimit? limit) {
    final left = limit?.left;
    return left != null && left <= 10;
  }

  @override
  Widget build(BuildContext context) {
    final left = limit!.left!;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 14, 9),
      decoration: BoxDecoration(color: _goldSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        const Icon(Icons.workspace_premium_rounded, size: 18, color: _gold),
        const SizedBox(width: 7),
        Expanded(
          child: NText(
            left == 0 ? 'کارت‌های رایگان ${kind.label} تمام شده' : '${faNum(left)} کارت ${kind.label} رایگان دیگر می‌توانید بسازید',
            size: 12.5,
            weight: 800,
            color: _goldInk,
            maxLines: 1,
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onPremium,
          child: const NText('بی‌حساب بسازید', size: 12.5, weight: 900, color: _goldInk, maxLines: 1),
        ),
      ]),
    );
  }
}

/// The lock on a voice or picture block: without premium a student keeps
/// [limit] of each across all their notes.
Future<void> showMediaLimitSheet(BuildContext context, {required OwnMediaKind kind, required int limit}) async {
  final source = switch (kind) { OwnMediaKind.voice => 'voices', OwnMediaKind.image => 'images', OwnMediaKind.block => 'blocks' };
  AppAnalytics.instance.premiumGateShown(source);
  final premium = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: AppColors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (context) => Directionality(textDirection: TextDirection.rtl, child: MediaLimitSheet(kind: kind, limit: limit)),
  );
  if (premium == true && context.mounted) await openPremium(context, source: source);
}

class MediaLimitSheet extends StatelessWidget {
  const MediaLimitSheet({super.key, required this.kind, required this.limit});
  final OwnMediaKind kind;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final what = kind.label;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(10))),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: _goldSoft, shape: BoxShape.circle),
              child: Icon(
                  switch (kind) {
                    OwnMediaKind.voice => Icons.mic_rounded,
                    OwnMediaKind.image => Icons.photo_rounded,
                    OwnMediaKind.block => Icons.widgets_rounded,
                  },
                  size: 32,
                  color: _gold),
            ),
          ),
          const SizedBox(height: 14),
          NText('${faNum(limit)} تا $what رایگان شما پر شد', size: 18, weight: 1000, align: TextAlign.center, maxLines: 2),
          const SizedBox(height: 6),
          NText(
              kind == OwnMediaKind.block
                  ? 'بدون اشتراک، در همهٔ جزوه‌هایتان روی هم ${faNum(limit)} بلاک می‌توانید داشته باشید؛ تیتر و متن حساب نمی‌شوند و همیشه آزادند. با اشتراک ویژه هر چقدر بخواهید بلاک بگذارید.'
                  : 'بدون اشتراک، در همهٔ جزوه‌هایتان روی هم ${faNum(limit)} تا $what می‌توانید داشته باشید؛ چه بلاک جدا باشد چه وسط متن. با اشتراک ویژه هر چقدر بخواهید $what بگذارید.',
              size: 13.5, weight: 700, color: AppColors.gray, align: TextAlign.center, maxLines: 4),
          const SizedBox(height: 12),
          Row(children: [
            const Icon(Icons.check_circle_rounded, size: 17, color: kRightInk),
            const SizedBox(width: 6),
            Expanded(
              child: NText('$what‌هایی که گذاشته‌اید سر جایشان می‌مانند. اگر یکی را پاک کنید، جایش آزاد می‌شود.',
                  size: 12, weight: 700, color: AppColors.gray, maxLines: 2),
            ),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: _SheetButton(label: 'اشتراک ویژه', filled: true, icon: Icons.workspace_premium_rounded, onTap: () => Navigator.of(context).pop(true)),
            ),
            const SizedBox(width: 10),
            _SheetButton(label: 'باشه', filled: false, onTap: () => Navigator.of(context).pop(false)),
          ]),
        ]),
      ),
    );
  }
}
