import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/presentation/screens/tasks/task_timer_service.dart';

/// A phone setting focus mode needs; the names are the ones MainActivity's
/// `openSetting` knows, but for [popup].
enum FocusNeed {
  /// Do Not Disturb access.
  quiet('quiet'),

  /// Usage access: which app is in front.
  usage('usage'),

  /// Drawing over other apps: the cover on a locked one.
  overlay('overlay'),

  /// Xiaomi's own switch, without which «برگرد سر درس» may not open Saimo.
  popup('backgroundPopup');

  const FocusNeed(this.setting);
  final String setting;
}

/// An app on the phone that can be locked.
@immutable
class PhoneApp {
  const PhoneApp({required this.id, required this.name, this.distracting = false, this.icon});

  final String id;
  final String name;

  /// A game, a messenger or a feed: preselected the first time.
  final bool distracting;
  final Uint8List? icon;
}

/// The phone's side of focus mode (FocusSession.kt).
abstract interface class FocusPlatform {
  /// What is still off; null where focus mode does not exist (iOS, web).
  Future<Set<FocusNeed>?> missing();
  Future<void> open(FocusNeed need);
  Future<List<PhoneApp>> apps();
  Future<void> start({required bool quiet, required Set<String> apps, required DateTime until});
  Future<void> stop();
}

/// While a task timer or an exam runs, the phone goes on Do Not Disturb (on
/// by default) and the apps the student picked are locked (off by default).
/// Both end with the pause, the break, or the end of the timer or exam.
///
/// Notifies when the settings or the phone's permissions change, not when a
/// session starts or ends.
class FocusMode extends ChangeNotifier with WidgetsBindingObserver {
  @visibleForTesting
  FocusMode(this._timer, this._platform);

  static FocusMode instance = FocusMode(TaskTimerService.instance, _ChannelFocusPlatform());

  static const _quietKey = 'focus_quiet';
  static const _lockKey = 'focus_lock';
  static const _appsKey = 'focus_locked_apps';
  static const _askedKey = 'focus_asked';
  static const _popupKey = 'focus_popup_confirmed';

  final TaskTimerService _timer;
  final FocusPlatform _platform;

  bool _attached = false;
  Set<FocusNeed>? _missing;
  bool _quiet = true;
  bool _lock = false;
  bool _asked = false;

  /// Xiaomi's switch cannot always be read back, so a visit counts.
  bool _popupConfirmed = false;
  Set<String> _apps = const {};

  /// The exams on screen and when their time is up.
  final Map<Object, DateTime> _exams = {};

  /// What the phone was last told; null before the first call, so a session
  /// left behind by a killed app is always cleaned up.
  String? _applied;

  /// Calls run in order, so a quick pause never overtakes its start.
  Future<void> _queue = Future<void>.value();

  /// Whether this phone can do focus mode at all.
  bool get available => _missing != null;

  bool get quiet => _quiet;
  bool get lock => _lock;
  Set<String> get lockedApps => _apps;

  bool get _quietAllowed => available && !_missing!.contains(FocusNeed.quiet);

  /// Notifications will really go silent on the next start.
  bool get quietReady => _quiet && _quietAllowed;

  /// What the app lock still needs, in the order to ask.
  List<FocusNeed> get lockNeeds => [
        for (final need in const [FocusNeed.usage, FocusNeed.overlay, FocusNeed.popup])
          if (_missing?.contains(need) ?? false)
            if (need != FocusNeed.popup || !_popupConfirmed) need,
      ];

  /// The picked apps will really be locked on the next start.
  bool get lockReady => available && _lock && _apps.isNotEmpty && lockNeeds.isEmpty;

  /// Silence is on by default but Android wants the student's permission:
  /// asked once, at the first start.
  bool get shouldAsk => available && _quiet && !_quietAllowed && !_asked;

  Future<void> attach() async {
    if (_attached) return;
    _attached = true;
    WidgetsBinding.instance.addObserver(this);
    try {
      final prefs = await SharedPreferences.getInstance();
      _quiet = prefs.getBool(_quietKey) ?? true;
      _lock = prefs.getBool(_lockKey) ?? false;
      _asked = prefs.getBool(_askedKey) ?? false;
      _popupConfirmed = prefs.getBool(_popupKey) ?? false;
      _apps = (prefs.getStringList(_appsKey) ?? const []).toSet();
    } catch (_) {}
    await refresh();
    if (_attached) _timer.addListener(_update);
  }

