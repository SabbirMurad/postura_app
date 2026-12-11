import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/models/analysis/cpe_review.dart';
import 'package:posture_detector_app/utils/date_helper.dart';

const _red = Color(0xFFE53935);
const _amber = Color(0xFFFB8C00);
const _violet = Color(0xFF7C4DFF);

/// Selective CPE review: which route the server chose for this assessment and
/// why, whether a signature is needed now, and whether it is an audit sample.
/// Renders nothing for companies where every assessment is signed.
class ReviewRouteSectionCPE extends StatelessWidget {
  final ReviewRouting routing;
  const ReviewRouteSectionCPE({super.key, required this.routing});

  @override
  Widget build(BuildContext context) {
    if (!routing.hasInfo) return const SizedBox.shrink();
    final loc = AppLocalizations.of(context)!;
    final route = routing.caseRoute;
    final signatureNow = route?.signatureRequiredNow ?? routing.signatureNeeded;
    final accent = route == null
        ? AppColors.green
        : switch (route.caseRoute) {
            'HEALTH_ADVICE' || 'CPE_PRIORITY' => _red,
            'CPE_REVIEW' => _amber,
            _ => AppColors.green,
          };
    final auditSelected =
        routing.isAuditSample || (route?.randomAuditSelected ?? false);
    final rate = route?.auditRate;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.alt_route_rounded, size: 18.sp, color: accent),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  loc.cpeRouteSectionTitle,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          if (route != null) ...[
            SizedBox(height: 6.h),
            Text(
              route.title,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ],
          if (route?.isShadow ?? false)
            _InfoLine(
              icon: Icons.visibility_outlined,
              color: AppColors.secondaryText,
              text: loc.cpeRouteShadowNote,
            ),
          _InfoLine(
            icon: signatureNow
                ? Icons.draw_outlined
                : Icons.verified_outlined,
            color: signatureNow ? AppColors.primaryColor : AppColors.green,
            text: signatureNow
                ? loc.cpeRouteSignatureNow
                : loc.cpeRouteNoSignatureNow,
          ),
          if (auditSelected)
            _InfoLine(
              icon: Icons.fact_check_outlined,
              color: _violet,
              text: rate != null
                  ? loc.cpeRouteAuditSelectedRate(_percent(rate))
                  : loc.cpeRouteAuditSelected,
            ),
          if (route?.employeeRequestedReviewAt != null)
            _InfoLine(
              icon: Icons.record_voice_over_outlined,
              color: AppColors.primaryColor,
              text: loc.cpeRouteEmployeeRequested(
                prettyDate(route!.employeeRequestedReviewAt),
              ),
            ),
          if (route != null) ...[
            SizedBox(height: 10.h),
            Text(
              loc.cpeRouteReasonsTitle,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: AppColors.secondaryText,
              ),
            ),
            if (route.routeReasons.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 6.h),
                child: Text(
                  loc.cpeRouteNoReasons,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
            for (var i = 0; i < route.routeReasons.length; i++) ...[
              if (i > 0) const Divider(height: 1, color: Color(0xFFEEF0F3)),
              _ReasonRow(reason: route.routeReasons[i]),
            ],
          ],
        ],
      ),
    );
  }

  /// 0.1 → "10", 0.125 → "12.5".
  static String _percent(double rate) {
    final p = rate * 100;
    return p == p.roundToDouble()
        ? p.round().toString()
        : p.toStringAsFixed(1);
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _InfoLine({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 1.h),
            child: Icon(icon, size: 16.sp, color: color),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.sp, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  final RouteReason reason;
  const _ReasonRow({required this.reason});

  Color get _color => switch (reason.source) {
    'RED_FLAG' => _red,
    'SCAN' || 'EXERCISE' || 'ROSA' => _amber,
    'EMPLOYEE' => AppColors.primaryColor,
    _ => AppColors.secondaryText,
  };

  @override
  Widget build(BuildContext context) {
    final heading = reason.heading;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 10.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: _color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              reason.sourceLabel,
              style: TextStyle(
                fontSize: 10.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: _color,
              ),
            ),
          ),
          if (heading != null) ...[
            SizedBox(height: 6.h),
            Text(
              heading,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ],
          SizedBox(height: heading != null ? 2.h : 6.h),
          Text(
            reason.text,
            style: TextStyle(fontSize: 12.sp, color: AppColors.secondaryText),
          ),
        ],
      ),
    );
  }
}
