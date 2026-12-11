import 'package:flutter_test/flutter_test.dart';
import 'package:posture_detector_app/models/analysis/analysis_report.dart';
import 'package:posture_detector_app/models/analysis/cpe_review.dart';
import 'package:posture_detector_app/provider/cpe_home.dart';
import 'package:posture_detector_app/utils/assessment_report_pdf.dart';

/// A minimal my-reports payload (no selective-review fields: ALL mode).
Map<String, dynamic> _report([Map<String, dynamic> extra = const {}]) => {
  'scan_id': 'scan-1',
  'status': 'completed',
  'provisional': false,
  'created_at': '2026-12-10T09:30:00Z',
  'rosa_score': {'final_score': 3},
  ...extra,
};

Map<String, dynamic> _row([Map<String, dynamic> extra = const {}]) => {
  'scan_id': 'scan-1',
  'employee_name': 'Ada Lovelace',
  'review_status': 'PENDING',
  'rosa_final': 3,
  ...extra,
};

Map<String, dynamic> _caseRoute([Map<String, dynamic> extra = const {}]) => {
  'routing_mode': 'SELECTIVE',
  'case_route': 'CPE_PRIORITY',
  'cpe_signature_required': true,
  'signature_required_now': true,
  'route_reasons': [
    {
      'code': 'SCAN_REVIEW_FLAG',
      'source': 'SCAN',
      'flag_code': 'LOWER_BODY_HIDDEN',
      'detail': 'Knee hidden.',
    },
    {
      'code': 'TIER_4_VERY_HIGH',
      'source': 'ROSA',
      'flag_code': null,
      'detail': 'ROSA 7–10 (Tier 4, Very High).',
    },
  ],
  'priority': true,
  'provisional': true,
  'health_advice_shown': false,
  'random_audit_selected': false,
  'audit_rate': 0.1,
  'rosa_final': 8,
  'tier': 4,
  'routing_rules_version': 'selective-cpe-2026-12-11-r1',
  'employee_requested_review_at': null,
  'created_at': '2026-12-10T09:30:00Z',
  ...extra,
};

