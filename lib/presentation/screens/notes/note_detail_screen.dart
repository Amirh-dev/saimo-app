import 'package:simo_learn/presentation/widgets/net_image.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_cache.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_tab.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_tab_screen.dart';
import 'package:simo_learn/presentation/screens/consultants/payment_webview_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_reader_screen.dart';
import 'package:simo_learn/presentation/screens/notes/note_test_screen.dart';
import 'package:simo_learn/presentation/screens/notes/notes_tab.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/package_screens.dart';
import 'package:simo_learn/presentation/screens/notes/sample_screens.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// A note's page: what is in it, its sections, and buying or continuing.
class NoteDetailScreen extends StatefulWidget {
  const NoteDetailScreen({super.key, required this.noteId, this.preview});

  final String noteId;

  /// The list's copy, shown while the details load.
  final StoreNote? preview;

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  NoteDetail? _detail;
  bool _failed = false;
  bool _buying = false;

  @override
  void initState() {
    super.initState();
    NotesStore.instance.addListener(_storeChanged);
    AppAnalytics.instance
      ..screen('note_detail')
      ..noteOpened(widget.noteId);
    _load();
  }

  @override
  void dispose() {
    NotesStore.instance.removeListener(_storeChanged);
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  /// How long a fetched page is trusted. Reading, a test or buying here marks
  /// it for refetching at once; a new version of the note shows on the shelf.
  static const _fresh = Duration(hours: 1);

  /// The kept copy shows at once; the server is asked only when it's old,
  /// something was done here, or the shelf says the note changed.
  Future<void> _load({bool force = false}) async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    await NotesCache.instance.open();
    final kept = NotesRepository.cachedDetail(widget.noteId);
    if (kept != null && mounted && _detail == null) setState(() => _detail = kept);
    final listed = widget.preview?.updatedAt ?? '';
    final changed = listed.isNotEmpty && kept != null && kept.note.updatedAt != listed;
    if (!force && kept != null && !changed && NotesRepository.detailFresh(widget.noteId, _fresh)) return;
    try {
      final d = await repo.detail(widget.noteId);
      NotesStore.instance.reportResult(null);
      if (mounted) setState(() => _detail = d);
    } catch (error) {
      NotesStore.instance.reportResult(error);
      if (mounted && _detail == null) setState(() => _failed = true);
    }
  }

  /// Offline only what's kept can be looked at; says so and returns true.
  bool _offlineStop([String text = 'آفلاینی؛ وقتی اینترنت وصل شد این کار رو بکن.']) {
    if (!NotesStore.instance.offline) return false;
    showReToast(context, text, ReToastType.info);
    return true;
  }

  // ---------------- actions ----------------

