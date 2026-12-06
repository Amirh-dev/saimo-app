import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:simo_learn/features/notes/notes_store.dart';
import 'package:simo_learn/presentation/widgets/app_page_transitions.dart';
import 'package:simo_learn/presentation/widgets/re_text.dart';
import 'package:simo_learn/utils/colors.dart';

/// The floating tab bar: a white capsule with a label under every tab. The
/// tab on screen has a solid orange icon and an orange label; the others are
/// grey outlines (design-previews/bottom-nav/v4.html, option 1).
class AppBottomNavigationBar extends StatelessWidget {
  const AppBottomNavigationBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;

  /// True while a bottom navigation bar is on the top-most route. Floating
  /// overlays (e.g. the task timer banner) use it to clear the bar.
  static final ValueNotifier<bool> isVisible = ValueNotifier<bool>(false);

  /// Height the bar takes above the bottom safe-area inset.
  static const double height = _NavBar._barHeight + _NavBar._bottomGap;

  /// Every screen's bar shares this hero tag: while screens change the bar
  /// stays where it is and the orange moves over to the new tab.
  static const String _heroTag = 'app-bottom-navigation-bar';

  @override
  Widget build(BuildContext context) {
    return _BottomNavPresence(
      child: Hero(
        tag: _heroTag,
        flightShuttleBuilder: _flight,
        child: _NavBar(
          position: _slotOf(currentIndex).toDouble(),
          onTap: onTap,
        ),
      ),
    );
  }

  static Widget _flight(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final from = ((fromHeroContext.widget as Hero).child as _NavBar).position;
    final to = ((toHeroContext.widget as Hero).child as _NavBar).position;
    if (reduceMotion(flightContext)) return _NavBar(position: to);

    // A pop runs the route animation from 1 back to 0.
    final (start, end) =
        direction == HeroFlightDirection.push ? (from, to) : (to, from);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => _NavBar(
        position: start,
        target: end,
        progress: Curves.easeOut.transform(animation.value),
      ),
    );
  }
}

class _NavItemSpec {
  const _NavItemSpec({
    required this.index,
    required this.label,
    required this.icon,
  });

  final int index;
  final String label;
  final _TabIcon icon;
}

/// The tabs from left to right; the bar reads right to left, home first.
const List<_NavItemSpec> _items = [
  _NavItemSpec(index: 4, label: 'پروفایل', icon: _TabIcon.profile),
  _NavItemSpec(index: 3, label: 'آمار', icon: _TabIcon.stats),
  _NavItemSpec(index: 2, label: 'کوله‌پشتی', icon: _TabIcon.backpack),
  _NavItemSpec(index: 1, label: 'تسک‌ها', icon: _TabIcon.tasks),
  _NavItemSpec(index: 0, label: 'خانه', icon: _TabIcon.home),
];

/// Slot of a tab from the left, or -1 for a screen that is not a tab.
int _slotOf(int index) => _items.indexWhere((item) => item.index == index);

class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.position,
    this.target,
    this.progress = 1,
    this.onTap,
  });

  /// The active slot from the left; negative when no tab is active.
  final double position;

  /// While the bar flies between screens: the slot it is moving to, and how
  /// far (0..1). The old tab fades out as the new one fades in.
  final double? target;
  final double progress;

  /// Null while the bar is flying between screens.
  final ValueChanged<int>? onTap;

  static const double _barHeight = 78;
  static const double _bottomGap = 12;

  double _activeness(int slot) {
    double at(double p) => p == slot ? 1 : 0;
    final to = target;
    if (to == null) return at(position);
    return lerpDouble(at(position), at(to), progress)!;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, _bottomGap),
        child: Container(
          height: _barHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: AppColors.black1.withValues(alpha: 0.08),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: AppColors.black1.withValues(alpha: 0.04),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (var slot = 0; slot < _items.length; slot++)
                Expanded(
                  child: _NavItem(
                    spec: _items[slot],
                    activeness: _activeness(slot),
                    onTap: onTap,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

const Color _offColor = Color(0xFF9C9CA5);

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.spec,
    required this.activeness,
    required this.onTap,
  });

  final _NavItemSpec spec;

  /// 1 when this tab is on screen, 0 when another is.
  final double activeness;
  final ValueChanged<int>? onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (_pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap;
    final a = widget.activeness;
    final spec = widget.spec;
    return Semantics(
      button: true,
      selected: a == 1,
      label: spec.label,
      child: GestureDetector(
        key: ValueKey('nav-item-${spec.index}'),
        behavior: HitTestBehavior.opaque,
        onTapDown: onTap == null ? null : (_) => _setPressed(true),
        onTapUp: onTap == null ? null : (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap(spec.index);
              },
        child: AnimatedScale(
          scale: _pressed ? 0.88 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _icon(a),
                  if (spec.icon == _TabIcon.backpack)
                    const Positioned(left: -14, top: -8, child: _DueBadge()),
                ],
              ),
              const SizedBox(height: 6),
              ReText(
                spec.label,
                fontSize: 11.5,
                fontWeight: lerpDouble(700, 900, a)!.round(),
                color: Color.lerp(_offColor, AppColors.primary, a),
                maxLines: 1,
                textAlign: TextAlign.center,
                overflow: TextOverflow.visible,
                lineHeight: 1.3,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(double a) {
    final icon = widget.spec.icon;
    final off = SvgPicture.string(icon.svg(active: false), width: 26, height: 26);
    final on = SvgPicture.string(icon.svg(active: true), width: 26, height: 26);
    if (a >= 1) return KeyedSubtree(key: const ValueKey('nav-icon-on'), child: on);
    if (a <= 0) return off;
    return Stack(
      children: [
        Opacity(opacity: 1 - a, child: off),
        Opacity(opacity: a, child: on),
      ],
    );
  }
}

/// Today's Leitner cards still to review, on the backpack tab.
class _DueBadge extends StatelessWidget {
  const _DueBadge();

  @override
  Widget build(BuildContext context) {
    final store = NotesStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final due = store.box.dueToday;
        if (due <= 0) return const SizedBox.shrink();
        return Container(
          key: const ValueKey('nav-due-badge'),
          constraints: const BoxConstraints(minWidth: 18),
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: AppColors.black1,
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: AppColors.white, width: 2),
          ),
          alignment: Alignment.center,
          child: ReText(
            due > 99 ? '+99' : '$due',
            fontSize: 10,
            fontWeight: 900,
            color: AppColors.white,
            textAlign: TextAlign.center,
            overflow: TextOverflow.visible,
            lineHeight: 1,
          ),
        );
      },
    );
  }
}

