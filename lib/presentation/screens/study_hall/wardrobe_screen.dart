import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';
import 'package:simo_learn/features/premium/premium_state.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';
import 'package:simo_learn/presentation/screens/study_hall/hall_pet_view.dart';
import 'package:simo_learn/presentation/screens/premium/index.dart' show openPremium;
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

export 'wardrobe_unlock.dart' show showWardrobeUnlock;

/// «کمد موچی»: hair (and its colour), outfit, hat, accessory, wrist,
/// and tattoo, a few of each open from the start and the rest unlocked by total study hours. Locked items can be
/// tried on but not saved (docs: docs/design/study-hall/remote-items/wardrobe.html).
/// The «ویژه» tab (premium skins) shows while premium is on sale. The other
/// tabs then mix in premium items, one free and one premium in turn, so they
/// are seen (user, 27 Dec 2026). All are tried on freely and saved with
/// اشتراک ویژه.
class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key, required this.initial, required this.totalSeconds, this.loadPremium});

  final HallMochi initial;
  final int totalSeconds;

  /// For tests: the premium status (null: unknown, treated as off). By
  /// default the app-wide [PremiumState], known from app start.
  final Future<PremiumStatus?> Function()? loadPremium;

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
const _muted = ThemeColor(0xFF6B6B73, 0xFFA5ACCB);

/// Whole Mochi, a bit of room round it.
const _vbWhole = '-66 -164 132 160';

/// Whole Mochi with room for tall hats and a companion.
const _vbTall = '-76 -196 152 192';

/// The arms, for wrist items.
const _vbArms = '-72 -86 144 84';

/// The one arm premium wrist items are on, with room for their glow.
const _vbArm = '-14 -116 120 114';

/// A companion beside Mochi.
const _vbPet = '-164 -104 104 102';

/// Premium items: tall hair, hats, wings.
const _vbRoomy = '-90 -198 180 196';

/// Skins with capes, wings and swords.
const _vbSkin = '-92 -204 184 202';

const _gold = Color(0xFFF0C040);

/// The best premium item of each tab needs this many hours: a gold name.
const hallTopHours = 1000;

String _hoursLeft(int hours, int total) => '${((hours * 3600 - total) / 3600).ceil()}';

/// The lock label used everywhere locked items show.
String _slotThing(HallSlot s, HallItem i) => switch (s) {
      HallSlot.outfit => 'لباس ${i.name}',
      HallSlot.hair => 'موی ${i.name}',
      HallSlot.tattoo => 'تتوی ${i.name}',
      HallSlot.acc || HallSlot.hat || HallSlot.pet || HallSlot.wrist || HallSlot.skin => i.name,
    };

/// Hair, outfit, hat and acc: a skin covers them.
const _covered = {HallSlot.hair, HallSlot.outfit, HallSlot.hat, HallSlot.acc};

class _WardrobeScreenState extends State<WardrobeScreen> {
  late HallMochi _m = widget.initial;
  HallSlot _tab = HallSlot.hair;

  /// On the skin slot: «مشاهیر», not «ویژه».
  bool _famous = false;

  int get _total => widget.totalSeconds;

  /// Premium on sale (the switch), and the user has it: from the app-wide
  /// state at once, so the «ویژه» skins don't show late.
  bool _premiumOn = PremiumState.instance.enabled;
  bool _premium = PremiumState.instance.active;

  @override
  void initState() {
    super.initState();
    if (widget.loadPremium == null) PremiumState.instance.addListener(_onPremium);
    _loadPremium();
  }

  @override
  void dispose() {
    PremiumState.instance.removeListener(_onPremium);
    super.dispose();
  }

  void _onPremium() {
    if (!mounted) return;
    setState(() {
      _premiumOn = PremiumState.instance.enabled;
      _premium = PremiumState.instance.active;
    });
  }

  Future<void> _loadPremium() async {
    final load = widget.loadPremium;
    if (load == null) {
      // Bought a moment ago, or the switch moved: the listener catches it.
      await PremiumState.instance.refresh();
      return;
    }
    PremiumStatus? status;
    try {
      status = await load();
    } catch (_) {
      status = null;
    }
    if (!mounted) return;
    setState(() {
      _premiumOn = status?.enabled ?? false;
      _premium = _premiumOn && (status?.active ?? false);
    });
  }

