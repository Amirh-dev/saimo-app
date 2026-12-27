import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image/image.dart' as img;
import 'package:shamsi_date/shamsi_date.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:simo_learn/data/share/file_share.dart';
import 'package:simo_learn/features/premium/image_pdf.dart';
import 'package:simo_learn/features/premium/weekly_report.dart';
import 'package:simo_learn/features/study_hall/hall_avatar_store.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/presentation/screens/premium/sample_report.dart';
import 'package:simo_learn/presentation/screens/premium/weekly_report_sheet.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';

/// «گزارش هفتگی»: the premium weekly report, one week at a time, as the A4
/// page it is shared as (PDF). The last finished week opens first.
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key, this.repository, this.now});

  final WeeklyReportRepository? repository;

  /// Today, for tests.
  final DateTime? now;

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  late final WeeklyReportRepository _repo = widget.repository ?? WeeklyReportRepository(context.read<GraphQLRepository>());
  late final DateTime _thisWeek = weekStartOf(widget.now ?? DateTime.now());
  late DateTime _week = _thisWeek.subtract(const Duration(days: 7));
  final _page = GlobalKey();
  WeeklyReport? _report;
  Object? _error;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    HallAvatarStore.instance.load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final week = _week;
    try {
      final report = await _repo.load(week);
      if (!mounted || week != _week) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || week != _week) return;
      if (error.toString().contains('اشتراک ویژه')) AppAnalytics.instance.premiumGateShown('report');
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _shift(int weeks) {
    final next = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
    if (next.isAfter(_thisWeek)) return;
    setState(() => _week = next);
    _load();
  }

  bool get _needsPremium => _error != null && _error.toString().contains('اشتراک ویژه');

  Future<void> _pdf() async {
    final boundary = _page.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    final report = _report;
    if (boundary == null || report == null || _saving) return;
    setState(() => _saving = true);
    try {
      final image = await boundary.toImage(pixelRatio: 2);
      final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      final (w, h) = (image.width, image.height);
      image.dispose();
      final pdf = await compute(_encode, (rgba, w, h));
      final j = Jalali.fromDateTime(report.start);
      final name = 'saimo-report-${j.year}-${j.month.toString().padLeft(2, '0')}-${j.day.toString().padLeft(2, '0')}.pdf';
      final shared = await shareFile(pdf, name: name, mime: 'application/pdf', title: 'گزارش هفتگی سایمو');
      if (shared) AppAnalytics.instance.weeklyReportShared();
      if (!shared && mounted) {
        showReToast(context, 'فرستادن فایل روی این دستگاه ممکن نیست.', ReToastType.error);
      }
    } catch (_) {
      if (mounted) showReToast(context, 'ساختن PDF ناموفق بود. لطفاً دوباره امتحان کنید.', ReToastType.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final showSheet = report != null && !_loading && _error == null;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const ThemeColor(0xFFF6F7FA, 0xFF141930),
        appBar: AppBar(
          backgroundColor: const ThemeColor(0xFFF6F7FA, 0xFF141930),
          surfaceTintColor: const ThemeColor(0xFFF6F7FA, 0xFF141930),
          elevation: 0,
          centerTitle: true,
          foregroundColor: AppColors.black1,
          title: const ReText('گزارش هفتگی', fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.black1),
        ),
        body: Column(children: [
          _WeekBar(
            week: _week,
            canNext: _week.isBefore(_thisWeek),
            isThisWeek: _week == _thisWeek,
            onShift: _shift,
          ),
          Expanded(
            child: _loading
                ? const Center(child: ReDotsLoader(color: AppColors.primary))
                : _needsPremium
                    ? _Locked(onPremium: () => openPremium(context, source: 'report'))
                    : _error != null
                        ? _Failed(onRetry: _load)
                        : InteractiveViewer(
                            maxScale: 4,
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                                child: AspectRatio(
                                  aspectRatio: WeeklyReportSheet.size.aspectRatio,
                                  child: DecoratedBox(
                                    decoration: const BoxDecoration(
                                      boxShadow: [BoxShadow(color: Color(0x1A23232B), blurRadius: 16, offset: Offset(0, 4))],
                                    ),
                                    child: FittedBox(
                                      child: RepaintBoundary(
                                        key: _page,
                                        child: ListenableBuilder(
                                          listenable: HallAvatarStore.instance,
                                          builder: (context, _) =>
                                              WeeklyReportSheet(report: report!, look: HallAvatarStore.instance.avatar.look),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
          ),
        ]),
        bottomNavigationBar: showSheet
            ? SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      key: const ValueKey('report-pdf'),
                      onPressed: _saving ? null : _pdf,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: AppColors.primary.withAlpha(150),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      icon: _saving ? const SizedBox.shrink() : const Icon(Icons.picture_as_pdf_rounded, color: Colors.white),
                      label: _saving
                          ? const ReDotsLoader(dotRadius: 4)
                          : const ReText(kIsWeb ? 'دریافت PDF' : 'فرستادن PDF', fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

/// RGBA pixels to a one-page A4 PDF (in an isolate).
Uint8List _encode((Uint8List, int, int) job) {
  final (rgba, w, h) = job;
  final image = img.Image.fromBytes(width: w, height: h, bytes: rgba.buffer, numChannels: 4);
  final jpeg = img.encodeJpg(image, quality: 88);
  return imagePdf(jpeg, pixelWidth: w, pixelHeight: h);
}

class _WeekBar extends StatelessWidget {
  const _WeekBar({required this.week, required this.canNext, required this.isThisWeek, required this.onShift});
  final DateTime week;
  final bool canNext;
  final bool isThisWeek;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
        child: Row(children: [
          IconButton(
            key: const ValueKey('report-prev'),
            onPressed: () => onShift(-1),
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: 'هفتهٔ قبل',
          ),
          Expanded(
            child: Column(children: [
              ReText(weeklyReportRange(week), fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.black1, textAlign: TextAlign.center),
              ReText(isThisWeek ? 'این هفته، تا امروز' : '${Jalali.fromDateTime(week.add(const Duration(days: 6))).year}',
                  fontSize: 11.5, fontWeight: FontWeight.w600, color: const ThemeColor(0xFF6B6F80, 0xFFA5ACCB), textAlign: TextAlign.center),
            ]),
          ),
          IconButton(
            key: const ValueKey('report-next'),
            onPressed: canNext ? () => onShift(1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'هفتهٔ بعد',
          ),
        ]),
      );
}

class _Locked extends StatelessWidget {
  const _Locked({required this.onPremium});
  final VoidCallback onPremium;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(sampleReportAsset, width: 170),
            ),
            const SizedBox(height: 16),
            const ReText('گزارش هفتگی مخصوص اشتراک ویژه است', fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.black1, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            const ReText(
              'با اشتراک ویژه، هر هفته گزارش کامل درس‌خواندنتان را می‌بینید و PDF آن را برای پدر و مادر یا مشاورتان می‌فرستید.',
              fontSize: 13,
              color: ThemeColor(0xFF6B6F80, 0xFFA5ACCB),
              textAlign: TextAlign.center,
              lineHeight: 1.9,
              overflow: TextOverflow.visible,
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: onPremium,
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: const StadiumBorder()),
                child: const ReText('دیدن اشتراک ویژه', fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              key: const ValueKey('report-sample-pdf'),
              onPressed: () => shareSampleReport(context),
              icon: const Icon(Icons.download_rounded, size: 18, color: AppColors.primary),
              label: const ReText(sampleReportLabel, fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primary),
            ),
          ]),
        ),
      );
}

class _Failed extends StatelessWidget {
  const _Failed({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ReText('گزارش دریافت نشد.', fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.black1),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const ReText('تلاش دوباره', fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.black1)),
        ]),
      );
}
