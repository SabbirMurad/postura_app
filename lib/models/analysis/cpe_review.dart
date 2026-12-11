import 'package:posture_detector_app/models/analysis/review_flag.dart';
import 'package:posture_detector_app/utils/l10n.dart';

// Selective CPE review. A company is in routing mode ALL (every assessment is
// signed by the CPE — the server sends none of these fields), SHADOW (a route
// is computed and shown to reviewers only; everything is still signed) or
// SELECTIVE (low-risk assessments are released without a CPE signature, a
// random share is audited, and the employee may ask for a review). Rules:
// backend src/model/case_route.rs.

/// The employee's view (`cpe_review` on my-reports, scan-analyse and the
/// request-review response).
class EmployeeCpeReview {
  /// Released without a CPE signature because it is low risk.
  final bool releasedWithoutReview;

  /// The employee can still ask for a CPE review.
  final bool reviewRequestAvailable;

  /// When the employee asked for a review (ISO string), or null.
  final String? reviewRequestedAt;

  const EmployeeCpeReview({
    this.releasedWithoutReview = false,
    this.reviewRequestAvailable = false,
    this.reviewRequestedAt,
  });

  /// Null when the field is missing or malformed (older servers, or a
  /// response that predates selective review).
  static EmployeeCpeReview? fromJson(dynamic json) {
    if (json is! Map) return null;
    final requested = json['review_requested_at'];
    return EmployeeCpeReview(
      releasedWithoutReview: json['released_without_review'] == true,
      reviewRequestAvailable: json['review_request_available'] == true,
      reviewRequestedAt: requested is String && requested.isNotEmpty
          ? requested
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'released_without_review': releasedWithoutReview,
    'review_request_available': reviewRequestAvailable,
    'review_requested_at': reviewRequestedAt,
  };

  bool get reviewRequested => reviewRequestedAt != null;

  /// Something to tell the employee: released, or a review was requested.
  bool get hasStatus => releasedWithoutReview || reviewRequested;
}

/// One reason a route was chosen (`route_reasons`).
class RouteReason {
  /// e.g. `TIER_4_VERY_HIGH`, `SCAN_REVIEW_FLAG`.
  final String code;

  /// RED_FLAG | SCAN | EXERCISE | ROSA | POLICY | EMPLOYEE
  final String source;

  /// The review flag code, for `SCAN_REVIEW_FLAG`.
  final String? flagCode;

  /// The server's one-sentence explanation, in English. Shown only for codes
  /// this app version doesn't know.
  final String detail;

  const RouteReason({
    required this.code,
    required this.source,
    this.flagCode,
    this.detail = '',
  });

  factory RouteReason.fromJson(Map<String, dynamic> json) => RouteReason(
    code: '${json['code'] ?? ''}',
    source: '${json['source'] ?? ''}',
    flagCode: json['flag_code'] is String ? json['flag_code'] as String : null,
    detail: '${json['detail'] ?? ''}',
  );

  static List<RouteReason> listFromJson(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => RouteReason.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Localized label for [source]; the raw value for unknown sources.
  String get sourceLabel => switch (source) {
    'RED_FLAG' => l10n.cpeRouteSourceRedFlag,
    'SCAN' => l10n.cpeRouteSourceScan,
    'EXERCISE' => l10n.cpeRouteSourceExercise,
    'ROSA' => l10n.cpeRouteSourceRosa,
    'POLICY' => l10n.cpeRouteSourcePolicy,
    'EMPLOYEE' => l10n.cpeRouteSourceEmployee,
    _ => source,
  };

  ReviewFlag? get _flag => code == 'SCAN_REVIEW_FLAG' && flagCode != null
      ? ReviewFlag(code: flagCode!, escalate: true, detail: detail)
      : null;

  /// A short heading, only for a photo review flag (its localized title).
  String? get heading => _flag?.title;

  /// Localized sentence; the server's English [detail] for unknown codes.
  String get text => switch (code) {
    'RED_FLAG_POSITIVE' => l10n.cpeRouteReasonRedFlag,
    'SCAN_REVIEW_FLAG' => _flag?.explanation ?? detail,
    'PHOTOS_ONLY' => l10n.cpeRouteReasonPhotosOnly,
    'EXERCISE_NEEDS_CPE_REVIEW' => l10n.cpeRouteReasonExercise,
    'TIER_4_VERY_HIGH' => l10n.cpeRouteReasonTier4,
    'TIER_3_HIGH' => l10n.cpeRouteReasonTier3,
    'ROSA_SCORE_MISSING' => l10n.cpeRouteReasonRosaMissing,
    'AUDIT_RATE_NOT_SET' => l10n.cpeRouteReasonAuditRateNotSet,
    'EMPLOYEE_REQUESTED_REVIEW' => l10n.cpeRouteReasonEmployeeRequested,
    _ => detail,
  };
}

/// The stored routing decision for one assessment (`case_route`), shown to
/// reviewers in SHADOW and SELECTIVE mode.
class CaseRoute {
  /// SHADOW | SELECTIVE (the company's mode when the route was made).
  final String routingMode;