  /// Tabs: «ویژه» first (user, 7 Dec 2026), only while premium is on sale
  /// (or a skin is worn); then the rest in order.
  /// The skins of famous people have their own tab after it (user, 28 Dec
  /// 2026), once the server's list has them.
  List<({HallSlot slot, bool famous})> get _slots => [
        if (_premiumOn || _m.skin != 'none') ...[
          (slot: HallSlot.skin, famous: false),
          if (hallWardrobe[HallSlot.skin]!.any((i) => i.famous)) (slot: HallSlot.skin, famous: true),
        ],
        for (final s in HallSlot.values)
          // Companions are all premium.
          if (s != HallSlot.skin && (s != HallSlot.pet || _premiumOn || _m.pet != 'none')) (slot: s, famous: false),
      ];

  /// What the open tab shows.
  List<HallItem> get _tabItems => _tab != HallSlot.skin
      ? hallWardrobe[_tab]!
      : [
          for (final i in hallWardrobe[HallSlot.skin]!)
            if (i.id == 'none' || i.famous == _famous) i,
        ];

  bool _needsPremium(HallItem i) => i.premium && !_premium;

  void _wear(HallSlot slot, HallItem item) {
    HapticFeedback.selectionClick();
    if (_needsPremium(item)) AppAnalytics.instance.premiumGateShown(slot == HallSlot.skin ? 'skin' : 'wardrobe');
    setState(() => _m = _m.wear(slot, item.id));
  }

  /// «برگرد»: every locked item goes back to what was worn before.
  void _undoLocked() {
    var m = _m;
    for (final s in HallSlot.values) {
      final i = hallItem(s, m.of(s));
      if (i != null && (i.hours * 3600 > _total || _needsPremium(i))) m = m.wear(s, widget.initial.of(s));
    }
    // Big hair tried on took the hat off; it goes back with the hair.
    if (m.hat == 'none' && m.hair != _m.hair) m = m.copyWith(hat: widget.initial.hat);
    // Taking hair, outfit… back off a skin-free look may have taken the
    // skin off; the saved look decides.
    if (hallItem(HallSlot.skin, widget.initial.skin) case final i? when !_needsPremium(i)) m = m.copyWith(skin: widget.initial.skin);
    setState(() => _m = m);
  }

