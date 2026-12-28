import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_feeling.dart';
import 'package:simo_learn/features/study_hall/hall_feelings.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// «مود روز»: how the student feels today, asked by Mochi on the desk
/// (design-previews/wardrobe-wishes/8-mood-of-day.png).

const _question = 'امروز حالت چطوره؟';

/// The moods offered in the bubble; the sheet has all of them.
const _quick = ['happy', 'brave', 'sleepy', 'sad'];

/// Only the face, in the student's own body colour.
String _faceSvg(int color, HallFeeling f, String viewBox) =>
    hallMochiSvg(HallMochi(color: color, hair: 'none', outfit: '', acc: 'none'), viewBox: viewBox, feeling: f);

/// Mochi's question over its head, on the first visit of the day.
class DeskMoodBubble extends StatefulWidget {
  const DeskMoodBubble({super.key, required this.color, required this.onPick, required this.onMore, required this.onShown});
  final int color;
  final ValueChanged<HallFeeling> onPick;
  final VoidCallback onMore;
  final VoidCallback onShown;

  @override
  State<DeskMoodBubble> createState() => _DeskMoodBubbleState();
}

class _DeskMoodBubbleState extends State<DeskMoodBubble> {
  @override
  void initState() {
    super.initState();
    widget.onShown();
  }

  @override
  Widget build(BuildContext context) {
    Widget tile({required Key key, required String label, required VoidCallback onTap, required Widget child}) => Semantics(
          button: true,
          label: label,
          child: GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: 43,
              height: 42,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(14)),
              child: child,
            ),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 250,
        padding: const EdgeInsets.fromLTRB(9, 8, 9, 10),
        decoration: BoxDecoration(
          color: AppColors.whiteSec,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 20, offset: Offset(0, 7))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ReText(_question, fontSize: 14, fontWeight: 1000, color: AppColors.black1),
          const SizedBox(height: 6),
          Row(
            textDirection: TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final f in _quick.map(hallFeeling).nonNulls)
                tile(
                  key: ValueKey('mood-quick-${f.id}'),
                  label: f.name,
                  onTap: () => widget.onPick(f),
                  child: SvgPicture.string(_faceSvg(widget.color, f, '-37 -96 74 60'), fit: BoxFit.cover, width: 43, height: 42),
                ),
              tile(
                key: const ValueKey('mood-more'),
                label: 'بیشتر',
                onTap: widget.onMore,
                child: const ReText('بیشتر', fontSize: 11, fontWeight: 900, color: AppColors.gray),
              ),
            ],
          ),
        ]),
      ),
      CustomPaint(size: const Size(18, 9), painter: _TailPainter(AppColors.whiteSec)),
    ]);
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, -1)
        ..lineTo(size.width, -1)
        ..lineTo(size.width / 2, size.height)
        ..close(),
      Paint()..color = color);

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

/// All the moods; returns the one picked.
Future<HallFeeling?> showDeskMoodSheet(BuildContext context, {required HallAvatar me, HallFeeling? current}) =>
    showModalBottomSheet<HallFeeling>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _MoodSheet(color: me.look.color, current: current),
    );

class _MoodSheet extends StatefulWidget {
  const _MoodSheet({required this.color, this.current});
  final int color;
  final HallFeeling? current;

  @override
  State<_MoodSheet> createState() => _MoodSheetState();
}

class _MoodSheetState extends State<_MoodSheet> {
  late HallFeeling? _picked = widget.current;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
          padding: EdgeInsets.fromLTRB(16, 12, 16, 18 + MediaQuery.paddingOf(context).bottom),
          decoration: const BoxDecoration(color: AppColors.whiteSec, borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                  width: 44, height: 5, decoration: BoxDecoration(color: AppColors.gray2, borderRadius: BorderRadius.circular(100))),
            ),
            const SizedBox(height: 14),
            const ReText(_question, fontSize: 19, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
            const ReText('موچی تا آخر امروز همین شکلی می‌مونه و بقیه هم توی سالن می‌بیننش.',
                fontSize: 12, fontWeight: 700, color: AppColors.gray, textAlign: TextAlign.right, maxLines: 2, lineHeight: 1.8),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.count(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                crossAxisCount: 3,
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 1.04,
                children: [for (final f in hallFeelings) _tile(f)],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const ValueKey('mood-save'),
                onPressed: _picked == null ? null : () => Navigator.of(context).pop(_picked),
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary, disabledBackgroundColor: AppColors.gray1, shape: const StadiumBorder()),
                child: ReText('همینه', fontSize: 15, fontWeight: 1000, color: _picked == null ? AppColors.gray : Colors.white),
              ),
            ),
          ]),
        ),
      );

  Widget _tile(HallFeeling f) {
    final on = _picked?.id == f.id;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        key: ValueKey('mood-${f.id}'),
        onTap: () => setState(() => _picked = f),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(f.top), Color(f.bottom)]),
            borderRadius: BorderRadius.circular(20),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? AppColors.primary : Colors.transparent, width: 3),
          ),
          child: Column(children: [
            const SizedBox(height: 5),
            Expanded(child: SvgPicture.string(_faceSvg(widget.color, f, '-68 -144 136 100'))),
            Padding(
              padding: const EdgeInsets.only(top: 3, bottom: 7),
              child: ReText(f.name, fontSize: 12.5, fontWeight: 1000, color: AppColors.onLight, maxLines: 1),
            ),
          ]),
        ),
      ),
    );
  }
}
