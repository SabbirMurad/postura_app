import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posture_detector_app/models/analysis/cpe_review.dart';
import 'package:posture_detector_app/services/network/custom_http.dart';

// ─────────────────────────────────────────
// Models
// ─────────────────────────────────────────
class CpeCompany {
  final String id;
  final String name;
  final String companyCode;

  /// ALL | SHADOW | SELECTIVE (`cpe_routing_mode`); ALL when the server
  /// doesn't send it.
  final String routingMode;

  const CpeCompany({
    required this.id,
    required this.name,
    required this.companyCode,
    this.routingMode = 'ALL',
  });

  /// The company routes assessments (shadow or selective review), so the
  /// review-queue filter means something.
  bool get usesRouting => routingMode == 'SHADOW' || routingMode == 'SELECTIVE';

  factory CpeCompany.fromJson(Map<String, dynamic> json) {
    return CpeCompany(
      id: '${json['id'] ?? ''}',
      name: json['name'] ?? '',
      companyCode: json['company_code'] ?? '',
      routingMode: json['cpe_routing_mode'] is String
          ? json['cpe_routing_mode'] as String
          : 'ALL',
    );
  }
}

class ScanItem {
  final String scanId;
  final String assessmentId;
  final String employeeId;
  final String employeeName;
  final String employeeEmail;
  final String deskLocation;
  final double riskScore;
  final String riskLevel; // "yellow" | "red" | "green"
  final double vasScore;
  final String
  reviewStatus; // "PENDING" | "FOLLOW_UP_REQUIRED" | "APPROVED" | "REJECTED"
  /// A photos-only scan still waiting for the ergonomist's workstation answers.
  final bool awaitingErgonomist;
  final String reviewComment;
  final String? reviewedBy;
  final String? reviewedAt;
  final String createdAt;

  /// ROSA final score (the ergonomist's updated one if revised); null when
  /// the scan has none yet.
  final int? rosaFinal;

  /// Flags that ask the ergonomist to check this scan (`review_flag_count`).
  final int reviewFlagCount;

  /// Selective CPE review fields (review_required, review_queue,
  /// released_without_review, case_route); empty for companies where every
  /// assessment is signed.
  final ReviewRouting routing;

  const ScanItem({
    required this.scanId,
    required this.assessmentId,
    required this.employeeId,
    required this.employeeName,
    required this.employeeEmail,
    required this.deskLocation,
    required this.riskScore,
    required this.riskLevel,
    required this.vasScore,
    required this.reviewStatus,
    this.awaitingErgonomist = false,
    required this.reviewComment,
    this.reviewedBy,
    this.reviewedAt,
    required this.createdAt,
    this.rosaFinal,
    this.reviewFlagCount = 0,
    this.routing = const ReviewRouting(),
  });

  factory ScanItem.fromJson(Map<String, dynamic> json) {
    final riskScore = (json['risk_score'] ?? 0).toDouble();
    return ScanItem(
      scanId: '${json['scan_id'] ?? ''}',
      assessmentId: '${json['assessment_id'] ?? ''}',
      employeeId: '${json['employee_id'] ?? ''}',
      employeeName: json['employee_name'] ?? '',
      employeeEmail: json['employee_email'] ?? '',
      deskLocation: json['desk_location'] ?? '',
      riskScore: riskScore,
      riskLevel: json['risk_level'] ?? 'green',
      vasScore: (json['vas_score'] ?? 0).toDouble(),
      reviewStatus: json['review_status'] ?? 'PENDING',
      awaitingErgonomist: json['status'] == 'awaiting_ergonomist',
      reviewComment: json['review_comment'] ?? '',
      reviewedBy: json['reviewed_by'],
      reviewedAt: json['reviewed_at'],
      createdAt: json['created_at'] ?? '',
      rosaFinal: (json['rosa_final'] as num?)?.toInt(),
      reviewFlagCount: (json['review_flag_count'] as num?)?.toInt() ?? 0,
      routing: ReviewRouting.fromJson(json),
    );
  }

  int get compliance => riskScore.toInt();

  /// Waiting for the ergonomist's signature. A case selective review
  /// released (review_required == false) is still PENDING on the server but
  /// needs no signature, so it isn't counted here.
  bool get isPending => reviewStatus == 'PENDING' && routing.signatureNeeded;

  /// PENDING, but released without a signature (selective review).
  bool get noSignatureNeeded =>
      reviewStatus == 'PENDING' && !routing.signatureNeeded;
}

/// Review-queue filter on the CPE home list (server `queue` parameter).
enum CpeQueue {
  all(null),

  /// Needs the CPE's signature: priority + review.
  required('required'),

  /// Red flag or ROSA 7–10.
  priority('priority'),

  /// Released without a signature, audit sample included.
  released('released'),

  /// The random audit sample of released assessments.
  audit('audit');

  const CpeQueue(this.param);

  /// Value of the `queue` query parameter; null sends none.
  final String? param;
}