  Future<void> _openSection(NoteSection section) async {
    final d = _detail;
    if (d == null) return;
    if (_offlineStop('درسنامه‌ها آنلاین باز میشن؛ وقتی وصل شدی بزن.')) return;
    if (section.locked) {
      if (!d.note.owned) {
        showReToast(context, 'برای این بخش اول جزوه رو بخر.', ReToastType.info);
      } else {
        showReToast(context, 'اول پیش‌آزمون رو بده.', ReToastType.info);
      }
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NoteReaderScreen(detail: d, sectionKey: section.key),
    ));
    await _load();
  }

  Future<void> _startTest(NoteTestKind kind) async {
    final d = _detail;
    if (d == null) return;
    if (_offlineStop('آزمون اینترنت می‌خواد؛ وقتی وصل شدی بزن.')) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteTestScreen(detail: d, kind: kind)));
    await _load();
  }

  Future<void> _skipPretest() async {
    final repo = NotesStore.instance.repository;
    if (repo == null || _offlineStop()) return;
    try {
      await repo.skipPretest(widget.noteId);
      await _load();
    } catch (_) {
      if (mounted) showReToast(context, 'کار ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  Future<void> _buy() async {
    final repo = NotesStore.instance.repository;
    final d = _detail;
    if (repo == null || d == null || _buying || _offlineStop()) return;
    setState(() => _buying = true);
    // Web: open the tab inside the tap, or the browser blocks it.
    PaymentTab? tab;
    if (kIsWeb && !d.note.isFree) tab = openPaymentTab();
    try {
      final key = '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(0x7fffffff)}';
      final start = await repo.purchase(widget.noteId, key);
      AppAnalytics.instance
          .notePurchaseStarted(widget.noteId, priceToman: d.note.priceToman);
      if (start.owned) {
        tab?.close();
        await _bought();
        return;
      }
      final redirect = start.redirectUrl;
      if (redirect == null) {
        tab?.close();
        if (mounted) showReToast(context, 'پرداخت شروع نشد. دوباره امتحان کن.', ReToastType.error);
        return;
      }
      tab?.navigate(redirect);
      if (!mounted) return;
      await Navigator.of(context).push<PaymentWebViewResult>(MaterialPageRoute(
        builder: (_) => kIsWeb
            ? PaymentTabScreen(
                redirectURL: redirect,
                tab: tab,
                checkStatus: () async => (await repo.purchaseStatus(start.purchaseId)).status,
              )
            : PaymentWebViewScreen(redirectURL: redirect),
      ));
      // Ask the server, whatever way the payment screen closed: the bank may
      // have finished even if the student left early.
      var status = await repo.purchaseStatus(start.purchaseId).catchError((Object _) => start);
      for (var i = 0; i < 3 && status.status == 'PENDING'; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        status = await repo.purchaseStatus(start.purchaseId).catchError((Object _) => status);
      }
      if (!mounted) return;
      if (status.owned) {
        await _bought();
      } else if (status.status == 'PENDING') {
        showReToast(context, 'پرداختت در حال تأییده. چند دقیقه دیگه دوباره سر بزن.', ReToastType.info);
      } else {
        showReToast(context, 'پرداخت انجام نشد.', ReToastType.error);
      }
    } catch (error) {
      tab?.close();
      if (mounted) showReToast(context, errorText(error, 'خرید ناموفق بود. دوباره امتحان کن.'), ReToastType.error);
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  Future<void> _bought() async {
    final price = _detail?.note.priceToman;
    if (price != null) {
      AppAnalytics.instance.notePurchased(widget.noteId, priceToman: price);
    }
    final package = _detail?.note.isPackage ?? false;
    final deck = _detail?.note.isDeck ?? false;
    if (!package && !deck) showReToast(context, 'جزوه مال تو شد!', ReToastType.success);
    NotesStore.instance.changed();
    await _load(force: true);
    final d = _detail;
    if (deck && d != null && mounted) {
      // Straight to the pick: which of its cards go into the box.
      await _pickCards(justBought: true);
      return;
    }
    if (!package || d == null || !mounted) return;
    // Every part is the student's now; next, which cards go into the box.
    if (d.items.any((n) => !n.isExam && n.cardCount > 0)) {
      await _pickCards(justBought: true);
    } else {
      showReToast(context, 'بسته مال تو شد!', ReToastType.success);
    }
  }

  Future<void> _pickCards({bool justBought = false}) async {
    final d = _detail;
    if (d == null || _offlineStop()) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => d.note.isDeck
          ? CardPickScreen(parts: [d.note], justBought: justBought, title: justBought ? 'فلش‌کارت‌ها مال تو شد' : d.note.title)
          : CardPickScreen(parts: d.items, justBought: justBought),
    ));
    await _load(force: true);
  }

  /// A part of this package, or a package holding this note.
  Future<void> _openOther(StoreNote n) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailScreen(noteId: n.id, preview: n)));
    await _load();
  }

  bool _openingSample = false;

  /// A free section of one of this package's notes: the reader needs that
  /// note's own page first.
  Future<void> _openSample(NoteSample s) async {
    final repo = NotesStore.instance.repository;
    if (repo == null || _openingSample || _offlineStop('درسنامه‌ها آنلاین باز میشن؛ وقتی وصل شدی بزن.')) return;
    _openingSample = true;
    try {
      final d = await repo.detail(s.noteId);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteReaderScreen(detail: d, sectionKey: s.sectionKey)));
    } catch (error) {
      if (mounted) showReToast(context, errorText(error, 'این بخش باز نشد. دوباره امتحان کن.'), ReToastType.error);
    } finally {
      _openingSample = false;
    }
    if (mounted) await _load();
  }

  // ---------------- build ----------------

  @override
  Widget build(BuildContext context) {
    final d = _detail;
    final note = d?.note ?? widget.preview;
    return NotesPage(
      bottom: d == null ? null : _bottomBar(d),
      child: _failed && d == null
          ? Column(children: [
              const NotesTopBar(title: 'جزوه'),
              Expanded(child: NMessage(title: 'جزوه باز نشد', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load)),
            ])
          : RefreshIndicator(
              color: AppColors.black1,
              onRefresh: _load,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // A package and a deck have their own coloured hero.
                  if (note != null && (note.isPackage || note.isDeck))
                    NotesTopBar(title: note.isDeck ? 'فلش‌کارت' : 'بسته')
                  else
                    _hero(note),
                  Padding(
                    padding: EdgeInsets.fromLTRB(24, note != null && (note.isPackage || note.isDeck) ? 4 : 18, 24, 32),
                    child: d == null ? const Padding(padding: EdgeInsets.all(40), child: Center(child: ReDotsLoader(color: AppColors.black1))) : _body(d),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _hero(StoreNote? note) {
    return Container(
      height: 240,
      color: const ThemeColor(0xFFE9EAF0, 0xFF2A3152),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (note?.coverUrl != null)
            NetImage(note!.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink())
          else
            const Center(child: Icon(SolarIconsOutline.notebook, size: 72, color: AppColors.gray)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient:
                  LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x33000000), Color(0x00000000)], stops: [0, 0.4]),
            ),
          ),
          Positioned(
            top: 16,
            right: 20,
            child: NRoundButton(icon: Icons.arrow_back_rounded, label: 'برگشت', onTap: () => Navigator.of(context).maybePop()),
          ),
          if (note != null)
            Positioned(
              bottom: 14,
              right: 24,
              child: NPill([note.subject, gradeLabel(note.grade), note.major ?? ''].where((s) => s.isNotEmpty).join('، '), background: AppColors.whiteSec),
            ),
        ],
      ),
    );
  }

  Widget _body(NoteDetail d) {
    final note = d.note;
    if (note.isDeck) {
      return DeckBody(
        detail: d,
        onOpen: _openOther,
        onPick: _pickCards,
        onReview: () => _offlineStop('مرور اینترنت می‌خواد؛ وقتی وصل شدی بزن.') ? null : openReview(context, noteId: note.id),
      );
    }
    if (note.isPackage) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PackageBody(detail: d, onOpen: _openOther, onSample: _openSample),
        if (note.owned && d.items.any((n) => !n.isExam && n.cardCount > 0)) ...[
          const SizedBox(height: 12),
          NCard(
            onTap: _pickCards,
            child: const Row(children: [
              BoxIcon(size: 22, color: AppColors.black1),
              SizedBox(width: 10),
              Expanded(child: NText('کارت‌های بسته رو انتخاب کن', size: 14, weight: 700)),
              Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        ],
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NText(note.title, size: 20, weight: 900, height: 1.6),
        if (note.subtitle != null) ...[
          const SizedBox(height: 2),
          NText(note.subtitle!, size: 13, weight: 600, color: AppColors.gray),
        ],
        if (note.author != null) ...[
          const SizedBox(height: 6),
          NText('نویسنده: ${note.author!.displayName}', size: 13, weight: 600, color: AppColors.gray),
        ],
        if (d.description != null) ...[
          const SizedBox(height: 12),
          NText(d.description!, size: 13.5, weight: 500, height: 1.9),
        ],
        if (!note.owned)
          for (final p in d.packages) ...[
            const SizedBox(height: 12),
            InPackageRow(package: p, onTap: () => _openOther(p)),
          ],
        if (!note.owned) SamplesBlock(samples: d.samples, onSection: _openSample, inPackage: false),
        if (note.owned && (d.lastPretest != null || d.lastExam != null)) ...[
          const SizedBox(height: 16),
          Row(children: [
            if (d.lastPretest != null) Expanded(child: _ResultChip(title: 'پیش‌آزمون', run: d.lastPretest!)),
            if (d.lastPretest != null && d.lastExam != null) const SizedBox(width: 10),
            if (d.lastExam != null) Expanded(child: _ResultChip(title: 'آزمون', run: d.lastExam!)),
          ]),
        ],
        const SizedBox(height: 16),
        NCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              if (d.pretestCount > 0)
                _ContentRow(
                  icon: SolarIconsOutline.clipboardCheck,
                  tint: kBlueSoft,
                  iconColor: kBlueInk,
                  title: 'پیش‌آزمون',
                  trailing: '${faNum(d.pretestCount)} سوال',
                  onTap: note.owned ? () => _startTest(NoteTestKind.pretest) : null,
                ),
              if (d.chapters case final chapters?)
                for (final c in chapters) ...[
                  _ChapterHeading(title: c.chapter, count: c.sections.length),
                  for (final i in c.sections)
                    _SectionRow(index: i, section: d.sections[i], owned: note.owned, onTap: () => _openSection(d.sections[i])),
                ]
              else
                for (var i = 0; i < d.sections.length; i++)
                  _SectionRow(index: i, section: d.sections[i], owned: note.owned, onTap: () => _openSection(d.sections[i])),
              if (d.examCount > 0)
                _ContentRow(
                  icon: SolarIconsOutline.stopwatch,
                  tint: AppColors.gray1,
                  title: 'آزمون پایانی',
                  trailing: '${faNum(d.examCount)} تست${d.examMinutes > 0 ? '، ${faNum(d.examMinutes)} دقیقه' : ''}',
                  onTap: note.owned ? () => _startTest(NoteTestKind.exam) : null,
                  last: true,
                ),
            ],
          ),
        ),
        if (note.owned && (note.progress?.boxCount ?? 0) > 0) ...[
          const SizedBox(height: 12),
          NCard(
            onTap: () => _offlineStop('مرور اینترنت می‌خواد؛ وقتی وصل شدی بزن.') ? null : openReview(context, noteId: note.id),
            child: Row(children: [
              const BoxIcon(size: 22, color: AppColors.black1),
              const SizedBox(width: 10),
              Expanded(child: NText('مرور کارت‌های این جزوه (${faNum(note.progress!.boxCount)})', size: 14, weight: 700)),
              const Icon(Icons.chevron_right_rounded, color: AppColors.gray),
            ]),
          ),
        ],
      ],
    );
  }

  Widget? _bottomBar(NoteDetail d) {
    final note = d.note;
    Widget button;
    Widget? side;
    if (note.isPackage) {
      if (note.owned) return null;
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: AppColors.whiteSec,
          boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, -6))],
        ),
        child: PackageBuyBar(note: note, buying: _buying, onBuy: _buy),
      );
    }
    if (!note.owned && note.comesWithNote && d.packages.isNotEmpty) {
      // Sold only inside a package: the button opens it.
      button = ReButton(text: 'بسته‌ش رو ببین', onPressed: () => _openOther(d.packages.first));
    } else if (note.isDeck) {
      if (note.owned) return null;
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: AppColors.whiteSec,
          boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, -6))],
        ),
        child: PackageBuyBar(note: note, buying: _buying, onBuy: _buy, label: 'خرید فلش‌کارت‌ها'),
      );
    } else if (!note.owned) {
      final free = d.sections.where((s) => s.free).firstOrNull;
      side = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NText(note.isFree ? 'رایگان' : faNum(note.priceToman), size: 18, weight: 900),
          NText(note.isFree ? 'برای همیشه' : 'تومان، برای همیشه', size: 11, weight: 600, color: AppColors.gray),
        ],
      );
      button = Row(children: [
        if (free != null) ...[
          GestureDetector(
            onTap: () => _openSection(free),
            child: Container(
              height: 55,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(32)),
              child: const NText('پیش‌نمایش', size: 14, weight: 700, maxLines: 1),
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(child: ReButton(text: note.isFree ? 'برداشتن رایگان' : 'خرید جزوه', isLoading: _buying, onPressed: _buy)),
      ]);
    } else if (d.pretestPending) {
      button = Column(mainAxisSize: MainAxisSize.min, children: [
        ReButton(text: 'شروع پیش‌آزمون', onPressed: () => _startTest(NoteTestKind.pretest)),
        TextButton(
          onPressed: _skipPretest,
          child: const NText('بدون پیش‌آزمون برو سراغ درسنامه', size: 13, weight: 600, color: AppColors.gray, align: TextAlign.center),
        ),
      ]);
    } else {
      final next = d.nextSection;
      button = ReButton(
        text: next == null ? 'شروع' : (next.read ? 'دوباره بخون: ${next.title}' : 'ادامه: ${next.title}'),
        onPressed: next == null ? null : () => _openSection(next),
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
      decoration: const BoxDecoration(
        color: AppColors.whiteSec,
        boxShadow: [BoxShadow(color: Color(0x0F000000), blurRadius: 24, offset: Offset(0, -6))],
      ),
      child: Row(children: [
        if (side != null) ...[side, const SizedBox(width: 14)],
        Expanded(child: button),
      ]),
    );
  }
}

