import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';

import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';

class RiskBodyRegionMenu extends StatelessWidget {
  final String risk;
  final String region;

  const RiskBodyRegionMenu({
    super.key,
    required this.risk,
    required this.region,
  });

  /// Display name for the English region key passed in by the caller (the key
  /// also names the icon asset, so it must stay English).
  String _regionLabel(AppLocalizations loc) => switch (region) {
    'Elbows' => loc.elbows,
    'Shoulder' => loc.mdlRegionShoulder,
    'Wrist' => loc.mdlRegionWrist,
    'Lower Back' => loc.lowerBack,
    'Upper Back' => loc.upperBack,
    'Neck' => loc.neck,
    'Knees' => loc.knees,
    _ => region,
  };

  /// Display text for the server's risk value (`high` / `medium` / `low`).
  String _riskLabel(AppLocalizations loc) => switch (risk.toLowerCase()) {
    'high' => loc.mdlRiskHigh,
    'medium' => loc.medium,
    'low' => loc.low,
    _ => risk,
  };

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final bool high = risk.toLowerCase() == 'high';
    final bool medium = risk.toLowerCase() == 'medium';

    // // Decide icon based on risk
    // Widget icon = high
    //     ? Assets.icons.status.wrongAlert.svg(width: 28.w, height: 28.h)
    //     : medium
    //     ? Assets.icons.status.alertLine.svg(width: 28.w, height: 28.h)
    //     : Assets.icons.status.rightGuard.svg(width: 28.w, height: 28.h);

    final statusColor = high
        ? const Color(0xFFE53935)
        : medium
        ? const Color(0xFFFB8C00)
        : const Color(0xFF43A047);

    return Container(
      width: (1.sw - 40.w - 12.w) / 2,
      padding: EdgeInsets.all(12.w),
      decoration: AppUi.card(radius: 14.r),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppUi.mutedTrack,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: SvgPicture.asset(
              'assets/icons/region/${region.replaceAll(' ', '_').toLowerCase()}.svg',
              width: 24.w,
              height: 24.w,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _regionLabel(loc),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
                SizedBox(height: 5.h),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    _riskLabel(loc),
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: darken(statusColor, 0.12),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
