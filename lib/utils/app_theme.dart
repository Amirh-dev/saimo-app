import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/utils/colors.dart';

/// What the student picked in settings.
enum AppThemeChoice {
  light,
  dark,

  /// Light by day, dark by night; see [isDaytime].
  smart,
}

/// Day is 06:00 to 18:00 in Tehran, wherever the phone's clock is set. The
/// study desk's window and the smart theme go by it.
bool isDaytime(DateTime now) {
  final t = now.toUtc().add(_tehran);
  return t.hour >= 6 && t.hour < 18;
}

const _tehran = Duration(hours: 3, minutes: 30);

/// How long until day turns to night or back.
Duration untilDayChange(DateTime now) {
  final t = now.toUtc().add(_tehran);
  final hour = t.hour < 6 ? 6 : (t.hour < 18 ? 18 : 30);
  return DateTime.utc(t.year, t.month, t.day, hour).difference(t);
}

/// Light or «نیمه‌شب», kept on this device. Light until the student asks for
/// something else.
class AppTheme extends ChangeNotifier with WidgetsBindingObserver {
  AppTheme._();

  static final AppTheme instance = AppTheme._();

  static const _key = 'app_theme';

  AppThemeChoice _choice = AppThemeChoice.light;
  bool _observing = false;
  Timer? _dayChange;

  /// The clock; tests set their own.
  @visibleForTesting
  DateTime Function() now = DateTime.now;

  AppThemeChoice get choice => _choice;
  bool get isDark => ThemeColor.isDark;

  /// Reads the saved choice; call it before the first frame.
  Future<void> load() async {
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
    }
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      _choice = AppThemeChoice.values.asNameMap()[saved] ?? AppThemeChoice.light;
    } catch (_) {
      _choice = AppThemeChoice.light;
    }
    _apply();
  }

  Future<void> choose(AppThemeChoice choice) async {
    if (choice == _choice) return;
    _choice = choice;
    _apply(force: true);
    try {
      await (await SharedPreferences.getInstance()).setString(_key, choice.name);
    } catch (_) {
      // It still holds for this run.
    }
  }

  /// The timer does not run while the phone sleeps, so look again on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _apply();
  }

  void _apply({bool force = false}) {
    final dark = switch (_choice) {
      AppThemeChoice.light => false,
      AppThemeChoice.dark => true,
      AppThemeChoice.smart => !isDaytime(now()),
    };
    _dayChange?.cancel();
    _dayChange = _choice == AppThemeChoice.smart
        ? Timer(untilDayChange(now()) + const Duration(seconds: 1), _apply)
        : null;
    final changed = dark != ThemeColor.isDark;
    ThemeColor.isDark = dark;
    if (changed || force) notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _dayChange?.cancel();
    _dayChange = null;
    now = DateTime.now;
    _choice = AppThemeChoice.light;
    ThemeColor.isDark = false;
  }
}

/// Shows a theme change on the running app without losing the open screens.
///
/// The widgets hold the same [ThemeColor]s before and after, so nothing looks
/// changed to the framework. This rebuilds every element, and moves the tree
/// to a new parent, which drops the paints and text layouts made with the old
/// colors.
class AppThemeScope extends StatefulWidget {
  const AppThemeScope({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<AppThemeScope> createState() => _AppThemeScopeState();
}

class _AppThemeScopeState extends State<AppThemeScope> {
  final _tree = GlobalKey();
  late bool _dark = AppTheme.instance.isDark;

  static const _lightBars = SystemUiOverlayStyle(
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  static const _darkBars = SystemUiOverlayStyle(
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: AppColors.gray1,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  @override
  void initState() {
    super.initState();
    AppTheme.instance.addListener(_onTheme);
  }

  @override
  void dispose() {
    AppTheme.instance.removeListener(_onTheme);
    super.dispose();
  }

  void _onTheme() {
    final dark = AppTheme.instance.isDark;
    if (dark == _dark) return;
    void refresh(Element element) {
      element.markNeedsBuild();
      if (element is RenderObjectElement) element.renderObject.markNeedsPaint();
      element.visitChildren(refresh);
    }

    context.visitChildElements(refresh);
    // Text keeps its laid-out glyphs, color included, until the fonts change.
    // ignore: invalid_use_of_protected_member
    unawaited(PaintingBinding.instance.handleSystemMessage(const {'type': 'fontsChange'}));
    setState(() => _dark = dark);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _dark ? _darkBars : _lightBars,
        child: KeyedSubtree(
          key: ValueKey(_dark),
          child: Builder(key: _tree, builder: widget.builder),
        ),
      );
}
