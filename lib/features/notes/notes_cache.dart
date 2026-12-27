import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// The last answers of the notes API, kept on the phone: the shelf opens at
/// once, a note that hasn't changed opens without asking the server, and
/// everything already seen can still be read offline.
///
/// Entries are raw GraphQL data, so the models parse them as usual. Each one
/// remembers when it was fetched; [stale] marks one for refetching (something
/// changed here) but keeps it for offline use.
class NotesCache {
  NotesCache._();

  static final NotesCache instance = NotesCache._();

  static const _mainFile = 'notes_cache_v1.json';

  /// The whole box can be several MB: it has a file of its own, so keeping
  /// anything else doesn't write it again.
  static const _ownFiles = {'cards': 'notes_cards_v1.json'};

  static String _fileOf(String key) => _ownFiles[key] ?? _mainFile;

  final Map<String, ({Map<String, dynamic> data, DateTime? at})> _entries = {};
  Directory? _dir;
  Timer? _saveTimer;
  final Set<String> _changedFiles = {};
  Future<void>? _opening;

  /// Reads the saved entries from disk (once per sign-in). Tests and the web
  /// keep them in memory only.
  Future<void> open() => _noDisk ? Future.value() : _opening ??= _open();

  // The web has no files; widget tests have no disk plugin (the call would
  // never answer there).
  static final bool _noDisk = kIsWeb || Platform.environment.containsKey('FLUTTER_TEST');

  /// [open] with the files in [dir].
  @visibleForTesting
  Future<void> openIn(Directory dir) => _opening ??= _open(dir);

  Future<void> _open([Directory? given]) async {
    try {
      final dir = given ?? await getApplicationSupportDirectory();
      _dir = dir;
      for (final name in {_mainFile, ..._ownFiles.values}) {
        await _read(File('${dir.path}/$name'));
      }
    } catch (error) {
      // No disk here (tests): start empty.
      debugPrint('Notes cache not read: $error');
    }
  }

  Future<void> _read(File file) async {
    try {
      if (!await file.exists()) return;
      final decoded = await compute(jsonDecode, await file.readAsString());
      if (decoded is! Map<String, dynamic>) return;
      for (final e in decoded.entries) {
        final v = e.value;
        if (v is! Map<String, dynamic> || v['data'] is! Map<String, dynamic>) continue;
        // Something fetched again in this session wins over the disk copy.
        _entries.putIfAbsent(e.key, () => (data: v['data'] as Map<String, dynamic>, at: DateTime.tryParse(v['at'] as String? ?? '')));
      }
    } catch (error) {
      debugPrint('Notes cache file not read: $error');
    }
  }

  Map<String, dynamic>? get(String key) => _entries[key]?.data;

  /// Fetched less than [maxAge] ago, and not marked stale since.
  bool isFresh(String key, Duration maxAge) {
    final at = _entries[key]?.at;
    return at != null && DateTime.now().difference(at) < maxAge;
  }

  /// When [key] was fetched; null when it's missing or marked stale.
  DateTime? fetchedAt(String key) => _entries[key]?.at;

  /// [slow]: one of many coming in a row; they are written together.
  void put(String key, Map<String, dynamic> data, {bool slow = false}) {
    _entries[key] = (data: data, at: DateTime.now());
    _scheduleSave(key, slow: slow);
  }

  /// Changes what is kept of [key] the way the server just changed it, so it
  /// needn't be fetched again. Nothing happens when it isn't kept.
  void patch(String key, Map<String, dynamic> Function(Map<String, dynamic> data) change) {
    final e = _entries[key];
    if (e == null) return;
    _entries[key] = (data: change(e.data), at: e.at);
    _scheduleSave(key);
  }

  /// Refetch [key] next time; its data stays for offline reading.
  void stale(String key) {
    final e = _entries[key];
    if (e == null || e.at == null) return;
    _entries[key] = (data: e.data, at: null);
    _scheduleSave(key);
  }

  void remove(String key) {
    if (_entries.remove(key) != null) _scheduleSave(key);
  }

  void _scheduleSave(String key, {bool slow = false}) {
    if (_dir == null) return;
    _changedFiles.add(_fileOf(key));
    final waiting = _saveTimer?.isActive ?? false;
    if (slow && waiting) return;
    // A quick save already set isn't put off by a slow one, but by another
    // quick one (typing in a note).
    if (waiting) _saveTimer!.cancel();
    _saveTimer = Timer(slow ? const Duration(seconds: 5) : const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    final dir = _dir;
    if (dir == null) return;
    final names = {..._changedFiles};
    _changedFiles.clear();
    for (final name in names) {
      try {
        final json = {
          for (final e in _entries.entries)
            if (_fileOf(e.key) == name) e.key: {'data': e.value.data, 'at': e.value.at?.toIso8601String()},
        };
        final text = await compute(jsonEncode, json);
        // Signed out meanwhile.
        if (!identical(_dir, dir)) return;
        final tmp = File('${dir.path}/$name.tmp');
        await tmp.writeAsString(text, flush: true);
        await tmp.rename('${dir.path}/$name');
      } catch (error) {
        debugPrint('Notes cache not saved: $error');
      }
    }
  }

  /// Signing out: nothing of this account stays on the phone.
  Future<void> clear() async {
    _saveTimer?.cancel();
    _entries.clear();
    _opening = null;
    _changedFiles.clear();
    final dir = _dir;
    _dir = null;
    if (dir != null) {
      for (final name in {_mainFile, ..._ownFiles.values}) {
        try {
          final file = File('${dir.path}/$name');
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
  }

  @visibleForTesting
  void reset() {
    _saveTimer?.cancel();
    _entries.clear();
    _opening = null;
    _changedFiles.clear();
    _dir = null;
  }
}

/// The phone couldn't reach the server (no internet, lookup failed, timed out).
bool isOfflineError(Object error) {
  if (error is SocketException || error is http.ClientException || error is TimeoutException || error is HandshakeException) return true;
  final text = error.toString();
  return text.contains('Failed host lookup') || text.contains('Connection refused') || text.contains('Network is unreachable');
}
