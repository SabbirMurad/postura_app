import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/view/home/home_screen.dart';

class RosaSubScoreItem extends StatelessWidget {
  final RosaItem item;

  RosaSubScoreItem({super.key, required this.item});

  late final statusColor = switch (item.status.risk) {
    RosaRisk.red => const Color(0xFFE53935),
    RosaRisk.orange => const Color(0xFFFB8C00),
    RosaRisk.green => const Color(0xFF43A047),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      width: (1.sw - 40.w - 12.w) / 2,
      decoration: AppUi.card(radius: 14.r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                padding: EdgeInsets.all(7.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFF2F5F9),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: SvgPicture.asset(
                  'assets/icons/rosa/${item.category.replaceAll(' ', '_').toLowerCase()}.svg',
                ),
              ),
              const Spacer(),
              Text(
                item.score,
                style: TextStyle(
                  fontSize: 22.sp,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            item.displayLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          SizedBox(height: 6.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              item.status.label,
              style: TextStyle(
                fontSize: 11.sp,
                color: darken(statusColor, 0.1),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