  @override
  Widget build(BuildContext context) {
    final locked = _m.lockedItems(_total, premium: _premium);
    final premiumLock = locked.where(_needsPremium).firstOrNull;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.whiteSec,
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
                    if (_tab == HallSlot.wrist && _m.armsCovered) ...[
                      const ReText('این لباس دست‌ها رو می‌پوشونه. دستبند با لباس‌های دیگه دیده می‌شه.',
                          key: ValueKey('wardrobe-arms-covered'),
                          fontSize: 12.5,
                          fontWeight: 700,
                          color: _muted,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.visible),
                      const SizedBox(height: 10),
                    ],
                    _grid(_tab, _mixed(_tabItems)),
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
              premiumLock != null
                  ? _premiumBar(premiumLock)
                  : locked.isEmpty
                      ? _saveBar()
                      : _lockedBar(locked.first),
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
                hallMochiSvg(_m, viewBox: '-150 -198 300 196', mood: tryOn ? 'normal' : 'happy'),
                key: const ValueKey('wardrobe-preview'),
                alignment: Alignment.bottomCenter,
              ),
            ),
            // The companion on its own, so it can jump when picked.
            if (_m.petItem case final pet?)
              Positioned.fill(
                top: 10,
                child: LayoutBuilder(builder: (_, box) {
                  // The scale of the picture above.
                  final k = math.min(box.maxWidth / 300, box.maxHeight / 196), size = 120 * k;
                  return Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      left: box.maxWidth / 2 + hallPetBeside * k - size / 2,
                      top: box.maxHeight + 2 * k - size * HallPetView.feet,
                      child: HallPetView(key: const ValueKey('wardrobe-pet'), pet: pet, size: size, alive: false, greets: true),
                    ),
                  ]);
                }),
              ),
            if (tryOn)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  key: const ValueKey('wardrobe-trying'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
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
                  border: Border.all(color: _m.color == i ? AppColors.black1 : AppColors.whiteSec, width: _m.color == i ? 2.5 : 0),
                  boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ),
        ],
      );

  /// The tabs don't fit a row: they scroll, each with a dot when it holds
  /// something worn now.
  Widget _tabs() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final (slot: s, :famous) in _slots)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: GestureDetector(
                key: ValueKey('wardrobe-tab-${famous ? 'famous' : s.name}'),
                onTap: () => setState(() {
                  _tab = s;
                  _famous = famous;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _isTab(s, famous) ? AppColors.inverse : AppColors.gray1, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (s == HallSlot.skin) ...[
                      Icon(Icons.workspace_premium_rounded, size: 16, color: _isTab(s, famous) ? _gold : const Color(0xFFC99A1E)),
                      const SizedBox(width: 4),
                    ],
                    ReText(famous ? 'مشاهیر' : s.label, fontSize: 13, fontWeight: 900, color: _isTab(s, famous) ? Colors.white : _muted),
                    if (_m.of(s) != 'none' && (s != HallSlot.skin || (_m.skinItem?.famous ?? false) == famous)) ...[
                      const SizedBox(width: 5),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(color: _isTab(s, famous) ? AppColors.whiteSec : AppColors.primary, shape: BoxShape.circle),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
        ]),
      );

  bool _isTab(HallSlot s, bool famous) => _tab == s && (s != HallSlot.skin || _famous == famous);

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
                  border: Border.all(color: _m.hairColor == i ? AppColors.primary : AppColors.whiteSec, width: _m.hairColor == i ? 3 : 2),
                  boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 4, offset: Offset(0, 1))],
                ),
              ),
            ),
        ],
      );

  /// The thumbnail look for [item] in [slot]: your Mochi wearing it.
  String _thumb(HallSlot slot, String id) {
    // Other tabs show your Mochi without its skin, or nothing would change.
    final premium = hallItem(slot, id)?.premium == true;
    final m = (_covered.contains(slot) || slot == HallSlot.tattoo ? _m.copyWith(skin: 'none') : _m).wear(slot, id);
    return switch (slot) {
      HallSlot.skin => hallMochiSvg(m, viewBox: _vbSkin),
      // Tattoos are small: the face only, without anything on the head.
      HallSlot.tattoo => hallMochiSvg(m.copyWith(hair: 'none', acc: 'none', hat: 'none'), viewBox: '-52 -112 104 96'),
      HallSlot.hair => hallMochiSvg(m.copyWith(acc: 'none', hat: 'none'), viewBox: premium ? _vbRoomy : _vbTall),
      // A sleeve over the hands would hide every one of them.
      HallSlot.wrist => hallMochiSvg(m.armsCovered ? m.copyWith(outfit: 'hoodie') : m, viewBox: premium ? _vbArm : _vbArms),
      HallSlot.hat => hallMochiSvg(m, viewBox: premium ? _vbRoomy : _vbTall),
      HallSlot.pet => hallMochiSvg(m, viewBox: id == 'none' ? _vbWhole : _vbPet, pet: true),
      _ => hallMochiSvg(m, viewBox: premium ? _vbRoomy : _vbWhole),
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

  /// One free item, one premium, in turn (after «هیچی»); what is left of
  /// either kind follows. Premium ones show only while premium is on sale,
  /// or when worn. Most premium ones need study hours too: the nearest first.
  List<HallItem> _mixed(List<HallItem> items) {
    if (_tab == HallSlot.skin) return _ordered(items);
    final free = _ordered([for (final i in items) if (!i.premium) i]);
    final paid = _ordered([for (final i in items) if (i.premium && (_premiumOn || _m.of(_tab) == i.id)) i]);
    final first = free.isNotEmpty && free.first.id == 'none' ? 1 : 0;
    return [
      ...free.take(first),
      for (var k = 0; k < math.max(free.length - first, paid.length); k++) ...[
        if (first + k < free.length) free[first + k],
        if (k < paid.length) paid[k],
      ],
    ];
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
              // Skins without premium show «ویژه» alone; the other premium items
              // say their hours too, so nobody buys without knowing them.
              hours: i.hours * 3600 > _total && (!_needsPremium(i) || slot != HallSlot.skin) ? i.hours : null,
              dim: !_needsPremium(i),
              // In the mixed tabs the mark stays for subscribers too.
              premium: _needsPremium(i) || (i.premium && slot != HallSlot.skin),
              legend: i.premium && i.hours >= (slot == HallSlot.skin ? 1 : hallTopHours),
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
        if (!_needsPremium(i) && i.hours * 3600 > _total && (best == null || i.hours < best.hours)) best = i;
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
      decoration: const BoxDecoration(color: AppColors.whiteSec, border: Border(top: BorderSide(color: ThemeColor(0xFFF0F0F2, 0xFF2A3152)))),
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

  bool _isSkin(HallItem item) => identical(item, _m.skinItem);

  /// A premium item tried on without premium: keep it with اشتراک ویژه.
  Widget _premiumBar(HallItem item) => Container(
        key: const ValueKey('wardrobe-premium'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: const BoxDecoration(color: AppColors.whiteSec, border: Border(top: BorderSide(color: ThemeColor(0xFFF0F0F2, 0xFF2A3152)))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(100)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.workspace_premium_rounded, size: 13, color: Color(0xFF4A3200)),
                  const SizedBox(width: 3),
                  ReText(_isSkin(item) ? 'اسکین ویژه' : 'آیتم ویژه', fontSize: 11, fontWeight: 900, color: const Color(0xFF4A3200)),
                ]),
              ),
              const SizedBox(width: 8),
              Expanded(child: ReText(item.name, fontSize: 15, fontWeight: 1000, color: AppColors.black1, textAlign: TextAlign.right)),
            ]),
            const SizedBox(height: 6),
            ReText(
              item.hours > 0 && _isSkin(item)
                  ? 'این نسخهٔ افسانه‌ای با اشتراک ویژه و ${item.hours} ساعت مطالعه باز می‌شود.'
                  : !_isSkin(item)
                      ? item.hours * 3600 > _total
                          ? 'این آیتم با اشتراک ویژه و ${item.hours} ساعت مطالعه باز می‌شود. شما تا الان ${_total ~/ 3600} ساعت مطالعه کرده‌اید.'
                          : item.hours == 0
                              ? 'این آیتم مخصوص اشتراک ویژه است و ساعت مطالعه لازم ندارد. با فعال کردن اشتراک، همین حالا باز می‌شود.'
                              : 'شما ساعت مطالعهٔ لازم برای این آیتم را دارید و با فعال کردن اشتراک ویژه، همین حالا باز می‌شود.'
                      : 'این اسکین مخصوص اشتراک ویژه است. با فعال کردن اشتراک، آن را نگه می‌دارید و بقیهٔ اسکین‌های ویژه هم برایتان باز می‌شود.',
              fontSize: 12.5,
              fontWeight: 700,
              color: _muted,
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.visible,
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _button('برگرد', key: const ValueKey('wardrobe-undo'), main: false, onTap: _undoLocked)),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _button('دیدن اشتراک ویژه', key: const ValueKey('wardrobe-see-premium'), onTap: () async {
                  await openPremium(context, source: 'wardrobe');
                  if (mounted) await _loadPremium();
                }),
              ),
            ]),
          ],
        ),
      );

  Widget _lockedBar(HallItem item) {
    final slot = HallSlot.values.firstWhere((s) => _m.of(s) == item.id && hallItem(s, item.id) == item);
    final hours = _total ~/ 3600;
    return Container(
      key: const ValueKey('wardrobe-locked'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(color: AppColors.whiteSec, border: Border(top: BorderSide(color: ThemeColor(0xFFF0F0F2, 0xFF2A3152)))),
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
            decoration: BoxDecoration(color: const ThemeColor(0xFFEDEDF0, 0xFF2A3152), borderRadius: BorderRadius.circular(100)),
            child: ReText('${_hoursLeft(item.hours, _total)} ساعت دیگه باز می‌شه',
                key: const ValueKey('wardrobe-locked-left'), fontSize: 14.5, fontWeight: 1000, color: const ThemeColor(0xFF9A9AA3, 0xFF7F87A8)),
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
          disabledBackgroundColor: const ThemeColor(0xFFEDEDF0, 0xFF2A3152),
          shape: const StadiumBorder(),
        ),
        child: ReText(label, fontSize: 15, fontWeight: 1000, color: onTap == null ? const ThemeColor(0xFF9A9AA3, 0xFF7F87A8) : (main ? Colors.white : AppColors.black1)),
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
            const Positioned.fill(child: ColoredBox(color: ThemeColor(0xFFE6E6EA, 0xFF39416A))),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: value, child: const ColoredBox(color: AppColors.primary, child: SizedBox.expand())),
            ),
          ]),
        ),
      );
}

