/// The study hall aquarium (server: hallAquarium). A fish grows in a bowl on
/// the desk: each day that reaches the goal grows it one day, each day that
/// does not shrinks it one day, down to an egg (a saved day covers one).
/// After its kind's days (a week for simple fish, more for prettier ones) it
/// moves to the aquarium and the user picks the next egg. Kinds open in
/// order, simplest first. They come from the server (hall_fish.json in
/// simo-backend), so new ones need no app release.
library;

import 'dart:math' as math;

class HallFishKind {
  const HallFishKind({required this.id, required this.name, required this.rarity, required this.svg, this.days = 7, this.unlocked = true});
  final String id;
  final String name;

  /// Days of growing before it moves to the aquarium.
  final int days;

  /// Whether it may be picked: the first kind, and each kind whose previous
  /// one was raised.
  final bool unlocked;

  /// common, rare or legendary.
  final String rarity;

  /// The grown fish facing left, a whole <svg>.
  final String svg;

  String get rarityLabel => switch (rarity) {
        'legendary' => 'افسانه‌ای',
        'rare' => 'نادر',
        _ => 'معمولی',
      };

  factory HallFishKind.fromJson(Map<String, dynamic> j) => HallFishKind(
        id: j['id'] as String,
        name: j['name'] as String,
        rarity: j['rarity'] as String? ?? 'common',
        svg: j['svg'] as String,
        days: (j['days'] as num?)?.toInt() ?? 7,
        unlocked: j['unlocked'] != false,
      );
}

/// A fish that finished its 30 days and lives in the aquarium.
class HallFishItem {
  const HallFishItem({required this.id, required this.kind, required this.name, required this.completedAt});
  final String id;
  final String kind;

  /// The name the user gave it, or ''.
  final String name;
  final DateTime completedAt;

  HallFishItem copyWith({String? name}) => HallFishItem(id: id, kind: kind, name: name ?? this.name, completedAt: completedAt);

  factory HallFishItem.fromJson(Map<String, dynamic> j) => HallFishItem(
        id: j['id'] as String,
        kind: j['kind'] as String,
        name: j['name'] as String? ?? '',
        completedAt: DateTime.parse(j['completedAt'] as String).toLocal(),
      );
}

/// How a fish looks on a day of its growing, and what that is called. The
/// stages spread over the kind's days: for a 7-day fish an egg on day 0, fry
/// from day 1, small from 2, young from 4 and grown from 6.
enum HallFishStage {
  egg('تخم', 0),
  fry('بچه‌ماهی', 0),
  small('کوچولو', .23),
  young('نوجوون', .5),
  grown('بزرگ', .83);

  const HallFishStage(this.label, this._share);
  final String label;
  final double _share;

  /// The first day of this stage for a fish that grows in [days] days.
  int from(int days) => switch (this) {
        HallFishStage.egg => 0,
        HallFishStage.fry => 1,
        HallFishStage.small => math.max(2, (days * _share).round()),
        HallFishStage.young => math.max(HallFishStage.small.from(days) + 1, (days * _share).round()),
        HallFishStage.grown => math.min(days, math.max(HallFishStage.young.from(days) + 1, (days * _share).round())),
      };

  static HallFishStage of(int day, int days) => values.lastWhere((s) => day >= s.from(days));

  HallFishStage? get next => index + 1 < values.length ? values[index + 1] : null;

  /// The fish's size against a grown one.
  double get scale => const [.3, .36, .54, .76, 1.0][index];

  /// Young fish are paler; the real colours come at [grown].
  double get saturation => const [1.0, .45, .6, .8, 1.0][index];
}

class HallAquarium {
  const HallAquarium({
    required this.kinds,
    required this.current,
    required this.day,
    required this.fedToday,
    required this.goalSeconds,
    required this.todaySeconds,
    required this.reserve,
    required this.lastChange,
    required this.countedUntil,
    required this.fish,
  });

  final List<HallFishKind> kinds;

