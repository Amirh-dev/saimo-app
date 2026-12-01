import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// «کمد موچی»: hair (and its colour), outfit, hat, accessory, wrist,
/// and tattoo, a few of each open from the start and the rest unlocked by total study hours. Locked items can be
/// tried on but not saved (docs: docs/design/study-hall/remote-items/wardrobe.html).
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key, required this.initial, required this.totalSeconds});

  final HallMochi initial;
  final int totalSeconds;

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

/// What the wardrobe closed with: a look to save, or «بریم بخونیم».
class WardrobeResult {
  const WardrobeResult.saved(HallMochi this.look) : study = false;
  const WardrobeResult.study()
      : look = null,
        study = true;

  final HallMochi? look;
  final bool study;
}

const _warm = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE7B0), Color(0xFFFFC566)]);
const _muted = Color(0xFF6B6B73);

/// Whole Mochi, a bit of room round it.
const _vbWhole = '-66 -164 132 160';

/// Whole Mochi with room for tall hats and a companion.
const _vbTall = '-76 -196 152 192';

/// The arms, for wrist items.
const _vbArms = '-72 -86 144 84';

String _hoursLeft(int hours, int total) => '${((hours * 3600 - total) / 3600).ceil()}';

/// The lock label used everywhere locked items show.
String _slotThing(HallSlot s, HallItem i) => switch (s) {
      HallSlot.outfit => 'لباس ${i.name}',
      HallSlot.hair => 'موی ${i.name}',
      HallSlot.tattoo => 'تتوی ${i.name}',
      HallSlot.acc || HallSlot.hat || HallSlot.wrist => i.name,
    };

class _WardrobeScreenState extends State<WardrobeScreen> {
  late HallMochi _m = widget.initial;
  HallSlot _tab = HallSlot.hair;

  int get _total => widget.totalSeconds;

  void _wear(HallSlot slot, HallItem item) {
    HapticFeedback.selectionClick();
    setState(() => _m = _m.wear(slot, item.id));
  }

  /// «برگرد»: every locked item goes back to what was worn before.
  void _undoLocked() {
    var m = _m;
    for (final s in HallSlot.values) {
      final i = hallItem(s, m.of(s));
      if (i != null && i.hours * 3600 > _total) m = m.wear(s, widget.initial.of(s));
    }
    setState(() => _m = m);
  }