class _Tile extends StatelessWidget {
  const _Tile(
      {super.key,
      required this.svg,
      required this.name,
      required this.selected,
      required this.onTap,
      this.hours,
      this.progress = 1,
      this.dim = true,
      this.premium = false,
      this.legend = false});

  final String svg;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  /// Set while locked: the hours it needs.
  final int? hours;
  final double progress;

  /// A locked item is paler; one that also needs premium keeps its colours.
  final bool dim;

  /// Needs اشتراک ویژه: a gold «ویژه» badge (tried on, not dimmed).
  final bool premium;

  /// A legendary skin: its name sits on a gold plate.
  final bool legend;

  @override
  Widget build(BuildContext context) {
    final locked = hours != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const ThemeColor(0xFFFFF1EB, 0xFF392D39) : const ThemeColor(0xFFF6F6F8, 0xFF141930),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 2),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                const SizedBox(height: 6),
                Expanded(child: Opacity(opacity: locked && dim ? .55 : 1, child: SvgPicture.string(svg))),
                const SizedBox(height: 4),
                _NamePlate(name, dim: locked && dim, legend: legend, selected: selected),
                SizedBox(height: locked ? 15 : 8),
              ],
            ),
            if (premium)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    // Beside the hours there is room for the word only.
                    if (!locked) ...const [
                      Icon(Icons.workspace_premium_rounded, size: 11, color: Color(0xFF4A3200)),
                      SizedBox(width: 2),
                    ],
                    const ReText('ویژه', fontSize: 10, fontWeight: 900, color: Color(0xFF4A3200)),
                  ]),
                ),
              ),
            if (locked) ...[
              Positioned(
                top: 6,
                left: premium ? null : 6,
                right: premium ? 6 : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.inverse, borderRadius: BorderRadius.circular(100)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    ReText('$hours ساعت', fontSize: 10, fontWeight: 900, color: Colors.white),
                    // Beside «ویژه» there is no room for the lock.
                    if (!premium) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.lock_rounded, size: 10, color: Colors.white),
                    ],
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

