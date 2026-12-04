import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';

/// Sends [AppAnalytics] calls to Google Analytics through Firebase.
class FirebaseAnalyticsBackend implements AnalyticsBackend {
  FirebaseAnalyticsBackend(this._analytics);

  final FirebaseAnalytics _analytics;

  /// Call once Firebase is initialized. Debug builds collect nothing unless
  /// run with `--dart-define=ANALYTICS_IN_DEBUG=true` (for DebugView), so
  /// development never mixes into the real numbers.
  static Future<FirebaseAnalyticsBackend> create() async {
    final analytics = FirebaseAnalytics.instance;
    const inDebug = bool.fromEnvironment('ANALYTICS_IN_DEBUG');
    await analytics.setAnalyticsCollectionEnabled(!kDebugMode || inDebug);
    return FirebaseAnalyticsBackend(analytics);
  }

  @override
  Future<void> logEvent(String name, Map<String, Object> parameters) =>
      _analytics.logEvent(name: name, parameters: parameters);

  @override
  Future<void> logScreenView(String screenName) => _analytics.logScreenView(
        screenName: screenName,
        screenClass: screenName,
      );

  @override
  Future<void> setUserId(String? id) => _analytics.setUserId(id: id);

  @override
  Future<void> setUserProperty(String name, String? value) =>
      _analytics.setUserProperty(name: name, value: value);
}
