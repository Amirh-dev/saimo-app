import 'dart:async';

import 'package:flutter/foundation.dart';

/// Where analytics calls end up. The app uses Firebase Analytics
/// (`firebase_analytics_backend.dart`); tests use a fake.
abstract class AnalyticsBackend {
  Future<void> logEvent(String name, Map<String, Object> parameters);
  Future<void> logScreenView(String screenName);
  Future<void> setUserId(String? id);
  Future<void> setUserProperty(String name, String? value);
}

/// Product analytics: what students do in the app, sent to Google Analytics.
///
/// Calls made before Firebase is ready (it starts after the first screen and
/// may never start on a blocked network) wait in a short queue, so nothing
/// early such as the login is lost. Every call is best-effort: a failure never
/// reaches the caller.
///
/// Privacy: send ids, counts, durations and fixed codes only. Never a phone
/// number, a name, a task title, a chat message or any other text a person
/// typed.
///
/// The event catalog lives in `analytics_events.dart`.
class AppAnalytics {
  AppAnalytics({this.maxQueued = 200});

  static AppAnalytics instance = AppAnalytics();

  /// Calls kept while no backend is attached; the oldest go first.
  final int maxQueued;

  AnalyticsBackend? _backend;
  bool _off = false;
  final List<Future<void> Function(AnalyticsBackend)> _queue = [];

  static final RegExp _name = RegExp(r'^[a-zA-Z][a-zA-Z0-9_]{0,39}$');
  static const _reservedPrefixes = ['firebase_', 'google_', 'ga_'];

  @visibleForTesting
  int get queued => _queue.length;

  /// Firebase is ready: send what waited and everything after.
  void attach(AnalyticsBackend backend) {
    if (_off) return;
    _backend = backend;
    final pending = List.of(_queue);
    _queue.clear();
    for (final call in pending) {
      _run(backend, call);
    }
  }

  /// Firebase will not start on this run (unsupported platform, or setup
  /// failed): drop the queue and ignore later calls.
  void disable() {
    _off = true;
    _backend = null;
    _queue.clear();
  }

  /// Logs [name] with [parameters]. Null values are dropped, booleans become
  /// 1 or 0, enums their name, and text is cut to 100 characters, as Google
  /// Analytics requires.
  void log(String name, [Map<String, Object?> parameters = const {}]) {
    if (!_validName(name)) {
      assert(false, 'Bad analytics event name: $name');
      return;
    }
    final clean = <String, Object>{};
    parameters.forEach((key, value) {
      if (value == null || !_validName(key) || clean.length >= 25) return;
      final v = _value(value);
      if (v != null) clean[key] = v;
    });
    _enqueue((backend) => backend.logEvent(name, clean));
  }

  /// One of the app's places (a tab or a full page), as a short ASCII key.
  void screen(String key) {
    if (!_validName(key)) return;
    _enqueue((backend) => backend.logScreenView(key));
  }

  /// The server's user id; null on sign-out. Ties a person's events together
  /// across devices and the web app without naming them.
  void setUser(String? id) {
    final value = id == null || id.isEmpty ? null : _clip(id, 256);
    _enqueue((backend) => backend.setUserId(value));
  }

  /// A trait used to split reports, such as `major`. Values are cut to 36
  /// characters; null clears it.
  void setProperty(String name, String? value) {
    if (!_validName(name) || name.length > 24) return;
    final clean = value == null || value.isEmpty ? null : _clip(value, 36);
    _enqueue((backend) => backend.setUserProperty(name, clean));
  }

  void _enqueue(Future<void> Function(AnalyticsBackend) call) {
    if (_off) return;
    final backend = _backend;
    if (backend != null) {
      _run(backend, call);
      return;
    }
    if (_queue.length >= maxQueued) _queue.removeAt(0);
    _queue.add(call);
  }

  void _run(AnalyticsBackend backend, Future<void> Function(AnalyticsBackend) call) {
    try {
      unawaited(call(backend).catchError((Object error) {
        if (kDebugMode) debugPrint('[Analytics] $error');
      }));
    } catch (error) {
      if (kDebugMode) debugPrint('[Analytics] $error');
    }
  }

  static bool _validName(String name) =>
      _name.hasMatch(name) &&
      !_reservedPrefixes.any((prefix) => name.startsWith(prefix));

  static Object? _value(Object value) {
    if (value is bool) return value ? 1 : 0;
    if (value is int || value is double) return value;
    if (value is num) return value.toDouble();
    if (value is Enum) return value.name;
    if (value is String) return _clip(value, 100);
    return null;
  }

  static String _clip(String value, int limit) =>
      value.length <= limit ? value : value.substring(0, limit);
}
