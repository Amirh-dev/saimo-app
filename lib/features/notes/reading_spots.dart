import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the student stopped reading, kept on this phone: the note read last
/// (an orange dot on its binder and its row) and, for each own note, the
/// block that was at the top of the screen. The note opens there next time,
/// with the same dot beside that block.
class ReadingSpots {
  ReadingSpots._();

  static final instance = ReadingSpots._();

  static const _lastKey = 'notes.last_read';
  static const _spotPrefix = 'notes.spot.';

  /// The note read last (own or bought), or null.
  final lastNote = ValueNotifier<String?>(null);

  final Map<String, String> _spots = {};
  SharedPreferences? _prefs;
  Future<void>? _loading;

  /// Loads what was kept; safe to call often.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final p = _prefs = await SharedPreferences.getInstance();
      lastNote.value = p.getString(_lastKey);
      for (final k in p.getKeys()) {
        if (k.startsWith(_spotPrefix)) {
          final v = p.getString(k);
          if (v != null) _spots[k.substring(_spotPrefix.length)] = v;
        }
      }
    } catch (_) {
      // Without storage, nothing is remembered.
    }
  }

  /// [noteId] was just opened for reading.
  void opened(String noteId) {
    lastNote.value = noteId;
    _prefs?.setString(_lastKey, noteId);
  }

  /// The block the student stopped at in [noteId], or null.
  String? spot(String noteId) => _spots[noteId];

  /// [blockId] is at the top of the screen in [noteId]; null: back at the
  /// start, so nothing to remember.
  void setSpot(String noteId, String? blockId) {
    if (_spots[noteId] == blockId) return;
    if (blockId == null) {
      _spots.remove(noteId);
      _prefs?.remove('$_spotPrefix$noteId');
    } else {
      _spots[noteId] = blockId;
      _prefs?.setString('$_spotPrefix$noteId', blockId);
    }
  }

  @visibleForTesting
  void reset() {
    _spots.clear();
    lastNote.value = null;
    _loading = null;
    _prefs = null;
  }
}