  /// The kind growing in the bowl; null while the user picks the next egg.
  final String? current;

  /// Days grown before today.
  final int day;
  final bool fedToday;
  final int goalSeconds;
  final int todaySeconds;

  /// Saved meals; each covers a day without study.
  final int reserve;

  /// Days grown (+) or shrunk (-) by the last count of finished days.
  final int lastChange;

  /// Tells whether [lastChange] is news.
  final DateTime countedUntil;

  /// The aquarium, oldest first.
  final List<HallFishItem> fish;

  /// How long the bowl's fish grows.
  int get growDays => currentKind?.days ?? 7;

  /// The day the bowl shows: today counts once it reached the goal.
  int get shownDay => current == null ? 0 : math.min(growDays, day + (fedToday ? 1 : 0));

  HallFishStage get stage => HallFishStage.of(shownDay, growDays);

  HallFishKind? kind(String? id) {
    for (final k in kinds) {
      if (k.id == id) return k;
    }
    return null;
  }

  HallFishKind? get currentKind => kind(current);

  /// The fish that just finished, while the next egg is not picked.
  HallFishItem? get justFinished => current == null && fish.isNotEmpty ? fish.last : null;

  Set<String> get ownedKinds => {for (final f in fish) f.kind};

  HallAquarium withFishName(String id, String name) => HallAquarium(
        kinds: kinds, current: current, day: day, fedToday: fedToday, goalSeconds: goalSeconds, todaySeconds: todaySeconds,
        reserve: reserve, lastChange: lastChange, countedUntil: countedUntil,
        fish: [for (final f in fish) f.id == id ? f.copyWith(name: name) : f],
      );

  factory HallAquarium.fromJson(Map<String, dynamic> j) => HallAquarium(
        kinds: [for (final k in (j['kinds'] as List? ?? const [])) HallFishKind.fromJson(k as Map<String, dynamic>)],
        current: j['current'] as String?,
        day: (j['day'] as num?)?.toInt() ?? 0,
        fedToday: j['fedToday'] == true,
        goalSeconds: (j['goalSeconds'] as num?)?.toInt() ?? 7200,
        todaySeconds: (j['todaySeconds'] as num?)?.toInt() ?? 0,
        reserve: (j['reserve'] as num?)?.toInt() ?? 0,
        lastChange: (j['lastChange'] as num?)?.toInt() ?? 0,
        countedUntil: DateTime.tryParse(j['countedUntil'] as String? ?? '')?.toLocal() ?? DateTime(2000),
        fish: [for (final f in (j['fish'] as List? ?? const [])) HallFishItem.fromJson(f as Map<String, dynamic>)],
      );
}

/// The tank grows with the collection: (level, fish needed for the next one).
({int level, int? nextAt}) hallTankLevel(int fish) {
  const steps = [3, 6, 10, 15];
  for (var i = 0; i < steps.length; i++) {
    if (fish < steps[i]) return (level: i + 1, nextAt: steps[i]);
  }
  return (level: steps.length + 1, nextAt: null);
}

/// Eggs, for a fish on day 0.
const hallFishEggSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-20 -20 40 40">'
    '<circle cx="-7" cy="2" r="5" fill="#FFE9B8" stroke="#F2C27A" stroke-width="1.2"/><circle cx="-8" cy="1" r="1.4" fill="#E39B4A"/>'
    '<circle cx="2" cy="-4" r="5" fill="#FFE9B8" stroke="#F2C27A" stroke-width="1.2"/><circle cx="1" cy="-5" r="1.4" fill="#E39B4A"/>'
    '<circle cx="8" cy="5" r="5" fill="#FFE9B8" stroke="#F2C27A" stroke-width="1.2"/><circle cx="7" cy="4" r="1.4" fill="#E39B4A"/>'
    '<circle cx="-1" cy="9" r="4.4" fill="#FFE9B8" stroke="#F2C27A" stroke-width="1.2"/><circle cx="-2" cy="8" r="1.2" fill="#E39B4A"/>'
    '</svg>';
