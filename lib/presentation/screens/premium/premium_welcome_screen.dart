import 'package:flutter/material.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show jalaliDate;
import 'package:simo_learn/presentation/screens/premium/weekly_report_screen.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// Shown once a premium payment succeeds: what is now open, and where.
class PremiumWelcomeScreen extends StatelessWidget {
  const PremiumWelcomeScreen({super.key, this.until});

  /// End of the paid period; null for a grant with no end.
  final DateTime? until;

  static Future<void> show(BuildContext context, {DateTime? until}) => Navigator.of(context).push(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => PremiumWelcomeScreen(until: until)),
      );

  @override
  Widget build(BuildContext context) {
    final end = until;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const ThemeColor(0xFFFFFBF2, 0xFF0E1222),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 16),
                children: [
                  Center(
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [ThemeColor(0xFFFFE7A8, 0xFF5A4726), ThemeColor(0x00FFE7A8, 0x005A4726)]),
                      ),
                      alignment: Alignment.center,
                      child: Image.asset('assets/images/premium/skin_legend.png', height: 130),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const ReText('اشتراک ویژهٔ شما فعال شد',
                      fontSize: 21, fontWeight: FontWeight.w900, color: AppColors.black1, textAlign: TextAlign.center),
                  const SizedBox(height: 6),
                  ReText(
                    end == null ? 'از همین حالا همهٔ امکانات ویژه برای شما باز است.' : 'اشتراک شما تا ${jalaliDate(end)} فعال است.',
                    key: const ValueKey('welcome-until'),
                    fontSize: 14,
                    color: const ThemeColor(0xFF6B6F80, 0xFFA5ACCB),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  const _Item(
                    icon: Icons.checkroom_rounded,
                    tint: ThemeColor(0xFFF1E9FF, 0xFF2A2652),
                    color: ThemeColor(0xFF7C5CD6, 0xFFB9A2F2),
                    title: 'اسکین‌های ویژه',
                    text: 'در کمد موچی، بخش «ویژه» را باز کنید و اسکین دلخواهتان را بپوشید.',
                  ),
                  const _Item(
                    icon: Icons.auto_awesome_rounded,
                    tint: ThemeColor(0xFFFFF1D6, 0xFF493C36),
                    color: ThemeColor(0xFFB7791F, 0xFFF4C46A),
                    title: 'نسخه‌های افسانه‌ای',
                    text: 'با بیشتر شدن ساعت‌های مطالعه، نسخه‌های افسانه‌ای یکی‌یکی باز می‌شوند.',
                  ),
                  _Item(
                    icon: Icons.description_rounded,
                    tint: const ThemeColor(0xFFE6F6EE, 0xFF214146),
                    color: const ThemeColor(0xFF2F9E6A, 0xFF7EE0AE),
                    title: 'گزارش هفتگی و PDF',
                    text: 'در صفحهٔ آمار، گزارش کامل هر هفته را می‌بینید و برای پدر و مادر یا مشاورتان می‌فرستید.',
                    action: 'دیدن گزارش',
                    onAction: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const WeeklyReportScreen())),
                  ),
                  const _Item(
                    icon: Icons.bolt_rounded,
                    tint: ThemeColor(0xFFFFE9E2, 0xFF3B2C39),
                    color: ThemeColor(0xFFE0552B, 0xFFFF9271),
                    title: 'پاسخ سریع‌تر',
                    text: 'پیام‌های شما به تیم سایمو زودتر از بقیه جواب داده می‌شود.',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const ValueKey('welcome-done'),
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const ReText('شروع کنیم', fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.tint,
    required this.color,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final Color tint;
  final Color color;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.circular(18)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ReText(title, fontSize: 14.5, fontWeight: FontWeight.w900, color: AppColors.black1),
              const SizedBox(height: 3),
              ReText(text, fontSize: 12.5, color: const ThemeColor(0xFF6B6F80, 0xFFA5ACCB), lineHeight: 1.8, overflow: TextOverflow.visible),
              if (action != null) ...[
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: onAction,
                  child: ReText(action!, fontSize: 13, fontWeight: FontWeight.w900, color: color),
                ),
              ],
            ]),
          ),
        ]),
      );
}
