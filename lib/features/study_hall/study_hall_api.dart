import 'dart:convert';
import 'dart:math' as math;

import 'package:simo_learn/data/analytics/analytics_events.dart';
import 'package:simo_learn/data/analytics/app_analytics.dart';
import 'package:simo_learn/data/graphql/graphql_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simo_learn/features/study_hall/hall_aquarium.dart';
import 'package:simo_learn/features/study_hall/hall_avatar.dart';
import 'package:simo_learn/features/study_hall/hall_mochi.dart';

/// The three buildings are the profile's `studyTime`. The value names are
/// old (installed builds send them); since Nov 2026 they mean under 4 hours,
/// 4 to 8 and 8 to 14. On screen they are silver, gold and diamond, with the
/// hour range in small type next to the name.
enum HallBuilding {
  under4('UNDER_4_HOURS', 'نقره', 'زیر ۴ ساعت', 0xFFC9CED8),
  middle('BETWEEN_4_AND_7', 'طلا', '۴ تا ۸ ساعت', 0xFFE9B949),
  top('OVER_7_HOURS', 'الماس', '۸ تا ۱۴ ساعت', 0xFF8FD3F4);

  const HallBuilding(this.apiValue, this.name, this.range, this.color);
  final String apiValue;

  /// «نقره», «طلا», «الماس».
  final String name;

  /// The daily study range, shown small next to the name.
  final String range;
  final int color;

  /// «ساختمان طلا».
  String get title => 'ساختمان $name';

  /// Older call sites: the name, for sentences like «ساختمون طلا».
  String get label => name;

  static HallBuilding fromApi(Object? value) =>
      values.firstWhere((b) => b.apiValue == value, orElse: () => middle);

  HallBuilding? get next => index + 1 < values.length ? values[index + 1] : null;
}

/// One floor: a band of today's study. Nobody is ranked inside it.
class HallFloor {
  const HallFloor({
    required this.index,
    required this.isRoof,
    required this.fromMinutes,
    required this.toMinutes,
    required this.people,
    required this.studyingNow,
    this.seconds = const [],
    this.totalSeconds = 0,
    this.observatory = false,
  });

  /// The roof of the last building (and of the shared one): from 8 h on,
  /// everybody sits there together, unranked, while timers keep counting.
  final bool observatory;

  /// Today's study of everybody on this floor added up.
  final int totalSeconds;

  /// Today's study of up to 10 people here (you left out), those studying
  /// now first. No names: the windows show them.
  final List<int> seconds;

  final int index;
  final bool isRoof;
  final int fromMinutes;

  /// Null on the roof.
  final int? toMinutes;
  final int people;
  final int studyingNow;

  factory HallFloor.fromJson(Map<String, dynamic> json) => HallFloor(
        index: (json['index'] as num).toInt(),
        isRoof: json['isRoof'] == true,
        fromMinutes: (json['fromMinutes'] as num).toInt(),
        toMinutes: (json['toMinutes'] as num?)?.toInt(),
        people: (json['people'] as num?)?.toInt() ?? 0,
        studyingNow: (json['studyingNow'] as num?)?.toInt() ?? 0,
        seconds: [for (final v in (json['seconds'] as List? ?? const [])) (v as num).toInt()],
        totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 0,
      );

  bool get isGround => index == 0 && !isRoof;

  HallFloor asObservatory() => HallFloor(
        index: index,
        isRoof: isRoof,
        fromMinutes: fromMinutes,
        toMinutes: toMinutes,
        people: people,
        studyingNow: studyingNow,
        seconds: seconds,
        totalSeconds: totalSeconds,
        observatory: true,
      );

  bool contains(int minutes) =>
      minutes >= fromMinutes && (toMinutes == null || minutes < toMinutes!);
}

/// Someone on your floor today (first name only).
class HallNeighbor {
  const HallNeighbor({required this.userId, required this.name, required this.avatar, required this.todaySeconds, required this.studyingNow});

  final String userId;
  final String name;

  /// Null until they made a character; the window then shows the default.
  final HallAvatar? avatar;
  final int todaySeconds;
  final bool studyingNow;