/// The name under a tile: a small white plate; a pair's «۱»/«۲» sits in its
/// own round badge instead of trailing the name. Legendary ones get gold.
class _NamePlate extends StatelessWidget {
  const _NamePlate(this.name, {this.dim = false, this.legend = false, this.selected = false});
  final String name;
  final bool dim;
  final bool legend;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final m = RegExp(r'^(.+?)\s+([۱۲])$').firstMatch(name);
    final title = m?.group(1) ?? name;
    final ink = legend ? const Color(0xFF5A3A0A) : (dim ? const ThemeColor(0xFF8A8A92, 0xFF949BBB) : AppColors.black1);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        height: 24,
        padding: EdgeInsetsDirectional.only(start: 8, end: m == null ? 8 : 3),
        decoration: BoxDecoration(
          color: legend ? null : AppColors.whiteSec,
          gradient: legend ? const LinearGradient(colors: [Color(0xFFF0C040), Color(0xFFFFE58A)]) : null,
          borderRadius: BorderRadius.circular(100),
          boxShadow: [BoxShadow(color: selected ? const Color(0x22F04E23) : const Color(0x12000000), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ReText(title, fontSize: 11.5, fontWeight: 1000, color: ink, maxLines: 1),
            ),
          ),
          if (m != null) ...[
            const SizedBox(width: 4),
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: dim ? const ThemeColor(0xFFE6E6EA, 0xFF39416A) : (selected ? AppColors.primary : AppColors.inverse), shape: BoxShape.circle),
              child: ReText(m.group(2)!, fontSize: 10.5, fontWeight: 1000, color: Colors.white, lineHeight: 1.2),
            ),
          ],
        ]),
      ),
    );
  }
}