  @override
  Widget build(BuildContext context) {
    final locked = _m.lockedItems(_total);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _preview(tryOn: locked.isNotEmpty),
                    const SizedBox(height: 12),
                    _colors(),
                    const SizedBox(height: 12),
                    _tabs(),
                    const SizedBox(height: 12),
                    _grid(_tab, _ordered(hallWardrobe[_tab]!)),
                    if (_tab == HallSlot.hair) ...[
                      const SizedBox(height: 14),
                      const ReText('رنگ مو', fontSize: 14, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
                      const SizedBox(height: 8),
                      _hairColors(),
                      for (final g in hallFaceGroups) ...[
                        const SizedBox(height: 14),
                        ReText(g.name, fontSize: 14, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
                        const SizedBox(height: 8),
                        _faceGrid(g),
                      ],
                    ],
                  ]),
                ),
              ),
              locked.isEmpty ? _saveBar() : _lockedBar(locked.first),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(
          children: [
            const SizedBox(width: 38),
            const Expanded(child: ReText('کمد موچی', fontSize: 18, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.center)),
            GestureDetector(
              key: const ValueKey('wardrobe-close'),
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(color: AppColors.gray1, shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, size: 20, color: _muted),
              ),
            ),
          ],
        ),
      );

  Widget _preview({required bool tryOn}) => Container(
        height: 214,
        decoration: BoxDecoration(gradient: _warm, borderRadius: BorderRadius.circular(26)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              top: 10,
              child: SvgPicture.string(
                hallMochiSvg(_m, viewBox: '-84 -198 168 196', mood: tryOn ? 'normal' : 'happy'),
                key: const ValueKey('wardrobe-preview'),
                alignment: Alignment.bottomCenter,
              ),
            ),
            if (tryOn)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  key: const ValueKey('wardrobe-trying'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
                  child: const ReText('امتحانی', fontSize: 11.5, fontWeight: 900, color: Colors.white),
                ),
              ),
          ],
        ),
      );

  Widget _colors() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < hallMochiColors.length; i++)
            GestureDetector(
              key: ValueKey('wardrobe-color-$i'),
              onTap: () => setState(() => _m = _m.copyWith(color: i)),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Color(int.parse('FF${hallMochiColors[i].substring(1)}', radix: 16)),
                  shape: BoxShape.circle,
                  border: Border.all(color: _m.color == i ? AppColors.black1 : Colors.white, width: _m.color == i ? 2.5 : 0),
                  boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ),
        ],
      );

  /// Seven tabs don't fit a row: they scroll, each with a dot when it holds
  /// something worn now.
  Widget _tabs() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final s in HallSlot.values)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: GestureDetector(
                key: ValueKey('wardrobe-tab-${s.name}'),
                onTap: () => setState(() => _tab = s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _tab == s ? AppColors.black1 : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    ReText(s.label, fontSize: 13, fontWeight: 900, color: _tab == s ? Colors.white : _muted),
                    if (_m.of(s) != 'none') ...[
                      const SizedBox(width: 5),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(color: _tab == s ? Colors.white : AppColors.primary, shape: BoxShape.circle),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
        ]),
      );

  Widget _hairColors() => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < hallMochiHairColors.length; i++)
            GestureDetector(
              key: ValueKey('wardrobe-hair-color-$i'),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _m = _m.copyWith(hairColor: i));
              },
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Color(int.parse('FF${hallMochiHairColors[i].substring(1)}', radix: 16)),
                  shape: BoxShape.circle,
                  border: Border.all(color: _m.hairColor == i ? AppColors.primary : Colors.white, width: _m.hairColor == i ? 3 : 2),
                  boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ),
        ],
      );

  /// The thumbnail look for [item] in [slot]: your Mochi wearing it.
  String _thumb(HallSlot slot, String id) {
    final m = _m.wear(slot, id);
    return switch (slot) {
      // Tattoos are small: the face only, without anything on the head.
      HallSlot.tattoo => hallMochiSvg(m.copyWith(hair: 'none', acc: 'none', hat: 'none'), viewBox: '-52 -112 104 96'),
      HallSlot.hair => hallMochiSvg(m.copyWith(acc: 'none', hat: 'none'), viewBox: _vbTall),
      HallSlot.wrist => hallMochiSvg(m, viewBox: _vbArms),
      HallSlot.hat => hallMochiSvg(m, viewBox: _vbTall),
      _ => hallMochiSvg(m, viewBox: _vbWhole),
    };
  }

  /// Items you have first, in the list's order; then the locked ones, the
  /// nearest first.
  List<HallItem> _ordered(List<HallItem> items) {
    final open = [for (final i in items) if (i.hours * 3600 <= _total) i];
    // Same hours keep the list's order (List.sort is not stable).
    final pos = {for (var k = 0; k < items.length; k++) items[k]: k};
    final locked = [for (final i in items) if (i.hours * 3600 > _total) i]
      ..sort((a, b) => a.hours != b.hours ? a.hours.compareTo(b.hours) : pos[a]!.compareTo(pos[b]!));
    return [...open, ...locked];
  }

  Widget _grid(HallSlot slot, List<HallItem> items) => GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 9,
        crossAxisSpacing: 9,
        childAspectRatio: .86,
        children: [
          for (final i in items)
            _Tile(
              key: ValueKey('wardrobe-item-${slot.name}-${i.id}'),
              svg: _thumb(slot, i.id),
              name: i.name,
              selected: _m.of(slot) == i.id,
              hours: i.hours * 3600 > _total ? i.hours : null,
              progress: i.hours == 0 ? 1 : (_total / (i.hours * 3600)).clamp(0, 1).toDouble(),
              onTap: () => _wear(slot, i),
            ),
        ],
      );

  /// «هیچی» and the styles of [g]; one at a time, tapping the worn one takes
  /// it off.
  Widget _faceGrid(HallFaceGroup g) {
    final worn = g.styles.where((s) => _m.face.contains(s.id)).firstOrNull?.id;
    Widget tile(String? id, String name) => _Tile(
          key: ValueKey('wardrobe-face-${id ?? '${g.id}-none'}'),
          // Your face with only this group changed, nothing on the head.
          svg: hallMochiSvg(_m.withFace(g, id).copyWith(acc: 'none', hair: 'none', hat: 'none'), viewBox: '-56 -126 112 108'),
          name: name,
          selected: worn == id,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _m = _m.withFace(g, worn == id ? null : id));
          },
        );
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 9,
      crossAxisSpacing: 9,
      childAspectRatio: .86,
      children: [
        tile(null, 'هیچی'),
        for (final s in g.styles) tile(s.id, s.name),
      ],
    );
  }

  /// The next locked item overall, for the hours card.
  HallItem? get _next {
    HallItem? best;
    for (final items in hallWardrobe.values) {
      for (final i in items) {
        if (i.hours * 3600 > _total && (best == null || i.hours < best.hours)) best = i;
      }
    }
    return best;
  }

  Widget _saveBar() {
    final next = _next;
    final hours = _total ~/ 3600;
    final changed = _m != widget.initial;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFF0F0F2)))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(color: AppColors.gray1, borderRadius: BorderRadius.circular(18)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Expanded(
                    child: ReText('تا الان $hours ساعت خوندی',
                        key: const ValueKey('wardrobe-hours'), fontSize: 12.5, fontWeight: 900, color: AppColors.black1, textAlign: TextAlign.right),
                  ),
                  if (next != null)
                    ReText('${_hoursLeft(next.hours, _total)} ساعت تا ${next.name}', fontSize: 12, fontWeight: 700, color: _muted),
                ]),
                if (next != null) ...[
                  const SizedBox(height: 8),
                  _Bar((_total / (next.hours * 3600)).clamp(0, 1).toDouble()),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          _button('ذخیره', key: const ValueKey('wardrobe-save'), onTap: changed ? () => Navigator.of(context).pop(WardrobeResult.saved(_m)) : null),
        ],
      ),
    );
  }

  Widget _lockedBar(HallItem item) {
    final slot = HallSlot.values.firstWhere((s) => _m.of(s) == item.id && hallItem(s, item.id) == item);
    final hours = _total ~/ 3600;
    return Container(
      key: const ValueKey('wardrobe-locked'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFF0F0F2)))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReText(_slotThing(slot, item), fontSize: 15, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right),
          const SizedBox(height: 4),
          ReText('با ${item.hours} ساعت مطالعه مال تو می‌شه. تا الان $hours ساعت خوندی.',
              fontSize: 12.5, fontWeight: 700, color: _muted, textAlign: TextAlign.right, maxLines: 3, overflow: TextOverflow.visible),
          const SizedBox(height: 10),
          _Bar((_total / (item.hours * 3600)).clamp(0, 1).toDouble()),
          const SizedBox(height: 12),
          Container(
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: const Color(0xFFEDEDF0), borderRadius: BorderRadius.circular(100)),
            child: ReText('${_hoursLeft(item.hours, _total)} ساعت دیگه باز می‌شه',
                key: const ValueKey('wardrobe-locked-left'), fontSize: 14.5, fontWeight: 1000, color: const Color(0xFF9A9AA3)),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _button('برگرد', key: const ValueKey('wardrobe-undo'), main: false, onTap: _undoLocked)),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: _button('بریم بخونیم',
                  key: const ValueKey('wardrobe-study'), onTap: () => Navigator.of(context).pop(const WardrobeResult.study())),
            ),
          ]),
        ],
      ),
    );
  }
}