  factory HallNeighbor.fromJson(Map<String, dynamic> j) => HallNeighbor(
        userId: j['userID'] as String,
        name: (j['name'] as String?) ?? '',
        // Somebody without a character still gets a look of their own.
        avatar: hallAvatarFromString(j['avatar'] as String?) ?? HallAvatar.seeded(j['userID'] as String),
        todaySeconds: (j['todaySeconds'] as num?)?.toInt() ?? 0,
        studyingNow: j['studyingNow'] == true,
      );
}

/// What a person's card adds to today: the week, all study and the aquarium.
class HallProfile {
  const HallProfile({required this.sessionSeconds, required this.weekDays, required this.totalSeconds, required this.fishCount, this.lastFish});

  /// The running timer's current session; 0 while resting.
  final int sessionSeconds;

  /// Study of the last 7 hall days, oldest first, today last.
  final List<int> weekDays;
  final int totalSeconds;
  final int fishCount;

  /// The kind name of the latest raised fish.
  final String? lastFish;

  int get weekSeconds => weekDays.fold(0, (a, d) => a + d);

  factory HallProfile.fromJson(Map<String, dynamic> j) => HallProfile(
        sessionSeconds: (j['sessionSeconds'] as num?)?.toInt() ?? 0,
        weekDays: [for (final d in (j['weekDays'] as List? ?? const [])) (d as num).toInt()],
        totalSeconds: (j['totalSeconds'] as num?)?.toInt() ?? 0,
        fishCount: (j['fishCount'] as num?)?.toInt() ?? 0,
        lastFish: j['lastFish'] as String?,
      );
}

