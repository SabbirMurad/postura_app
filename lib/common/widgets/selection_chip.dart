import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/constants/colors.dart';

/// Pill-shaped selectable chip shared by the body-region and pain-duration
/// pickers so the two inputs stay visually identical.
class SelectionChip extends StatelessWidget {
  final String title;
  final bool selected;

  const SelectionChip({super.key, required this.title, required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
      decoration: BoxDecoration(
        color: selected ? AppUi.selectedFill : Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(
          color: selected ? AppColors.primaryColor : AppUi.chipBorder,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            Icon(
              Icons.check_rounded,
              size: 15.sp,
              color: AppColors.primaryColor,
            ),
            SizedBox(width: 5.w),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? AppColors.primaryColor : AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