/// The bar's own rounded icons. Each has a body (filled when active) and
/// details (drawn white over the fill when active).
enum _TabIcon {
  home(
    body: '<path d="M4.8 11.4c0-1 .4-1.9 1.2-2.5l4.5-3.7a2.4 2.4 0 0 1 3 0l4.5 3.7c.8.6 1.2 1.5 1.2 2.5v6.2a3.2 3.2 0 0 1-3.2 3.2H8a3.2 3.2 0 0 1-3.2-3.2z"/>',
    details: '<path d="M10.6 16.4h2.8"/>',
  ),
  tasks(
    body: '<rect x="4.8" y="3.6" width="14.4" height="17.4" rx="4.6"/>',
    details: '<path d="M8.6 9.8l1.3 1.3 2.3-2.4M8.6 15.2l1.3 1.3 2.3-2.4M14.8 10.3h.9M14.8 15.7h.9"/>',
  ),
  backpack(
    body: '<path d="M5.2 12.4A6.8 6.8 0 0 1 18.8 12.4v5.4a3.2 3.2 0 0 1-3.2 3.2H8.4a3.2 3.2 0 0 1-3.2-3.2z"/>',
    details: '<path d="M9.6 12.6h4.8"/>',
    lines: '<path d="M9.6 6V4.9a2.4 2.4 0 0 1 4.8 0V6"/>',
  ),
  stats(
    body: '<rect x="4.2" y="12.2" width="3.8" height="8.6" rx="1.9"/><rect x="10.1" y="4" width="3.8" height="16.8" rx="1.9"/><rect x="16" y="8.6" width="3.8" height="12.2" rx="1.9"/>',
  ),
  profile(
    body: '<circle cx="12" cy="7.9" r="3.9"/><path d="M4.9 19.4c0-2.9 3.2-5 7.1-5s7.1 2.1 7.1 5c0 .8-.6 1.4-1.4 1.4H6.3c-.8 0-1.4-.6-1.4-1.4z"/>',
  );

  const _TabIcon({required this.body, this.details = '', this.lines = ''});

  final String body;
  final String details;

  /// Always drawn as lines, like the backpack's handle.
  final String lines;

  String svg({required bool active}) {
    const round = 'stroke-linecap="round" stroke-linejoin="round"';
    final color = active ? '#F14922' : '#9C9CA5';
    final detailColor = active ? '#FFFFFF' : color;
    final detailWidth = active ? 2 : 1.8;
    final fill = active ? color : 'none';
    // A filled shape needs only a thin edge, or close parts run together.
    final bodyWidth = active ? 1.2 : 1.8;
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
        '<g fill="none" stroke="$color" stroke-width="1.8" $round>$lines</g>'
        '<g fill="$fill" stroke="$color" stroke-width="$bodyWidth" $round>$body</g>'
        '<g fill="none" stroke="$detailColor" stroke-width="$detailWidth" $round>$details</g>'
        '</svg>';
  }
}

/// Reports to [AppBottomNavigationBar.isVisible] whether this bar's route is
/// the current one.
class _BottomNavPresence extends StatefulWidget {
  const _BottomNavPresence({required this.child});

  final Widget child;

  @override
  State<_BottomNavPresence> createState() => _BottomNavPresenceState();
}

class _BottomNavPresenceState extends State<_BottomNavPresence> {
  static final Set<_BottomNavPresenceState> _visible = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) ?? true) {
      _visible.add(this);
    } else {
      _visible.remove(this);
    }
    _sync();
  }

  @override
  void dispose() {
    _visible.remove(this);
    _sync();
    super.dispose();
  }

  // Deferred: listeners rebuild outside this subtree, which isn't allowed
  // mid-build.
  static void _sync() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppBottomNavigationBar.isVisible.value = _visible.isNotEmpty;
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AppBottomNavigationScaffold extends StatelessWidget {
  const AppBottomNavigationScaffold({
    super.key,
    required this.currentIndex,
    required this.body,
    required this.onTap,
  });

  final int currentIndex;
  final Widget body;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.gray1,
      body: body,
      bottomNavigationBar: AppBottomNavigationBar(
        currentIndex: currentIndex,
        onTap: onTap,
      ),
    );
  }
}
