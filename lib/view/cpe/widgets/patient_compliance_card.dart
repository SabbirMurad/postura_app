import 'package:flutter/material.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/provider/cpe_home.dart';
import 'package:posture_detector_app/utils/date_helper.dart';
import 'package:posture_detector_app/view/cpe/widgets/review_flags_section_cpe.dart';

enum ComplianceStatus { excellent, good, moderate, low }

ComplianceStatus statusFromReview(String reviewStatus) {
  switch (reviewStatus) {
    case 'APPROVED':
      return ComplianceStatus.excellent;
    case 'PENDING':
      return ComplianceStatus.good;
    case 'FOLLOW_UP_REQUIRED':
      return ComplianceStatus.moderate;
    case 'NEED_CHANGE':
      return ComplianceStatus.low;
    default:
      return ComplianceStatus.good;
  }
}

Color _rosaScoreColor(int score) {
  if (score >= 7) return const Color(0xFFE53935);
  if (score >= 4) return const Color(0xFFFB8C00);
  return const Color(0xFF43A047);
}

class PatientComplianceCard extends StatelessWidget {
  final ScanItem scan;

  const PatientComplianceCard({super.key, required this.scan});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final status = statusFromReview(scan.reviewStatus);
    final routing = scan.routing;
    final details = [
      scan.employeeId,
      scan.deskLocation,
    ].where((e) => e.trim().isNotEmpty).join('  ·  ');

    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: AppUi.card(radius: 16.r),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Initials(name: scan.employeeName),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scan.employeeName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                if (details.isNotEmpty) ...[
                  SizedBox(height: 3.h),
                  Text(
                    details,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
                // When the employee took the assessment, in the phone's time.
                if (scan.createdAt.isNotEmpty) ...[
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 13.sp,
                        color: AppColors.secondaryText,
                      ),
                      SizedBox(width: 4.w),
                      Flexible(
                        child: Text(
                          prettyDateTime(scan.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: [
                    if (scan.awaitingErgonomist)
                      _Chip(
                        label: loc.needsYourAnswers,
                        color: AppColors.primaryColor,
                        icon: Icons.edit_note_rounded,
                      )
                    // Selective review released it: still PENDING on the
                    // server, but no signature is needed.
                    else if (scan.noSignatureNeeded)
                      _Chip(
                        label: loc.cpeRouteNoSignature,
                        color: AppColors.green,
                        icon: Icons.verified_outlined,
                      )
                    else
                      _StatusChip(status: status),
                    if (scan.reviewStatus == 'PENDING') ...[
                      if (routing.isPriorityQueue)
                        _Chip(
                          label: loc.cpeRouteChipPriority,
                          color: const Color(0xFFE53935),
                          icon: Icons.priority_high_rounded,
                        ),
                      if (routing.isAuditSample)
                        _Chip(
                          label: loc.cpeRouteChipAudit,
                          color: const Color(0xFF7C4DFF),
                          icon: Icons.fact_check_outlined,
                        ),
                      if (routing.employeeRequestedReview)
                        _Chip(
                          label: loc.cpeRouteChipEmployeeAsked,
                          color: AppColors.primaryColor,
                          icon: Icons.record_voice_over_outlined,
                        ),
                      if (routing.shadowWouldRelease)
                        _Chip(
                          label: loc.cpeRouteChipShadowRelease,
                          color: const Color(0xFF5B6B82),
                          icon: Icons.visibility_outlined,
                        ),
                    ],
                    // Photo readings the server asks the ergonomist to check.
                    if (scan.reviewFlagCount > 0)
                      ReviewFlagBadge(count: scan.reviewFlagCount),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          // A photos-only scan has no score until the ergonomist answers.
          _ScoreBlock(score: scan.awaitingErgonomist ? null : scan.rosaFinal),
        ],
      ),
    );
  }
}

class _Initials extends StatelessWidget {
  final String name;
  const _Initials({required this.name});

  @override
  Widget build(BuildContext context) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? '?'
        : (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
              .toUpperCase();
    return Container(
      width: 42.w,
      height: 42.w,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppUi.selectedFill,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: 15.sp,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryColor,
        ),
      ),
    );
  }
}

class _ScoreBlock extends StatelessWidget {
  final int? score;
  const _ScoreBlock({required this.score});

  @override
  Widget build(BuildContext context) {
    final color = score == null
        ? AppColors.secondaryText
        : _rosaScoreColor(score!);
    return Container(
      width: 58.w,
      padding: EdgeInsets.symmetric(vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Column(
        children: [
          Text(
            score?.toString() ?? '–',
            style: TextStyle(
              fontSize: 24.sp,
              height: 1.0,
              fontWeight: FontWeight.w800,
              color: score == null
                  ? AppColors.secondaryText
                  : darken(color, 0.06),
            ),
          ),
          SizedBox(height: 3.h),
          Text(
            'ROSA',
            style: TextStyle(
              fontSize: 10.sp,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final ComplianceStatus status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    switch (status) {
      case ComplianceStatus.excellent:
        return _Chip(
          label: loc.approved,
          color: AppColors.green,
          icon: Icons.check_circle_rounded,
        );
      case ComplianceStatus.good:
        return _Chip(
          label: loc.pending,
          color: const Color(0xFF5B6B82),
          icon: Icons.schedule_rounded,
        );
      case ComplianceStatus.moderate:
        return _Chip(
          label: loc.rvwFollowUpRequired,
          color: AppColors.primaryColor,
          icon: Icons.event_repeat_rounded,
        );
      case ComplianceStatus.low:
        return _Chip(
          label: loc.rvwNeedChanges,
          color: const Color(0xFFD97706),
          icon: Icons.build_circle_rounded,
        );
    }
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;
  const _Chip({required this.label, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.sp, color: color),
          SizedBox(width: 4.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.w600,
              color: darken(color, 0.04),
            ),
          ),
        ],
      ),
    );
  }
}
