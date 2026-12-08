import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart' show GraphQLRawException;
import 'package:simo_learn/features/study_hall/hall_avatar.dart';

/// The user's character. The server holds the real one, so every phone shows
/// the same character; the phone keeps a copy to draw at once (the home desk
/// on launch) and to hold a change made offline until it is sent.
class HallAvatarStore extends ChangeNotifier {
  HallAvatarStore._();
  static final HallAvatarStore instance = HallAvatarStore._();

  static const _key = 'hall_avatar_v1';

  /// Set while a change made on this phone has not reached the server.
  static const _unsentKey = 'hall_avatar_unsent';

  HallAvatar _avatar = HallAvatar.fallback;
  bool _loaded = false;
  bool _custom = false;
  bool _unsent = false;
  Future<void>? _loading;

  HallAvatar get avatar => _avatar;

  /// False until the user has a character of their own (here or on the
  /// server).
  bool get isCustom => _custom;

  /// A change made here is still waiting to be sent.
  bool get hasUnsent => _unsent;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;
    try {
      _avatar = HallAvatar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      _custom = true;
      // Builds before 1.0.56 kept no such mark: an old copy counts as sent,
      // so the server's character wins.
      _unsent = prefs.getBool(_unsentKey) ?? false;
      notifyListeners();
    } catch (_) {
      // A broken entry falls back to the default character.
    }
  }

  /// A change made on this phone: shown at once, sent by the caller, and
  /// marked unsent until [markSent].
  Future<void> save(HallAvatar avatar) => _put(avatar, unsent: true);

  /// The server took the change.
  Future<void> markSent() async {
    if (!_unsent) return;
    _unsent = false;
    await (await SharedPreferences.getInstance()).setBool(_unsentKey, false);
  }

  Future<void> _put(HallAvatar avatar, {required bool unsent}) async {
    await load();
    _avatar = avatar;
    _custom = true;
    _unsent = unsent;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(avatar.toJson()));
    await prefs.setBool(_unsentKey, unsent);
  }

  /// Brings this phone in line with the server's character [server]:
  /// a change still unsent here is sent first ([upload]); otherwise the
  /// server's character is the one shown. If the server refuses the change
  /// (a premium skin without premium) its own character is taken instead.
  Future<void> syncWith(HallAvatar? server, Future<void> Function(HallAvatar) upload) async {
    await load();
    if (_custom && (_unsent || server == null)) {
      try {
        await upload(_avatar);
        await markSent();
        return;
      } on GraphQLRawException {
        // Refused: fall through to the server's character.
      } catch (_) {
        return; // Offline: try again next time.
      }
    }
    if (server == null) return;
    if (_custom && jsonEncode(server.toJson()) == jsonEncode(_avatar.toJson())) {
      await markSent();
      return;
    }
    await _put(server, unsent: false);
  }

  bool _syncStarted = false;

  /// Once per app run (and again after signing in): fetches the server's
  /// character with [fetch] and syncs with it, so the home desk shows the
  /// same character as every other phone before the desk is ever opened.
  Future<void> syncOnce(Future<HallAvatar?> Function() fetch, Future<void> Function(HallAvatar) upload) async {
    if (_syncStarted) return;
    _syncStarted = true;
    await load();
    final HallAvatar? server;
    try {
      server = await fetch();
    } catch (_) {
      _syncStarted = false; // Offline or signed out: ask again next time.
      return;
    }
    await syncWith(server, upload);
  }

  /// Signed out: the next account on this phone starts from its own
  /// character, not this one.
  Future<void> signedOut() async {
    reset();
    _loaded = true;
    _loading = Future.value();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
    await prefs.remove(_unsentKey);
  }

  @visibleForTesting
  void reset() {
    _syncStarted = false;
    _avatar = HallAvatar.fallback;
    _loaded = false;
    _loading = null;
    _custom = false;
    _unsent = false;
  }
}
