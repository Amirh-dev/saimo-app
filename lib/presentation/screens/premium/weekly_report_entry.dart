import 'package:flutter/material.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/features/premium/premium_state.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show kPremiumPreview;
import 'package:simo_learn/presentation/screens/premium/weekly_report_screen.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The «گزارش هفتگی» card on the statistics page, shown while premium is on
/// sale ([PremiumState]: on by default, the server's last answer after).
class WeeklyReportEntry extends StatefulWidget {
  const WeeklyReportEntry({super.key, this.loadStatus});

  /// For tests; defaults to the server's premium status.
  final Future<PremiumStatus> Function()? loadStatus;

  @override
  State<WeeklyReportEntry> createState() => _WeeklyReportEntryState();
}

class _WeeklyReportEntryState extends State<WeeklyReportEntry> {
  /// Tests only; otherwise the app-wide [PremiumState], known from app start.
  PremiumStatus? _status;

  @override
  void initState() {
    super.initState();
    if (widget.loadStatus == null) {
      PremiumState.instance.addListener(_changed);
      PremiumState.instance.refresh();
    } else {
      _load(widget.loadStatus!);
    }
  }

  @override
  void dispose() {
    PremiumState.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load(Future<PremiumStatus> Function() load) async {
    try {
      final status = await load().timeout(const Duration(seconds: 10));
      if (mounted) setState(() => _status = status);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final test = widget.loadStatus != null;
    final enabled = test ? _status?.enabled ?? false : PremiumState.instance.enabled;
    if (!kPremiumPreview && !enabled) return const SizedBox.shrink();
    final active = kPremiumPreview || (test ? _status!.active : PremiumState.instance.active);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: const ValueKey('weekly-report-entry'),
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyReportScreen())),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: const ThemeColor(0xFFFFF4D6, 0xFF493C36), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.description_rounded, color: ThemeColor(0xFFB7791F, 0xFFEAC185)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const ReText('گزارش هفتگی', fontSize: 14.5, fontWeight: FontWeight.w900, color: AppColors.black1),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0xFFF5B83D), borderRadius: BorderRadius.circular(20)),
                      child: const ReText('ویژه', fontSize: 10.5, fontWeight: FontWeight.w900, color: Color(0xFF5A3A00)),
                    ),
                  ]),
                  const SizedBox(height: 2),
                  ReText(
                    active ? 'گزارش کامل هفته و فایل PDF برای پدر و مادر یا مشاور' : 'با اشتراک ویژه، گزارش کامل هر هفته را PDF بگیرید',
                    fontSize: 12,
                    color: const ThemeColor(0xFF6B6F80, 0xFFA5ACCB),
                  ),
                ]),
              ),
              // Mirrored in RTL: it points left, into the report.
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF9AA0B4)),
            ]),
          ),
        ),
      ),
    );
  }
}
