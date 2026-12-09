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

  /// Toman per month; the server's figure, or worked out when it sent none.
  int get perMonth => monthlyPrice > 0
      ? monthlyPrice
      : (price / (durationMonths < 1 ? 1 : durationMonths)).round();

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

/// What a discount code takes off a plan (the server's
/// CounselingDiscountPreview).
class PremiumDiscount {
  const PremiumDiscount({
    required this.status,
    required this.code,
    required this.listPrice,
    required this.discountAmount,
    required this.finalPrice,
    this.percentOff,
  });

  /// VALID, NOT_FOUND, INACTIVE, NOT_STARTED, EXPIRED, USAGE_LIMIT_REACHED,
  /// ALREADY_USED, PLAN_NOT_ELIGIBLE or DURATION_NOT_ELIGIBLE.
  final String status;
  final String code;
  final int listPrice;
  final int discountAmount;
  final int finalPrice;
  final int? percentOff;

  bool get valid => status == 'VALID';

  factory PremiumDiscount.fromJson(Map<String, dynamic> json) => PremiumDiscount(
        status: json['status'] as String? ?? 'NOT_FOUND',
        code: json['code'] as String? ?? '',
        listPrice: (json['listPrice'] as num?)?.toInt() ?? 0,
        discountAmount: (json['discountAmount'] as num?)?.toInt() ?? 0,
        finalPrice: (json['finalPrice'] as num?)?.toInt() ?? 0,
        percentOff: (json['percentOff'] as num?)?.toInt(),
      );
}

/// Why a code cannot be used on premium, by its status.
String premiumDiscountMessage(String status) => switch (status) {
      'INACTIVE' => 'این کد تخفیف دیگر فعال نیست.',
      'NOT_STARTED' => 'زمان استفاده از این کد هنوز نرسیده است.',
      'EXPIRED' => 'مهلت استفاده از این کد تمام شده است.',
      'USAGE_LIMIT_REACHED' => 'ظرفیت این کد تخفیف پر شده است.',
      'ALREADY_USED' => 'شما قبلاً از این کد استفاده کرده‌اید.',
      'PLAN_NOT_ELIGIBLE' => 'این کد برای اشتراک ویژه قابل استفاده نیست.',
      'DURATION_NOT_ELIGIBLE' => 'این کد برای این دوره قابل استفاده نیست. دورهٔ دیگری را امتحان کنید.',
      _ => 'این کد تخفیف معتبر نیست.',
    };

/// The status inside a purchase the server refused for its code
/// ("discount code is not applicable: EXPIRED"), or null.
String? premiumDiscountRejection(Object error) {
  const prefix = 'discount code is not applicable: ';
  final text = error.toString();
  final i = text.toLowerCase().indexOf(prefix);
  if (i < 0) return null;
  return RegExp(r'^[A-Z_]+').firstMatch(text.substring(i + prefix.length))?.group(0) ?? '';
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

  /// [discountCode] is sent only when set, so a purchase without one works
  /// on a server from before premium codes.
  Future<PremiumPurchase> purchase(String planId, String idempotencyKey,
      {String? discountCode}) async {
    final withCode = discountCode != null && discountCode.isNotEmpty;
    final data = await _graphql.rawRequest(
      query: withCode
          ? r'mutation PurchasePremium($planID: ID!, $key: String!, $code: String) { '
              'purchasePremium(planID: \$planID, idempotencyKey: \$key, discountCode: \$code) { $_purchaseFields } }'
          : r'mutation PurchasePremium($planID: ID!, $key: String!) { '
              'purchasePremium(planID: \$planID, idempotencyKey: \$key) { $_purchaseFields } }',
      variables: {'planID': planId, 'key': idempotencyKey, if (withCode) 'code': discountCode},
    );
    return PremiumPurchase.fromJson(
        data['purchasePremium'] as Map<String, dynamic>);
  }

  Future<PremiumDiscount> previewDiscount(String planId, String code) async {
    final data = await _graphql.rawRequest(
      query: r'query PreviewPremiumDiscount($planID: ID!, $code: String!) { '
          r'previewPremiumDiscount(planID: $planID, code: $code) { status code listPrice discountAmount finalPrice percentOff } }',
      variables: {'planID': planId, 'code': code},
    );
    return PremiumDiscount.fromJson(
        data['previewPremiumDiscount'] as Map<String, dynamic>);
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
