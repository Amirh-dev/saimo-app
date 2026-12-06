import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/premium/premium_repository.dart';

/// The premium status the whole app reads at once, so screens such as the
/// wardrobe show premium skins immediately instead of after a request.
///
/// Asked from the server once at app start ([start]) and again whenever a
/// screen calls [refresh]; the last answer is kept on the phone for the
/// next launch. Before any answer the switch counts as on (user, 7 Dec
/// 2026: it will hardly be turned off again) and the user as not premium.
class PremiumState extends ChangeNotifier {
  PremiumState._();

  static final instance = PremiumState._();

  static const _kEnabled = 'premium_state_enabled';
  static const _kActive = 'premium_state_active';

  Future<PremiumStatus> Function()? _load;
  Future<PremiumStatus?>? _inFlight;

  bool _enabled = true;
  bool _active = false;

  /// The admin's switch: premium is on sale.
  bool get enabled => _enabled;

  /// The user has premium (only while [enabled]).
  bool get active => _enabled && _active;

  /// Reads the saved answer, then asks the server in the background.
  Future<void> start(Future<PremiumStatus> Function() load) async {
    _load = load;
    try {
      final prefs = await SharedPreferences.getInstance();
      _set(prefs.getBool(_kEnabled) ?? true, prefs.getBool(_kActive) ?? false, save: false);
    } catch (_) {}
    unawaited(refresh());
  }

  /// Asks the server; keeps the last known values when it fails (offline,
  /// signed out, an old server). Returns the answer, or null on failure.
  Future<PremiumStatus?> refresh() {
    final load = _load;
    if (load == null) return Future.value(null);
    return _inFlight ??= () async {
      try {
        final status = await load().timeout(const Duration(seconds: 10));
        _set(status.enabled, status.active);
        return status;
      } catch (_) {
        return null;
      } finally {
        _inFlight = null;
      }
    }();
  }

  /// Signed out: the next account starts as not premium.
  void signedOut() => _set(_enabled, false);

  /// Signed in: this account's status.
  void signedIn() => unawaited(refresh());

  void _set(bool enabled, bool active, {bool save = true}) {
    final changed = enabled != _enabled || active != _active;
    _enabled = enabled;
    _active = active;
    if (changed) notifyListeners();
    if (save) {
      unawaited(SharedPreferences.getInstance().then((p) async {
        await p.setBool(_kEnabled, enabled);
        await p.setBool(_kActive, active);
      }).catchError((_) {}));
    }
  }

  @visibleForTesting
  void debugSet({bool enabled = true, bool active = false}) {
    _load = null;
    _enabled = enabled;
    _active = active;
  }
}