// ─────────────────────────────────────────
// State
// ─────────────────────────────────────────
class CpeHomeState {
  final CpeCompany? company;
  final List<ScanItem> scanList;
  final int totalCount;
  final int totalPages;
  final int currentPage;
  final bool isLoading;

  /// Fetching the next page (the list stays on screen meanwhile).
  final bool isLoadingMore;
  final String? error;

  /// The review-queue filter in use.
  final CpeQueue queue;

  const CpeHomeState({
    this.company,
    this.scanList = const [],
    this.totalCount = 0,
    this.totalPages = 1,
    this.currentPage = 1,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.queue = CpeQueue.all,
  });

  bool get hasMore => currentPage < totalPages;
}

// ─────────────────────────────────────────
// Notifier
// ─────────────────────────────────────────
class CpeHomeNotifier extends Notifier<CpeHomeState> {
  /// Bumped by every reload, so a slower earlier response (say, for the
  /// previous queue filter) can't overwrite a newer one.
  int _generation = 0;

  @override
  CpeHomeState build() {
    Future.microtask(fetchAssessmentList);
    return const CpeHomeState(isLoading: true);
  }

  Future<void> fetchAssessmentList() async {
    final generation = ++_generation;
    state = CpeHomeState(
      queue: state.queue,
      company: state.company,
      scanList: state.scanList,
      isLoading: true,
    );

    final result = await CustomHttp.get(
      endpoint: _endpoint(1),
      needAuth: true,
      showFloatingError: false,
    );
    if (generation != _generation) return;

    if (result.error != null) {
      state = CpeHomeState(
        queue: state.queue,
        company: state.company,
        scanList: state.scanList,
        isLoading: false,
        error: result.error,
      );
      return;
    }

    final data = result.data;
    if (data == null) {
      state = CpeHomeState(
        queue: state.queue,
        company: state.company,
        scanList: state.scanList,
        isLoading: false,
        error: 'No data received',
      );
      return;
    }

    try {
      CpeCompany? company;
      if (data['company'] != null) {
        company = CpeCompany.fromJson(
          Map<String, dynamic>.from(data['company']),
        );
      }

      final List<dynamic> list = data['scan_list'] ?? [];
      final scanList = list
          .map((e) => ScanItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();

      state = CpeHomeState(
        queue: state.queue,
        company: company,
        scanList: scanList,
        totalCount: data['count'] ?? 0,
        totalPages: data['total_pages'] ?? 1,
        currentPage: data['current_page'] ?? 1,
        isLoading: false,
      );
    } catch (e) {
      state = CpeHomeState(
        queue: state.queue,
        company: state.company,
        scanList: state.scanList,
        isLoading: false,
        error: 'Failed to load assessments.',
      );
    }
  }

  /// Load the next page and append it. A failure keeps what's already shown;
  /// scrolling to the end again retries.
  Future<void> fetchNextPage() async {
    final s = state;
    if (s.isLoading || s.isLoadingMore || !s.hasMore) return;
    final generation = _generation;
    state = _with(s, isLoadingMore: true);

    final result = await CustomHttp.get(
      endpoint: _endpoint(s.currentPage + 1),
      needAuth: true,
      showFloatingError: false,
    );
    // A refresh started meanwhile replaced the list; drop this stale page.
    if (!state.isLoadingMore || generation != _generation) return;
    final data = result.data;
    if (result.error != null || data == null) {
      state = _with(state, isLoadingMore: false);
      return;
    }
    try {
      final List<dynamic> list = data['scan_list'] ?? [];
      final known = state.scanList.map((e) => e.scanId).toSet();
      // Skip rows already shown (a new scan can shift the pages).
      final more = list
          .map((e) => ScanItem.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => !known.contains(e.scanId));
      state = CpeHomeState(
        queue: state.queue,
        company: state.company,
        scanList: [...state.scanList, ...more],
        totalCount: data['count'] ?? state.totalCount,
        totalPages: data['total_pages'] ?? state.totalPages,
        currentPage: data['current_page'] ?? s.currentPage + 1,
      );
    } catch (_) {
      state = _with(state, isLoadingMore: false);
    }
  }

  String _endpoint(int page) {
    final queue = state.queue.param;
    return 'cpe/ergonomist/company/assessment-list?page=$page'
        '${queue == null ? '' : '&queue=$queue'}';
  }

  /// Show one review queue; reloads the list from page 1 (tapping the
  /// current queue again just reloads it).
  Future<void> setQueue(CpeQueue queue) async {
    if (queue == state.queue) return fetchAssessmentList();
    state = CpeHomeState(company: state.company, queue: queue, isLoading: true);
    await fetchAssessmentList();
  }

  static CpeHomeState _with(CpeHomeState s, {required bool isLoadingMore}) =>
      CpeHomeState(
        queue: s.queue,
        company: s.company,
        scanList: s.scanList,
        totalCount: s.totalCount,
        totalPages: s.totalPages,
        currentPage: s.currentPage,
        isLoadingMore: isLoadingMore,
      );
}

final cpeHomeNotifierProvider = NotifierProvider<CpeHomeNotifier, CpeHomeState>(
  CpeHomeNotifier.new,
);
