import 'package:flutter/foundation.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_models.dart';
import 'package:simo_learn/presentation/screens/consultants/consultant_repository.dart';

/// The team review sent to this student, if any, shared by the header's
/// counselor button (red «!» until it is opened) and the counseling page
/// (the review card). Never cached on disk: a stale «!» is worse than a late
/// one.
class StudentAlertStore extends ChangeNotifier {
  StudentAlertStore._();

  static final StudentAlertStore instance = StudentAlertStore._();

  static const _freshFor = Duration(minutes: 5);

  StudentAlert? _alert;
  DateTime? _checkedAt;
  Future<void>? _refreshing;
  int _session = 0;

  StudentAlert? get alert => _alert;

  /// Sent but not opened yet: the header shows the red mark.
  bool get unseen => _alert != null && !_alert!.seen;

  Future<void> refresh(ConsultantRepository repository, {bool force = false}) {
    final checkedAt = _checkedAt;
    if (!force &&
        checkedAt != null &&
        DateTime.now().difference(checkedAt) < _freshFor) {
      return Future.value();
    }
    return _refreshing ??= _refresh(repository).whenComplete(() {
      _refreshing = null;
    });
  }

  Future<void> _refresh(ConsultantRepository repository) async {
    final session = _session;
    try {
      final alert = await repository.fetchMyStudentAlert();
      if (session != _session) return;
      _checkedAt = DateTime.now();
      if (_alert?.id != alert?.id || _alert?.seen != alert?.seen) {
        _alert = alert;
        notifyListeners();
      }
    } catch (error) {
      // An older server has no alerts; keep what we had.
      debugPrint('Student alert lookup failed: $error');
    }
  }

  /// The student opened the counseling page with the review on it.
  Future<void> markSeen(ConsultantRepository repository) async {
    final alert = _alert;
    if (alert == null || alert.seen) return;
    _alert = alert.asSeen();
    notifyListeners();
    try {
      await repository.markStudentAlertSeen(alert.id);
    } catch (error) {
      debugPrint('Student alert not marked seen: $error');
    }
  }

  /// Forgets the alert, as on logout.
  void clear() {
    _session++;
    _refreshing = null;
    _checkedAt = null;
    if (_alert != null) {
      _alert = null;
      notifyListeners();
    }
  }

  @visibleForTesting
  void debugSet(StudentAlert? alert) {
    _alert = alert;
    _checkedAt = DateTime.now();
    notifyListeners();
  }

  @visibleForTesting
  void debugReset() {
    _session++;
    _alert = null;
    _checkedAt = null;
    _refreshing = null;
  }
}
