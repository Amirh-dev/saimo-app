import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show kPremiumPreview;
import 'package:simo_learn/presentation/screens/premium/weekly_report_screen.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The «گزارش هفتگی» card on the statistics page. Hidden until the server
/// says premium is on sale, so old servers and the off switch show nothing.
class WeeklyReportEntry extends StatefulWidget {
  const WeeklyReportEntry({super.key, this.loadStatus});

  /// For tests; defaults to the server's premium status.
  final Future<PremiumStatus> Function()? loadStatus;

  @override
  State<WeeklyReportEntry> createState() => _WeeklyReportEntryState();
}

class _WeeklyReportEntryState extends State<WeeklyReportEntry> {
  /// The last answer, so a tab revisit doesn't flash the card in and out.
  static PremiumStatus? _cached;
  PremiumStatus? _status = _cached;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final load = widget.loadStatus ?? PremiumRepository(context.read<GraphQLRepository>()).status;
      final status = await load().timeout(const Duration(seconds: 10));
      if (widget.loadStatus == null) _cached = status;
      if (mounted) setState(() => _status = status);
    } catch (_) {
      // No GraphQL client (tests) or an old server: keep the card hidden.
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    if (!kPremiumPreview && (status == null || !status.enabled)) return const SizedBox.shrink();
    final active = kPremiumPreview || status!.active;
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
                decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.description_rounded, color: Color(0xFFB7791F)),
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
                    color: const Color(0xFF6B6F80),
                  ),
                ]),
              ),
              const Icon(Icons.chevron_left_rounded, color: Color(0xFF9AA0B4)),
            ]),
          ),
        ),
      ),
    );
  }
}