void main() {
  group('employee cpe_review', () {
    test('absent: no review state, behaviour unchanged', () {
      final r = AnalysisReport.fromJson(_report());
      expect(r.scanId, 'scan-1');
      expect(r.cpeReview, isNull);
      expect(AssessmentReportPdf.professionalReviewLine(r), isNull);
    });

    test('null or malformed: treated as absent', () {
      expect(
        AnalysisReport.fromJson(_report({'cpe_review': null})).cpeReview,
        isNull,
      );
      expect(
        AnalysisReport.fromJson(_report({'cpe_review': 'x'})).cpeReview,
        isNull,
      );
    });

    test('released without review, request available', () {
      final r = AnalysisReport.fromJson(
        _report({
          'cpe_review': {
            'released_without_review': true,
            'review_request_available': true,
            'review_requested_at': null,
          },
        }),
      );
      final c = r.cpeReview!;
      expect(c.releasedWithoutReview, isTrue);
      expect(c.reviewRequestAvailable, isTrue);
      expect(c.reviewRequested, isFalse);
      expect(c.hasStatus, isTrue);
      expect(
        AssessmentReportPdf.professionalReviewLine(r),
        'Released without review (low risk)',
      );
    });

    test('review requested', () {
      final r = AnalysisReport.fromJson(
        _report({
          'cpe_review': {
            'released_without_review': false,
            'review_request_available': false,
            'review_requested_at': '2026-12-11T08:00:00Z',
          },
        }),
      );
      expect(r.cpeReview!.reviewRequestedAt, '2026-12-11T08:00:00Z');
      expect(r.cpeReview!.hasStatus, isTrue);
      expect(
        AssessmentReportPdf.professionalReviewLine(r),
        startsWith('Requested on 11 Dec 2026'),
      );
    });

    test('nothing to show when not released and not requested', () {
      final r = AnalysisReport.fromJson(
        _report({
          'cpe_review': {
            'released_without_review': false,
            'review_request_available': false,
            'review_requested_at': null,
          },
        }),
      );
      expect(r.cpeReview!.hasStatus, isFalse);
      expect(AssessmentReportPdf.professionalReviewLine(r), isNull);
    });

    test('survives the cache round trip and withCpeReview', () {
      final r = AnalysisReport.fromJson(
        _report({
          'cpe_review': {
            'released_without_review': true,
            'review_request_available': true,
            'review_requested_at': null,
          },
        }),
      );
      final again = AnalysisReport.fromJson(r.toJson());
      expect(again.scanId, 'scan-1');
      expect(again.cpeReview!.releasedWithoutReview, isTrue);

      final updated = r.withCpeReview(
        const EmployeeCpeReview(reviewRequestedAt: '2026-12-11T08:00:00Z'),
      );
      expect(updated.cpeReview!.reviewRequested, isTrue);
      expect(updated.scanId, r.scanId);
      expect(updated.rosaScore.finalScore, r.rosaScore.finalScore);
    });
  });

  group('CPE list rows', () {
    test('absent: pending as before', () {
      final s = ScanItem.fromJson(_row());
      expect(s.routing.reviewRequired, isNull);
      expect(s.routing.signatureNeeded, isTrue);
      expect(s.routing.caseRoute, isNull);
      expect(s.routing.hasInfo, isFalse);
      expect(s.isPending, isTrue);
      expect(s.noSignatureNeeded, isFalse);
    });

    test('released: no signature needed, not counted as pending', () {
      final s = ScanItem.fromJson(
        _row({
          'review_required': false,
          'review_queue': 'audit',
          'released_without_review': true,
          'case_route': _caseRoute({
            'case_route': 'AUTO_RELEASE',
            'cpe_signature_required': false,
            'signature_required_now': false,
            'route_reasons': [],
            'priority': false,
            'random_audit_selected': true,
          }),
        }),
      );
      expect(s.isPending, isFalse);
      expect(s.noSignatureNeeded, isTrue);
      expect(s.routing.isAuditSample, isTrue);
      expect(s.routing.releasedWithoutReview, isTrue);
      expect(s.routing.caseRoute!.randomAuditSelected, isTrue);
      expect(s.routing.shadowWouldRelease, isFalse);
    });

    test('released case already approved is not "no signature needed"', () {
      final s = ScanItem.fromJson(
        _row({
          'review_status': 'APPROVED',
          'review_required': false,
          'review_queue': 'released',
        }),
      );
      expect(s.noSignatureNeeded, isFalse);
      expect(s.isPending, isFalse);
    });

    test('priority and employee request', () {
      final s = ScanItem.fromJson(
        _row({
          'review_required': true,
          'review_queue': 'priority',
          'released_without_review': false,
          'case_route': _caseRoute({
            'employee_requested_review_at': '2026-12-11T08:00:00Z',
          }),
        }),
      );
      expect(s.isPending, isTrue);
      expect(s.routing.isPriorityQueue, isTrue);
      expect(s.routing.employeeRequestedReview, isTrue);
    });

    test('shadow: would be released, still needs a signature', () {
      final s = ScanItem.fromJson(
        _row({
          'review_required': true,
          'review_queue': 'review',
          'released_without_review': false,
          'case_route': _caseRoute({
            'routing_mode': 'SHADOW',
            'case_route': 'AUTO_RELEASE',
            'cpe_signature_required': false,
            'signature_required_now': true,
            'route_reasons': [],
            'priority': false,
          }),
        }),
      );
      expect(s.isPending, isTrue);
      expect(s.routing.shadowWouldRelease, isTrue);
      expect(s.routing.caseRoute!.isShadow, isTrue);
      expect(
        s.routing.caseRoute!.title,
        'Would be released without a signature',
      );
    });
  });

  group('case_route', () {
    test('parses every field', () {
      final c = CaseRoute.fromJson(_caseRoute())!;
      expect(c.routingMode, 'SELECTIVE');
      expect(c.caseRoute, 'CPE_PRIORITY');
      expect(c.cpeSignatureRequired, isTrue);
      expect(c.signatureRequiredNow, isTrue);
      expect(c.priority, isTrue);
      expect(c.provisional, isTrue);
      expect(c.auditRate, 0.1);
      expect(c.rosaFinal, 8);
      expect(c.tier, 4);
      expect(c.routingRulesVersion, 'selective-cpe-2026-12-11-r1');
      expect(c.employeeRequestedReviewAt, isNull);
      expect(c.createdAt, '2026-12-10T09:30:00Z');
      expect(c.title, 'Priority CPE review');
      expect(c.routeReasons, hasLength(2));
    });

    test('null or missing is no route', () {
      expect(CaseRoute.fromJson(null), isNull);
      expect(ReviewRouting.fromJson(const {}).caseRoute, isNull);
    });

    test('missing signature fields are never "no signature"', () {
      final c = CaseRoute.fromJson({'routing_mode': 'SELECTIVE'})!;
      expect(c.cpeSignatureRequired, isTrue);
      expect(c.signatureRequiredNow, isTrue);
    });

    test('reasons are localized, unknown codes fall back to the detail', () {
      final reasons = CaseRoute.fromJson(_caseRoute())!.routeReasons;
      final scan = reasons[0];
      expect(scan.flagCode, 'LOWER_BODY_HIDDEN');
      expect(scan.sourceLabel, 'Photos');
      expect(scan.heading, 'Knee or ankle hidden');
      final rosa = reasons[1];
      expect(rosa.flagCode, isNull);
      expect(rosa.sourceLabel, 'ROSA');
      expect(rosa.heading, isNull);
      expect(rosa.text, 'ROSA 7–10 (Tier 4, Very High).');

      const unknown = RouteReason(
        code: 'NEW_RULE',
        source: 'NEW_SOURCE',
        detail: 'Server sentence.',
      );
      expect(unknown.text, 'Server sentence.');
      expect(unknown.sourceLabel, 'NEW_SOURCE');
    });
  });

  group('CPE home queue filter', () {
    test('queue chips map to the server queue parameter', () {
      expect(CpeQueue.all.param, isNull);
      expect(CpeQueue.required.param, 'required');
      expect(CpeQueue.priority.param, 'priority');
      expect(CpeQueue.released.param, 'released');
      expect(CpeQueue.audit.param, 'audit');
    });

    test('the filter shows only for companies that route assessments', () {
      CpeCompany company(Object? mode) => CpeCompany.fromJson({
        'id': 'c1',
        'name': 'Acme',
        'company_code': 'ACME',
        'cpe_routing_mode': mode,
      });
      expect(company(null).routingMode, 'ALL');
      expect(company(null).usesRouting, isFalse);
      expect(company('ALL').usesRouting, isFalse);
      expect(company('SHADOW').usesRouting, isTrue);
      expect(company('SELECTIVE').usesRouting, isTrue);
      expect(company(3).routingMode, 'ALL');
    });
  });
}