Widget _button(String label, {Key? key, VoidCallback? onTap, bool main = true}) => SizedBox(
      height: 52,
      child: FilledButton(
        key: key,
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: main ? AppColors.primary : AppColors.gray1,
          disabledBackgroundColor: const Color(0xFFEDEDF0),
          shape: const StadiumBorder(),
        ),
        child: ReText(label, fontSize: 15, fontWeight: 1000, color: onTap == null ? const Color(0xFF9A9AA3) : (main ? Colors.white : AppColors.black1)),
      ),
    );

class _Bar extends StatelessWidget {
  const _Bar(this.value, {this.height = 6});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFFE6E6EA))),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: value, child: const ColoredBox(color: AppColors.primary, child: SizedBox.expand())),
            ),
          ]),
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.svg, required this.name, required this.selected, required this.onTap, this.hours, this.progress = 1});

  final String svg;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// Set while locked: the hours it needs.
  final int? hours;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final locked = hours != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1EB) : const Color(0xFFF6F6F8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 2),
        ),
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 6),
                Expanded(child: Opacity(opacity: locked ? .55 : 1, child: SvgPicture.string(svg))),
                ReText(name, fontSize: 11.5, fontWeight: 900, color: locked ? const Color(0xFF8A8A92) : AppColors.black1, maxLines: 1),
                SizedBox(height: locked ? 16 : 10),
              ],
            ),
            if (locked) ...[
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.black1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    ReText('$hours ساعت', fontSize: 10, fontWeight: 900, color: Colors.white),
                    const SizedBox(width: 3),
                    const Icon(Icons.lock_rounded, size: 10, color: Colors.white),
                  ]),
                ),
              ),
              Positioned(left: 14, right: 14, bottom: 7, child: _Bar(progress, height: 4)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The moment an item unlocks, on the desk. True = «بپوشش».
Future<bool?> showWardrobeUnlock(BuildContext context, {required HallMochi look, required HallSlot slot, required HallItem item, required int others}) {
  return showDialog<bool>(
    context: context,
    barrierColor: const Color(0xB31E2140),
    builder: (context) => Directionality(
      textDirection: TextDirection.rtl,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Material(
            color: Colors.transparent,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 90),
                  padding: const EdgeInsets.fromLTRB(20, 104, 20, 20),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ReText('${_slotThing(slot, item)} مال تو شد!',
                          key: const ValueKey('unlock-title'), fontSize: 20, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.center),
                      const SizedBox(height: 6),
                      ReText(
                        others > 0 ? '${item.hours} ساعت درس خوندی. $others چیز دیگه هم توی کمد باز شد.' : '${item.hours} ساعت درس خوندی.',
                        fontSize: 13,
                        fontWeight: 700,
                        color: _muted,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.visible,
                      ),
                      const SizedBox(height: 18),
                      Row(children: [
                        Expanded(child: _button('بعداً', key: const ValueKey('unlock-later'), main: false, onTap: () => Navigator.of(context).pop(false))),
                        const SizedBox(width: 10),
                        Expanded(flex: 2, child: _button('بپوشش', key: const ValueKey('unlock-wear'), onTap: () => Navigator.of(context).pop(true))),
                      ]),
                    ],
                  ),
                ),
                Container(
                  width: 180,
                  height: 180,
                  decoration: const BoxDecoration(
                    gradient: _warm,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: Color(0xFFFFF4D6), spreadRadius: 8),
                      BoxShadow(color: Color(0x8CFFC566), blurRadius: 50, spreadRadius: 16),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SvgPicture.string(hallMochiSvg(look.wear(slot, item.id), viewBox: '-70 -160 140 156', mood: 'happy'),
                      alignment: Alignment.bottomCenter),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
