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

  static const _fileName = 'notes_cache_v1.json';

  final Map<String, ({Map<String, dynamic> data, DateTime? at})> _entries = {};
  File? _file;
  Timer? _saveTimer;
  Future<void>? _opening;

  /// Reads the saved entries from disk (once per sign-in). Tests and the web
  /// keep them in memory only.
  Future<void> open() => _noDisk ? Future.value() : _opening ??= _open();

  // The web has no files; widget tests have no disk plugin (the call would
  // never answer there).
  static final bool _noDisk = kIsWeb || Platform.environment.containsKey('FLUTTER_TEST');

  Future<void> _open() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = File('${dir.path}/$_fileName');
      _file = file;
      if (!await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return;
      for (final e in decoded.entries) {
        final v = e.value;
        if (v is! Map<String, dynamic> || v['data'] is! Map<String, dynamic>) continue;
        // Something fetched again in this session wins over the disk copy.
        _entries.putIfAbsent(e.key, () => (data: v['data'] as Map<String, dynamic>, at: DateTime.tryParse(v['at'] as String? ?? '')));
      }
    } catch (error) {
      // No disk here (tests) or a broken file: start empty.
      debugPrint('Notes cache not read: $error');
    }
  }

  Map<String, dynamic>? get(String key) => _entries[key]?.data;

  /// Fetched less than [maxAge] ago, and not marked stale since.
  bool isFresh(String key, Duration maxAge) {
    final at = _entries[key]?.at;
    return at != null && DateTime.now().difference(at) < maxAge;
  }

  void put(String key, Map<String, dynamic> data) {
    _entries[key] = (data: data, at: DateTime.now());
    _scheduleSave();
  }

  /// Refetch [key] next time; its data stays for offline reading.
  void stale(String key) {
    final e = _entries[key];
    if (e == null || e.at == null) return;
    _entries[key] = (data: e.data, at: null);
    _scheduleSave();
  }

  void remove(String key) {
    if (_entries.remove(key) != null) _scheduleSave();
  }

  void _scheduleSave() {
    if (_file == null) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _save);
  }

  Future<void> _save() async {
    final file = _file;
    if (file == null) return;
    try {
      final json = {
        for (final e in _entries.entries) e.key: {'data': e.value.data, 'at': e.value.at?.toIso8601String()},
      };
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(json), flush: true);
      await tmp.rename(file.path);
    } catch (error) {
      debugPrint('Notes cache not saved: $error');
    }
  }

  /// Signing out: nothing of this account stays on the phone.
  Future<void> clear() async {
    _saveTimer?.cancel();
    _entries.clear();
    _opening = null;
    final file = _file;
    _file = null;
    if (file != null) {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  @visibleForTesting
  void reset() {
    _saveTimer?.cancel();
    _entries.clear();
    _opening = null;
    _file = null;
  }
}

/// The phone couldn't reach the server (no internet, lookup failed, timed out).
bool isOfflineError(Object error) {
  if (error is SocketException || error is http.ClientException || error is TimeoutException || error is HandshakeException) return true;
  final text = error.toString();
  return text.contains('Failed host lookup') || text.contains('Connection refused') || text.contains('Network is unreachable');
}
