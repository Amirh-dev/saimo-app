import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:simo_learn/features/notes/notes_models.dart';
import 'package:simo_learn/features/notes/notes_repository.dart';
import 'package:simo_learn/features/notes/own_notes.dart';

/// The Leitner box summary (cards due today, compartments, streak), shared by
/// the home card and the notes tab. Refreshed on sign-in, on returning to the
/// app or a tab, and after every review.
class NotesStore extends ChangeNotifier {
  NotesStore._();

  static final NotesStore instance = NotesStore._();

  static const _freshFor = Duration(seconds: 30);

  NotesRepository? _repository;
  OwnNotesRepository? _own;
  ReviewBox _box = ReviewBox.empty;
  bool _loaded = false;
  DateTime? _checkedAt;
  Future<void>? _refreshing;
  int _session = 0;

  NotesRepository? get repository => _repository;

  /// The student's own notes.
  OwnNotesRepository? get own => _own;
  ReviewBox get box => _box;

  /// False until the first answer; the home card stays hidden meanwhile.
  bool get loaded => _loaded;

  void attach(NotesRepository repository, {OwnNotesRepository? own}) {
    _repository = repository;
    _own = own;
  }

  Future<void> refresh({bool force = false}) {
    final repository = _repository;
    if (repository == null) return Future.value();
    final checkedAt = _checkedAt;
    if (!force && checkedAt != null && DateTime.now().difference(checkedAt) < _freshFor) {
      return Future.value();
    }
    return _refreshing ??= _refresh(repository).whenComplete(() => _refreshing = null);
  }

  Future<void> _refresh(NotesRepository repository) async {
    final session = _session;
    try {
      final box = await repository.box();
      if (session != _session) return;
      _checkedAt = DateTime.now();
      _box = box;
      _loaded = true;
      notifyListeners();
    } catch (error) {
      // An older backend, or offline: keep what is shown.
      debugPrint('Review box lookup failed: $error');
    }
  }

  /// The box changed here (a card added, removed or reviewed).
  void changed() {
    _checkedAt = null;
    unawaited(refresh(force: true));
  }

  @visibleForTesting
  void set(ReviewBox box) {
    _box = box;
    _loaded = true;
    notifyListeners();
  }

  void clear() {
    _session++;
    _repository = null;
    _own = null;
    _box = ReviewBox.empty;
    _loaded = false;
    _checkedAt = null;
    notifyListeners();
  }
}