HallAvatar? hallAvatarFromString(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  try {
    return HallAvatar.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
}

class StudyHall {
  const StudyHall({
    required this.building,
    required this.dayStartedAt,
    required this.dayEndsAt,
    required this.todaySeconds,
    required this.yesterdaySeconds,
    required this.studyingNow,
    required this.capSeconds,
    required this.floors,
    required this.buildingPeople,
    this.studyingNowTotal = 0,
    this.neighbors = const [],
    this.myAvatar,
    this.bestDaySeconds = 0,
    this.recentDays = const [],
    this.totalSeconds = 0,
    this.together = false,
    this.todayPeople = 0,
    this.todayTotalSeconds = 0,
    this.fullDays = 0,
  });

  /// Days (today included) with at least 8 h: nights at the observatory.
  /// 0 from a backend before Dec 2026.
  final int fullDays;

  /// One shared building for everyone while the hall is quiet: [floors] and
  /// [neighbors] then count every building. [building] stays your profile's
  /// (the plant still goes by it).
  final bool together;

  /// People in this building (everyone when [together]) who studied today,
  /// you included.
  final int todayPeople;

  /// Their study today added up.
  final int todayTotalSeconds;

  /// Below this many, «studying right now» is too thin to show; the day's
  /// totals stand in for it.
  static const liveShownFrom = 5;

  /// All study since joining (each day capped); unlocks wardrobe items.
  final int totalSeconds;

  /// Most study in one day over the last year; unlocks character items.
  final int bestDaySeconds;

  /// Study for each of the 30 days before today, oldest first.
  final List<int> recentDays;

  /// People with a timer running now, in every building.
  final int studyingNowTotal;

  /// Up to nine others on your floor, never ranked.
  final List<HallNeighbor> neighbors;

  /// Your character as saved on the server.
  final HallAvatar? myAvatar;

  final HallBuilding building;
  final DateTime dayStartedAt;
  final DateTime dayEndsAt;
  final int todaySeconds;
  final int yesterdaySeconds;
  final bool studyingNow;
  final int capSeconds;

  /// Ground floor first; the roof, when the building has one, is last.
  final List<HallFloor> floors;
  final Map<HallBuilding, int> buildingPeople;

  bool get hasRoof => floors.isNotEmpty && floors.last.isRoof;

  /// The roof is the observatory (no next building to offer).
  bool get observatory => hasRoof && floors.last.observatory;

  /// The building's name on screen.
  String get title => together ? 'سالن مطالعهٔ سایمو' : building.title;

  /// Who is in it: everyone, or your building's hours.
  String get scope => together ? 'همه با هم' : '${building.range} در روز';

  /// People with a timer running now in this building.
  int get studyingHere => floors.fold<int>(0, (a, f) => a + f.studyingNow);

  /// The line about today's crowd: right now when that is lively, else the
  /// day so far (every number real). [live] is whether it is the live one.
  ({String text, String extra, bool live}) get crowd {
    if (studyingHere >= liveShownFrom) {
      return (text: '$studyingHere نفر الان دارن می‌خونن', extra: todayPeople > studyingHere ? 'امروز $todayPeople نفر' : '', live: true);
    }
    final h = todayTotalSeconds ~/ 3600;
    final extra = h >= 1 ? '$h ساعت روی هم' : '';
    if (todayPeople <= 1) return (text: 'اولین نفر امروزی', extra: extra, live: false);
    return (text: 'امروز $todayPeople نفر اینجا خوندن', extra: extra, live: false);
  }

  /// The card's first number: studying now when that is lively, else
  /// today's people so far. [live] is whether it is the live one.
  ({String value, String label, bool live}) get crowdCount => studyingHere >= liveShownFrom
      ? (value: '$studyingHere نفر', label: 'الان دارن می‌خونن', live: true)
      : (value: '${math.max(1, todayPeople)} نفر', label: todayPeople <= 1 ? 'تا الان امروز خوندن' : 'امروز اینجا خوندن', live: false);

  /// Everyone's study here today together as h:mm; null before a minute.
  String? get togetherClock => todayTotalSeconds < 60 ? null : '${todayTotalSeconds ~/ 3600}:${(todayTotalSeconds % 3600 ~/ 60).toString().padLeft(2, '0')}';

  /// Where [seconds] of study puts you in this building. The last band of
  /// the top building ends at the cap and stays the top floor past it.
  int floorFor(int seconds) {
    final minutes = seconds.clamp(0, capSeconds) ~/ 60;
    for (var i = floors.length - 1; i >= 0; i--) {
      if (minutes >= floors[i].fromMinutes) return i;
    }
    return 0;
  }

  factory StudyHall.fromJson(Map<String, dynamic> json) {
    final building = HallBuilding.fromApi(json['building']);
    final together = json['together'] == true;
    final floors = [
      for (final f in (json['floors'] as List? ?? const [])) HallFloor.fromJson(f as Map<String, dynamic>),
    ];
    // The last building's roof, and the shared building's, is the observatory.
    if (floors.isNotEmpty && floors.last.isRoof && (together || building.next == null)) {
      floors.last = floors.last.asObservatory();
    }
    return StudyHall._fromJson(json, building, together, floors);
  }

  factory StudyHall._fromJson(Map<String, dynamic> json, HallBuilding building, bool together, List<HallFloor> floors) => StudyHall(
        building: building,
        dayStartedAt: DateTime.parse(json['dayStartedAt'] as String).toLocal(),
        dayEndsAt: DateTime.parse(json['dayEndsAt'] as String).toLocal(),
        todaySeconds: (json['todaySeconds'] as num?)?.toInt() ?? 0,
        yesterdaySeconds: (json['yesterdaySeconds'] as num?)?.toInt() ?? 0,
        studyingNow: json['studyingNow'] == true,
        capSeconds: (json['capSeconds'] as num?)?.toInt() ?? 14 * 3600,
        floors: floors,
        studyingNowTotal: (json['studyingNowTotal'] as num?)?.toInt() ?? 0,
        neighbors: [
          for (final n in (json['neighbors'] as List? ?? const [])) HallNeighbor.fromJson(n as Map<String, dynamic>),
        ],
        myAvatar: hallAvatarFromString(json['myAvatar'] as String?),
        bestDaySeconds: (json['bestDaySeconds'] as num?)?.toInt() ?? 0,
        totalSeconds: (json['totalSeconds'] as num?)?.toInt() ?? 0,
        together: together,
        fullDays: (json['fullDays'] as num?)?.toInt() ?? 0,
        todayPeople: (json['todayPeople'] as num?)?.toInt() ?? 0,
        todayTotalSeconds: (json['todayTotalSeconds'] as num?)?.toInt() ?? 0,
        recentDays: [for (final d in (json['recentDays'] as List? ?? const [])) (d as num).toInt()],
        buildingPeople: {
          for (final b in (json['buildings'] as List? ?? const []))
            HallBuilding.fromApi((b as Map<String, dynamic>)['studyTime']):
                (b['people'] as num?)?.toInt() ?? 0,
        },
      );
}

typedef HallRequest = Future<Map<String, dynamic>> Function({
  required String query,
  Map<String, dynamic> variables,
  bool requiresAuth,
});

/// rawRequest because lib/graphql/schema.graphql is stale.
class StudyHallRepository {
  StudyHallRepository(GraphQLRepository graphql) : _request = graphql.rawRequest;
  StudyHallRepository.withRequest(this._request);

  final HallRequest _request;

  static const _query = r'''
query StudyHall {
  studyHall(allowTogether: true) {
    building dayStartedAt dayEndsAt todaySeconds yesterdaySeconds studyingNow capSeconds
    floors { index isRoof fromMinutes toMinutes people studyingNow seconds totalSeconds }
    buildings { studyTime people }
    studyingNowTotal myAvatar bestDaySeconds recentDays totalSeconds together todayPeople todayTotalSeconds
    neighbors { userID name avatar todaySeconds studyingNow }
    fullDays
  }
}
''';

  /// The same, for a backend from before fullDays (Dec 2026).
  static final _queryOld = _query.replaceFirst(RegExp(r'\s*fullDays'), '');

  static const _floor = r'''
query StudyHallFloor($floor: Int!, $offset: Int) {
  studyHallFloor(floor: $floor, allowTogether: true, offset: $offset) { userID name avatar todaySeconds studyingNow }
}
''';

  static const _profile = r'''
query StudyHallProfile($userID: ID) {
  studyHallProfile(userID: $userID, allowTogether: true) { sessionSeconds weekDays totalSeconds fishCount lastFish }
}
''';

  /// The most people one [floorPeople] page holds.
  static const floorPage = 60;

  static const _saveAvatar = r'''
mutation SetHallAvatar($avatar: String!) {
  setHallAvatar(avatar: $avatar)
}
''';

  static const _wardrobe = r'''
query HallWardrobe {
  hallWardrobe(premiumItems: true) { version items { slot id name hours wear face top phones premium back color big coversArms } }
}
''';

  /// Asked first: the list is large and seldom changes.
  static const _wardrobeVersion = r'''
query HallWardrobeVersion {
  hallWardrobe(premiumItems: true) { version }
}
''';

  static const _wardrobeKey = 'hall_wardrobe';

  /// Marks a copy saved as the server sent it. Copies without it were saved
  /// after parsing, so a build that did not know a slot (skins before
  /// 1.0.53) dropped those items, under the server's own version; such a
  /// copy is not trusted. Format 2 (before 1.0.72) lacks the premium hair,
  /// hats… and the companions: this build's own first batch is fuller.
  static const _wardrobeFormat = 3;
  static bool _wardrobeTried = false;

  /// Puts the server's wardrobe in use: the copy kept from last time at once,
  /// then the server's list, asked for once per app run. Offline, or on a
  /// backend without the list, the last copy or the first batch stays.
  Future<void> refreshWardrobe() async {
    if (_wardrobeTried) return;
    _wardrobeTried = true;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
      final kept = prefs.getString(_wardrobeKey);
      if (kept != null && hallCatalog.version == 'bundled') {
        final j = jsonDecode(kept) as Map<String, dynamic>;
        if (j['format'] == _wardrobeFormat) {
          hallCatalog = HallCatalog.parse(j['version'] as String, j['items'] as List);
        } else {
          await prefs.remove(_wardrobeKey);
        }
      }
    } catch (_) {}
    try {
      final now = (await _request(query: _wardrobeVersion))['hallWardrobe'] as Map<String, dynamic>;
      if (now['version'] == hallCatalog.version) return;
      final w = (await _request(query: _wardrobe))['hallWardrobe'] as Map<String, dynamic>;
      final items = w['items'] as List;
      final fresh = HallCatalog.parse(w['version'] as String, items);
      if (fresh.version == hallCatalog.version) return;
      hallCatalog = fresh;
      // The server's items as they came: a later build may know slots this
      // one skips.
      await prefs?.setString(
        _wardrobeKey,
        jsonEncode({'format': _wardrobeFormat, 'version': fresh.version, 'items': items}),
      );
    } catch (_) {}
  }

  /// Lets the next [refreshWardrobe] ask the server again (tests).
  static void resetWardrobe() {
    _wardrobeTried = false;
    hallCatalog = null;
  }

  /// The last answer, so the building opens at once and refreshes after.
  static StudyHall? cached;
  static DateTime? cachedAt;

  static const _move = r'''
mutation MoveStudyHallBuilding($input: UpdateProfileInput!) {
  updateProfile(input: $input) { id studyTime }
}
''';

  Future<StudyHall> load() async {
    // The wardrobe first: characters are read against it.
    final wardrobe = refreshWardrobe();
    Map<String, dynamic> data;
    try {
      data = await _request(query: _query);
    } catch (e) {
      if (!e.toString().contains('fullDays')) rethrow;
      data = await _request(query: _queryOld);
    }
    await wardrobe;
    final hall = StudyHall.fromJson(data['studyHall'] as Map<String, dynamic>);
    cached = hall;
    cachedAt = DateTime.now();
    return hall;
  }

  /// A page of the people on one floor of your building today (you left out),
  /// from [offset].
  Future<List<HallNeighbor>> floorPeople(int floor, {int offset = 0}) async {
    final data = await _request(query: _floor, variables: {'floor': floor, 'offset': offset});
    return [
      for (final n in (data['studyHallFloor'] as List? ?? const [])) HallNeighbor.fromJson(n as Map<String, dynamic>),
    ];
  }

  /// The card of someone in the hall; your own without [userId].
  Future<HallProfile> profile(String? userId) async {
    final data = await _request(query: _profile, variables: {'userID': userId});
    return HallProfile.fromJson(data['studyHallProfile'] as Map<String, dynamic>);
  }

  Future<void> saveAvatar(HallAvatar avatar) async {
    await _request(query: _saveAvatar, variables: {'avatar': jsonEncode(avatar.toJson())});
    AppAnalytics.instance.hallAvatarSaved();
  }

  static const _aquariumFields = r'''
    kinds { id name rarity days unlocked svg } current day fedToday goalSeconds todaySeconds reserve lastChange countedUntil
    fish { id kind name completedAt }''';

  /// The fishbowl and the aquarium; the server counts the days since the
  /// last visit first.
  Future<HallAquarium> loadAquarium() async {
    final data = await _request(query: 'query HallAquarium { hallAquarium { $_aquariumFields } }');
    return aquariumCache = HallAquarium.fromJson(data['hallAquarium'] as Map<String, dynamic>);
  }

  /// Starts an egg of [kind] once the last fish finished.
  Future<HallAquarium> pickFish(String kind) async {
    final data = await _request(
      query: 'mutation PickHallFish(\$kind: String!) { pickHallFish(kind: \$kind) { $_aquariumFields } }',
      variables: {'kind': kind},
    );
    AppAnalytics.instance.aquariumFishPicked(kind);
    return aquariumCache = HallAquarium.fromJson(data['pickHallFish'] as Map<String, dynamic>);
  }

  /// Names one of your fish ('' removes the name).
  Future<void> nameFish(String id, String name) async {
    await _request(
      query: r'mutation NameHallFish($id: ID!, $name: String!) { nameHallFish(id: $id, name: $name) { id name } }',
      variables: {'id': id, 'name': name},
    );
  }

  /// The last aquarium answer, so screens open at once.
  static HallAquarium? aquariumCache;

  /// Moving building is the same as changing the profile's study time.
  Future<void> move(HallBuilding to) async {
    await _request(query: _move, variables: {
      'input': {'studyTime': to.apiValue},
    });
    AppAnalytics.instance
      ..hallBuildingMoved()
      ..studentTraits(studyTime: to.apiValue);
  }
}
