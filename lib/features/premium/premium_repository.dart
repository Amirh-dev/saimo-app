import 'package:simo_learn/data/graphql/graphql_repository.dart';

/// One length of the premium subscription, priced in the admin panel.
class PremiumPlan {
  const PremiumPlan({
    required this.id,
    required this.durationMonths,
    required this.basePrice,
    required this.price,
    required this.discountPercent,
    required this.monthlyPrice,
    required this.isDefault,
    this.badge,
  });

  final String id;
  final int durationMonths;

  /// Toman before the plan discount.
  final int basePrice;

  /// Toman the student pays.
  final int price;
  final int discountPercent;
  final int monthlyPrice;
  final bool isDefault;

  /// Short label such as «محبوب‌ترین».
  final String? badge;

  bool get discounted => discountPercent > 0 && price < basePrice;

  factory PremiumPlan.fromJson(Map<String, dynamic> json) => PremiumPlan(
        id: json['id'] as String,
        durationMonths: (json['durationMonths'] as num).toInt(),
        basePrice: (json['basePrice'] as num).toInt(),
        price: (json['price'] as num).toInt(),
        discountPercent: (json['discountPercent'] as num?)?.toInt() ?? 0,
        monthlyPrice: (json['monthlyPrice'] as num?)?.toInt() ?? 0,
        isDefault: json['isDefault'] == true,
        badge: (json['badge'] as String?)?.trim().isEmpty ?? true
            ? null
            : (json['badge'] as String).trim(),
      );
}

class PremiumStatus {
  const PremiumStatus({
    required this.enabled,
    required this.active,
    required this.plans,
    this.until,
    this.endedAt,
  });

  /// The admin's rollout switch; the page is hidden while it is off.
  final bool enabled;
  final bool active;

  /// End of the paid period; null for an admin grant with no end.
  final DateTime? until;

  /// End of a paid period that is over, while not active.
  final DateTime? endedAt;
  final List<PremiumPlan> plans;

  factory PremiumStatus.fromJson(Map<String, dynamic> json) => PremiumStatus(
        enabled: json['enabled'] == true,
        active: json['active'] == true,
        until: json['until'] is String
            ? DateTime.tryParse(json['until'] as String)?.toLocal()
            : null,
        endedAt: json['endedAt'] is String
            ? DateTime.tryParse(json['endedAt'] as String)?.toLocal()
            : null,
        plans: [
          for (final p in (json['plans'] as List? ?? const []))
            PremiumPlan.fromJson(p as Map<String, dynamic>),
        ],
      );
}

class PremiumPurchase {
  const PremiumPurchase({
    required this.id,
    required this.status,
    this.redirectUrl,
    this.premiumUntil,
  });

  final String id;

  /// PENDING, SUCCEEDED, FAILED or EXPIRED.
  final String status;
  final String? redirectUrl;
  final DateTime? premiumUntil;

  bool get succeeded => status == 'SUCCEEDED';
  bool get pending => status == 'PENDING';

  factory PremiumPurchase.fromJson(Map<String, dynamic> json) =>
      PremiumPurchase(
        id: json['purchaseID'] as String,
        status: json['status'] as String? ?? 'FAILED',
        redirectUrl: json['redirectURL'] as String?,
        premiumUntil: json['premiumUntil'] is String
            ? DateTime.tryParse(json['premiumUntil'] as String)?.toLocal()
            : null,
      );
}

class PremiumRepository {
  PremiumRepository(this._graphql);

  final GraphQLRepository _graphql;

  static const _planFields =
      'id durationMonths basePrice price discountPercent monthlyPrice badge isDefault';
  static const _purchaseFields = 'purchaseID status redirectURL premiumUntil';

  /// Throws on a server from before paid premium (no premiumStatus field).
  Future<PremiumStatus> status() async {
    final data = await _graphql.rawRequest(
      query:
          'query PremiumStatus { premiumStatus { enabled active until endedAt plans { $_planFields } } }',
    );
    return PremiumStatus.fromJson(
        data['premiumStatus'] as Map<String, dynamic>? ?? const {});
  }

  Future<PremiumPurchase> purchase(String planId, String idempotencyKey) async {
    final data = await _graphql.rawRequest(
      query: r'mutation PurchasePremium($planID: ID!, $key: String!) { '
          'purchasePremium(planID: \$planID, idempotencyKey: \$key) { $_purchaseFields } }',
      variables: {'planID': planId, 'key': idempotencyKey},
    );
    return PremiumPurchase.fromJson(
        data['purchasePremium'] as Map<String, dynamic>);
  }

  /// Asks the server, which checks with the bank while the purchase is pending.
  Future<PremiumPurchase> purchaseStatus(String purchaseId) async {
    final data = await _graphql.rawRequest(
      query:
          'query PremiumPurchase(\$id: ID!) { premiumPurchase(id: \$id) { $_purchaseFields } }',
      variables: {'id': purchaseId},
    );
    return PremiumPurchase.fromJson(
        data['premiumPurchase'] as Map<String, dynamic>);
  }
}