  @visibleForTesting
  void detach() {
    _attached = false;
    WidgetsBinding.instance.removeObserver(this);
    _timer.removeListener(_update);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the settings, where a permission may have changed.
    if (state == AppLifecycleState.resumed) unawaited(refresh());
  }

  /// Reads the permissions again.
  Future<void> refresh() async {
    _missing = await _platform.missing();
    notifyListeners();
    _update();
  }

  Future<void> setQuiet(bool value) => _save(() => _quiet = value, (p) => p.setBool(_quietKey, value));

  Future<void> setLock(bool value) => _save(() => _lock = value, (p) => p.setBool(_lockKey, value));

  Future<void> setLockedApps(Set<String> apps) =>
      _save(() => _apps = Set.unmodifiable(apps), (p) => p.setStringList(_appsKey, apps.toList()..sort()));

  Future<void> markAsked() => _save(() => _asked = true, (p) => p.setBool(_askedKey, true));

  Future<void> _save(VoidCallback change, Future<void> Function(SharedPreferences) write) async {
    change();
    notifyListeners();
    _update();
    try {
      await write(await SharedPreferences.getInstance());
    } catch (_) {}
  }

  Future<void> open(FocusNeed need) async {
    if (need == FocusNeed.popup) {
      await _save(() => _popupConfirmed = true, (p) => p.setBool(_popupKey, true));
    }
    await _platform.open(need);
  }

  Future<List<PhoneApp>> apps() => _platform.apps();

  void beginExam(Object exam, DateTime endsAt) {
    _exams[exam] = endsAt;
    _update();
  }

  void endExam(Object exam) {
    if (_exams.remove(exam) != null) _update();
  }

  /// Runs on every timer tick, so it only reaches the phone on a change.
  void _update() {
    if (!available) return;
    DateTime? until = _timer.isRunning ? _timer.endsAt : null;
    for (final end in _exams.values) {
      if (until == null || end.isAfter(until)) until = end;
    }
    final quiet = quietReady;
    final apps = lockReady ? _apps : const <String>{};
    if (until == null || (!quiet && apps.isEmpty)) {
      if (_applied == '') return;
      _applied = '';
      _run(_platform.stop);
      return;
    }
    final wanted = '$quiet ${until.millisecondsSinceEpoch} ${(apps.toList()..sort()).join(',')}';
    if (wanted == _applied) return;
    _applied = wanted;
    final end = until;
    _run(() => _platform.start(quiet: quiet, apps: apps, until: end));
  }

  void _run(Future<void> Function() action) {
    _queue = _queue.then((_) => action()).catchError((Object error) {
      debugPrint('FocusMode: $error');
    });
  }
}

class _ChannelFocusPlatform implements FocusPlatform {
  static const _channel = MethodChannel('app.ravi.saimo/focus');

  @override
  Future<Set<FocusNeed>?> missing() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final access = await _channel.invokeMapMethod<String, dynamic>('access');
      if (access == null) return null;
      return {
        for (final need in FocusNeed.values)
          if (access[need.name] == false) need,
      };
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> open(FocusNeed need) => _channel.invokeMethod<void>('openSetting', need.setting);

  @override
  Future<List<PhoneApp>> apps() async {
    final rows = await _channel.invokeListMethod<Map<dynamic, dynamic>>('apps') ?? const [];
    return [
      for (final row in rows)
        PhoneApp(
          id: row['id'] as String,
          name: row['name'] as String,
          distracting: row['distracting'] == true,
          icon: switch (row['icon']) { final Uint8List bytes when bytes.isNotEmpty => bytes, _ => null },
        ),
    ];
  }

  @override
  Future<void> start({required bool quiet, required Set<String> apps, required DateTime until}) =>
      _channel.invokeMethod<void>('start', {
        'quiet': quiet,
        'apps': apps.toList(),
        'until': until.millisecondsSinceEpoch,
      });

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');
}