class _ResultChip extends StatelessWidget {
  const _ResultChip({required this.title, required this.run});

  final String title;
  final NoteRunSummary run;

  @override
  Widget build(BuildContext context) {
    return NCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Expanded(child: NText('آخرین $title', size: 12, weight: 600, color: AppColors.gray, maxLines: 1)),
        NText('${faNum(run.correct)} از ${faNum(run.total)}', size: 15, weight: 900, maxLines: 1),
      ]),
    );
  }
}

class _ContentRow extends StatelessWidget {
  const _ContentRow(
      {required this.icon, required this.tint, required this.title, required this.trailing, this.iconColor = AppColors.black1, this.onTap, this.last = false});

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String trailing;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: AppColors.gray2))),
        child: Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: tint, shape: BoxShape.circle), child: Icon(icon, size: 18, color: iconColor)),
          const SizedBox(width: 12),
          Expanded(child: NText(title, size: 14, weight: 700, maxLines: 1)),
          NText(trailing, size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
          if (onTap != null) const Icon(Icons.chevron_right_rounded, color: AppColors.gray, size: 20),
        ]),
      ),
    );
  }
}

/// A binder note's chapter, above its topics.
class _ChapterHeading extends StatelessWidget {
  const _ChapterHeading({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(children: [
        const Icon(SolarIconsOutline.folderOpen, size: 18, color: AppColors.gray),
        const SizedBox(width: 8),
        Expanded(child: NText(title.isEmpty ? 'بدون فصل' : title, size: 14, weight: 800, maxLines: 1)),
        NText('${faNum(count)} موضوع', size: 12, weight: 600, color: AppColors.gray, maxLines: 1),
      ]),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.index, required this.section, required this.owned, required this.onTap});

  final int index;
  final NoteSection section;
  final bool owned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget lead = section.read
        ? Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 18, color: Colors.white))
        : Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
            child: NText(faNum(index + 1), size: 13, weight: 800, align: TextAlign.center, maxLines: 1),
          );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.gray2))),
        child: Row(children: [
          lead,
          const SizedBox(width: 12),
          Expanded(child: NText(section.title, size: 14, weight: 700, maxLines: 1)),
          if (section.free && !owned)
            const NPill('رایگان', background: kRightSoft, color: kRightInk)
          else if (section.locked)
            const Icon(SolarIconsOutline.lock, size: 18, color: AppColors.gray)
          else
            const Icon(Icons.chevron_right_rounded, color: AppColors.gray, size: 20),
        ]),
      ),
    );
  }
}