  /// HEALTH_ADVICE | CPE_PRIORITY | CPE_REVIEW | AUTO_RELEASE
  final String caseRoute;
  final bool cpeSignatureRequired;
  final bool signatureRequiredNow;
  final List<RouteReason> routeReasons;
  final bool priority;
  final bool provisional;
  final bool healthAdviceShown;
  final bool randomAuditSelected;

  /// Share (0–1) of released assessments picked for the audit.
  final double? auditRate;
  final int? rosaFinal;
  final int? tier;
  final String routingRulesVersion;
  final String? employeeRequestedReviewAt;
  final String? createdAt;

  const CaseRoute({
    required this.routingMode,
    required this.caseRoute,
    this.cpeSignatureRequired = true,
    this.signatureRequiredNow = true,
    this.routeReasons = const [],
    this.priority = false,
    this.provisional = false,
    this.healthAdviceShown = false,
    this.randomAuditSelected = false,
    this.auditRate,
    this.rosaFinal,
    this.tier,
    this.routingRulesVersion = '',
    this.employeeRequestedReviewAt,
    this.createdAt,
  });

  /// Null when the field is missing, null or malformed (ALL mode).
  static CaseRoute? fromJson(dynamic json) {
    if (json is! Map) return null;
    String? str(String key) {
      final v = json[key];
      return v is String && v.isNotEmpty ? v : null;
    }

    return CaseRoute(
      routingMode: str('routing_mode') ?? '',
      caseRoute: str('case_route') ?? '',
      // Unknown is never "no signature".
      cpeSignatureRequired: json['cpe_signature_required'] != false,
      signatureRequiredNow: json['signature_required_now'] != false,
      routeReasons: RouteReason.listFromJson(json['route_reasons']),
      priority: json['priority'] == true,
      provisional: json['provisional'] == true,
      healthAdviceShown: json['health_advice_shown'] == true,
      randomAuditSelected: json['random_audit_selected'] == true,
      auditRate: (json['audit_rate'] as num?)?.toDouble(),
      rosaFinal: (json['rosa_final'] as num?)?.toInt(),
      tier: (json['tier'] as num?)?.toInt(),
      routingRulesVersion: str('routing_rules_version') ?? '',
      employeeRequestedReviewAt: str('employee_requested_review_at'),
      createdAt: str('created_at'),
    );
  }

  bool get isShadow => routingMode == 'SHADOW';

  /// In SHADOW mode: the router would have released this one.
  bool get shadowWouldRelease => isShadow && !cpeSignatureRequired;

  bool get employeeRequestedReview => employeeRequestedReviewAt != null;

  /// Localized route title.
  String get title => switch (caseRoute) {
    'HEALTH_ADVICE' => l10n.cpeRouteHealthAdvice,
    'CPE_PRIORITY' => l10n.cpeRoutePriority,
    'CPE_REVIEW' => l10n.cpeRouteReview,
    'AUTO_RELEASE' =>
      isShadow ? l10n.cpeRouteAutoReleaseShadow : l10n.cpeRouteAutoRelease,
    _ => caseRoute,
  };
}

/// The selective-review fields the CPE list rows and detail add. All absent
/// for a company in ALL mode, which keeps today's behaviour.
class ReviewRouting {
  /// False = no CPE signature needed now. Null when the server didn't send
  /// it (treated as "signature needed").
  final bool? reviewRequired;

  /// priority | review | audit | released
  final String? reviewQueue;
  final bool releasedWithoutReview;
  final CaseRoute? caseRoute;

  const ReviewRouting({
    this.reviewRequired,
    this.reviewQueue,
    this.releasedWithoutReview = false,
    this.caseRoute,
  });

  factory ReviewRouting.fromJson(Map<String, dynamic> json) => ReviewRouting(
    reviewRequired: json['review_required'] is bool
        ? json['review_required'] as bool
        : null,
    reviewQueue: json['review_queue'] is String
        ? json['review_queue'] as String
        : null,
    releasedWithoutReview: json['released_without_review'] == true,
    caseRoute: CaseRoute.fromJson(json['case_route']),
  );

  /// A CPE signature is needed (also when the server sent nothing).
  bool get signatureNeeded => reviewRequired != false;

  bool get isPriorityQueue => reviewQueue == 'priority';
  bool get isAuditSample => reviewQueue == 'audit';
  bool get employeeRequestedReview =>
      caseRoute?.employeeRequestedReview ?? false;
  bool get shadowWouldRelease => caseRoute?.shadowWouldRelease ?? false;

  /// Anything to show in a "Review route" section.
  bool get hasInfo => caseRoute != null || reviewRequired == false;
}
