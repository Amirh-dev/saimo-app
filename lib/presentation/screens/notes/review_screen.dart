import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/widgets/re_button.dart';
import 'package:simo_learn/presentation/widgets/re_dots_loader.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';
import 'package:simo_learn/utils/_utils.dart';
import 'package:solar_icons/solar_icons.dart';

/// Today's review: one card at a time. The student tries to remember, reveals
/// the answer, then says how well they knew it; FSRS on the server decides
/// when the card comes back.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, this.noteId});

  /// Only this note's cards; all due cards when null.
  final String? noteId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  List<ReviewItem>? _items;
  int _index = 0;
  int _reviewed = 0;
  int _total = 0;
  bool _revealed = false;
  bool _rating = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = NotesStore.instance.repository;
    if (repo == null) return;
    setState(() => _failed = false);
    try {
      final items = await repo.reviewQueue(noteId: widget.noteId);
      if (!mounted) return;
      setState(() {
        _items = items;
        _index = 0;
        _total = items.length;
        _revealed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _rate(int rating) async {
    final items = _items;
    final repo = NotesStore.instance.repository;
    if (items == null || repo == null || _rating) return;
    final item = items[_index];
    setState(() => _rating = true);
    HapticFeedback.selectionClick();
    try {
      await repo.rate(item.id, rating);
      if (!mounted) return;
      setState(() {
        _reviewed++;
        // A card forgotten comes back in this session after the others.
        if (rating == 1 && item.intervals[0] < 3600) items.add(item);
        _index++;
        _revealed = false;
        _rating = false;
      });
      if (_index >= items.length) {
        // Cards relearned minutes from now may already be due.
        final more = await repo.reviewQueue(noteId: widget.noteId).catchError((Object _) => <ReviewItem>[]);
        if (mounted && more.isNotEmpty && more.any((m) => m.intervals[0] > 0)) {
          setState(() => items.addAll(more.where((m) => !items.skip(_index).any((x) => x.id == m.id))));
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _rating = false);
      showReToast(context, 'ثبت ناموفق بود. دوباره امتحان کن.', ReToastType.error);
    }
  }

  @override
  void dispose() {
    NotesStore.instance.changed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final done = items != null && _index >= items.length;
    return NotesPage(
      bottom: items == null || done || items.isEmpty ? null : _bottom(items[_index]),
      child: Column(
        children: [
          NotesTopBar(
            title: 'مرور امروز',
            subtitle: items == null || done || items.isEmpty ? null : '${faNum(_reviewed + 1)} از ${faNum(_total > _reviewed ? _total : _reviewed + 1)}',
            close: true,
          ),
          if (items != null && !done && items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: _total == 0 ? 0 : (_reviewed / _total).clamp(0, 1)),
                  duration: const Duration(milliseconds: 300),
                  builder: (_, v, __) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: AppColors.gray2, color: AppColors.black1),
                ),
              ),
            ),
          Expanded(
            child: _failed
                ? NMessage(title: 'کارت‌ها باز نشدن', body: 'اینترنتت رو چک کن.', action: 'دوباره امتحان کن', onAction: _load)
                : items == null
                    ? const Center(child: ReDotsLoader(color: AppColors.black1))
                    : items.isEmpty
                        ? NMessage(
                            title: 'فعلا کارتی برای مرور نیست',
                            body: 'دکمه جعبه‌ی کنار جمله‌های مهم جزوه رو بزن تا بیاد تو جعبه‌ت.',
                            icon: SolarIconsOutline.layers,
                            action: 'باشه',
                            onAction: () => Navigator.of(context).pop(),
                          )
                        : done
                            ? _Done(reviewed: _reviewed, onClose: () => Navigator.of(context).pop())
                            : _card(items[_index]),
          ),
        ],
      ),
    );
  }

  Widget _card(ReviewItem item) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(a), child: child),
        ),
        child: Stack(
          key: ValueKey('${item.id}-$_index-$_revealed'),
          children: [
            Positioned(
              left: 16,
              right: 16,
              top: 14,
              bottom: 0,
              child: DecoratedBox(decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(32))),
            ),
            Positioned.fill(
              bottom: 14,
              child: GestureDetector(
                onTap: _revealed ? null : () => setState(() => _revealed = true),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.whiteSec,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 32, offset: Offset(0, 16))],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Flexible(child: NPill(item.noteTitle)),
                          const Spacer(),
                          NPill(item.level == 5 ? 'یاد گرفتم' : 'خونه ${faNum(item.level)}',
                              background: item.level == 5 ? kRightSoft : AppColors.black1, color: item.level == 5 ? kRightInk : Colors.white),
                        ]),
                        const SizedBox(height: 22),
                        NText(item.front, size: _revealed ? 14 : 19, weight: _revealed ? 600 : 900, color: _revealed ? AppColors.gray : AppColors.black1, height: 1.8),
                        if (item.frontImageUrl != null) ...[const SizedBox(height: 12), NoteImage(item.frontImageUrl!, height: 150)],
                        if (_revealed) ...[
                          const SizedBox(height: 14),
                          const Divider(color: AppColors.gray2, height: 1),
                          const SizedBox(height: 14),
                          NText(item.back, size: 19, weight: 900, height: 1.8),
                          if (item.backNote != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(16)),
                              child: NText(item.backNote!, size: 13, weight: 500, color: AppColors.dark9Color, height: 1.9),
                            ),
                          ],
                        ] else ...[
                          const SizedBox(height: 28),
                          const NText('یادت میاد؟ بعد بزن تا جواب رو ببینی.', size: 12, weight: 500, color: AppColors.gray, align: TextAlign.center),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottom(ReviewItem item) {
    if (!_revealed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
        child: ReButton(text: 'نشونم بده', background: AppColors.black1, onPressed: () => setState(() => _revealed = true)),
      );
    }
    final labels = ['یادم نبود', 'سخت بود', 'بلد بودم', 'خیلی راحت'];
    final bg = [kWrongSoft, AppColors.whiteSec, AppColors.black1, kRightSoft];
    final fg = [kWrongInk, AppColors.black1, Colors.white, kRightInk];
    final sub = [kWrongInk, AppColors.gray, const Color(0xB3FFFFFF), kRightInk];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const NText('چقدر یادت بود؟', size: 12, weight: 600, color: AppColors.gray, align: TextAlign.center),
          const SizedBox(height: 8),
          Row(children: [
            for (var r = 0; r < 4; r++) ...[
              if (r > 0) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: _rating ? null : () => _rate(r + 1),
                    child: Container(
                      height: 66,
                      decoration: BoxDecoration(
                        color: bg[r],
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: r == 1 ? notesSoftShadow : (r == 2 ? const [BoxShadow(color: Color(0x3323232B), blurRadius: 18, offset: Offset(0, 8))] : null),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        NText(labels[r], size: 13, weight: 800, color: fg[r], align: TextAlign.center, maxLines: 1),
                        NText(waitLabel(item.intervals[r]), size: 11, weight: 600, color: sub[r], align: TextAlign.center, maxLines: 1),
                      ]),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ],
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.reviewed, required this.onClose});

  final int reviewed;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotesStore.instance,
      builder: (context, _) {
        final box = NotesStore.instance.box;
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(color: AppColors.success, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x551AC56A), blurRadius: 24, offset: Offset(0, 10))]),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 44),
              ),
              const SizedBox(height: 20),
              const NText('مرور امروز تموم شد', size: 20, weight: 900, align: TextAlign.center),
              const SizedBox(height: 6),
              NText('${faNum(reviewed)} کارت مرور کردی.${box.streakDays > 1 ? ' ${faNum(box.streakDays)} روزه پشت سر هم مرور می‌کنی.' : ''}',
                  size: 13, weight: 500, color: AppColors.gray, align: TextAlign.center, height: 1.8),
              const SizedBox(height: 24),
              SizedBox(width: 200, child: ReButton(text: 'باشه', onPressed: onClose)),
            ]),
          ),
        );
      },
    );
  }
}
