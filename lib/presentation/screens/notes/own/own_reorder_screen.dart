import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/features/notes/own_notes.dart';
import 'package:simo_learn/presentation/screens/goals/goal_widgets.dart' show Pressable;
import 'package:simo_learn/presentation/screens/notes/notes_ui.dart';
import 'package:simo_learn/presentation/screens/notes/own/own_kit.dart';
import 'package:simo_learn/utils/_utils.dart';

/// The colour a block type wears in small places (menus, the reorder list).
Color ownTypeSwatch(OwnBlockType t) => switch (t) {
      OwnBlockType.h2 => Kit.pink,
      OwnBlockType.def => Kit.lilac,
      OwnBlockType.key => Kit.yellow,
      OwnBlockType.tip => Kit.mint,
      OwnBlockType.figure => Kit.blue,
      OwnBlockType.warn => Kit.pink,
      OwnBlockType.steps => Kit.peach,
      OwnBlockType.summary => Kit.mint,
      OwnBlockType.voice => Kit.peach,
      OwnBlockType.test => Kit.blue,
      _ => const ThemeColor(0xFFECECF2, 0xFF2A3152),
    };

/// «مرتب کردن بلاک‌ها»: every block as one short line, so long notes are
/// easy to reorder. Moves change [blocks] in place, right away.
class OwnReorderScreen extends StatefulWidget {
  const OwnReorderScreen({super.key, required this.blocks, required this.plain, required this.onMoved});

  final List<OwnBlock> blocks;

  /// A block as plain text.
  final String Function(OwnBlock) plain;

  /// A block moved.
  final VoidCallback onMoved;

  @override
  State<OwnReorderScreen> createState() => _OwnReorderScreenState();
}

class _OwnReorderScreenState extends State<OwnReorderScreen> {
  List<OwnBlock> get _blocks => widget.blocks;

  String _line(OwnBlock b) {
    final text = widget.plain(b).split('\n').map((l) => l.replaceFirst(RegExp(r'^\s*-\s+'), '').trim()).where((l) => l.isNotEmpty).firstOrNull;
    if (text != null) return text;
    return switch (b.type) {
      OwnBlockType.figure => 'عکس',
      OwnBlockType.voice => 'ویس ${faNum(b.secs)} ثانیه‌ای',
      _ => '${b.type.label} خالی',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Kit.paper,
      body: Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Row(children: [
                NRoundButton(label: 'برگشت', icon: Icons.arrow_back_rounded, onTap: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    NText('مرتب کردن بلاک‌ها', size: 15, weight: 900, maxLines: 1),
                    NText('هر بلاک رو بگیر و جاش رو عوض کن.', size: 11.5, weight: 700, color: AppColors.gray, maxLines: 1),
                  ]),
                ),
                Semantics(
                  button: true,
                  child: Pressable(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                      child: const NText('تمام', size: 13, weight: 900, color: Colors.white, maxLines: 1),
                    ),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: KitPaper(
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                  buildDefaultDragHandles: false,
                  itemCount: _blocks.length,
                  proxyDecorator: (child, _, a) => AnimatedBuilder(
                    animation: a,
                    child: child,
                    builder: (context, child) => Material(
                      color: Colors.transparent,
                      elevation: 12 * a.value,
                      shadowColor: const Color(0x5523232B),
                      borderRadius: BorderRadius.circular(16),
                      child: child,
                    ),
                  ),
                  onReorderItem: (from, to) {
                    HapticFeedback.mediumImpact();
                    setState(() {
                      final b = _blocks.removeAt(from);
                      _blocks.insert(to.clamp(0, _blocks.length), b);
                    });
                    widget.onMoved();
                  },
                  itemBuilder: (context, i) {
                    final b = _blocks[i];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(b.id),
                      index: i,
                      child: _Row(index: i, block: b, line: _line(b), first: i == 0),
                    );
                  },
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.index, required this.block, required this.line, required this.first});

  final int index;
  final OwnBlock block;
  final String line;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final heading = block.type == OwnBlockType.h2;
    return Padding(
      // Headings start a group: a little air above them.
      padding: EdgeInsets.only(top: heading && !first ? 14 : 0, bottom: 8),
      child: Container(
        height: heading ? 54 : 48,
        padding: const EdgeInsetsDirectional.only(start: 14),
        decoration: BoxDecoration(
          color: heading ? Kit.pink.withValues(alpha: 0.55) : AppColors.whiteSec,
          borderRadius: BorderRadius.circular(16),
          boxShadow: heading ? null : notesSoftShadow,
        ),
        child: Row(children: [
          if (!heading) ...[
            Container(width: 10, height: 10, decoration: BoxDecoration(color: ownTypeSwatch(block.type), shape: BoxShape.circle)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: NText(line, size: heading ? 15 : 13.5, weight: heading ? 1000 : 700, maxLines: 1),
          ),
          if (!heading)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 8),
              child: NText(block.type.label, size: 11, weight: 700, color: AppColors.gray, maxLines: 1),
            ),
          Semantics(
            container: true,
            button: true,
            label: 'جابه‌جا کردن',
            child: ReorderableDragStartListener(
              index: index,
              child: const SizedBox(
                width: 46,
                height: 48,
                child: Icon(Icons.drag_indicator_rounded, size: 20, color: AppColors.black1),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
