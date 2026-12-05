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
    return Container(
      // Same outer size selected or not, so a row of chips never reflows
      // when one is tapped: the check takes the place of extra side padding.
      padding: selected
          ? EdgeInsets.fromLTRB(8.w, 9.h, 10.w, 9.h)
          : EdgeInsets.fromLTRB(18.w, 9.h, 18.w, 9.h),
      decoration: BoxDecoration(
        color: selected ? AppUi.selectedFill : Colors.white,
        borderRadius: BorderRadius.circular(22.r),
        border: Border.all(
          color: selected ? AppColors.primaryColor : AppUi.chipBorder,
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected) ...[
            Icon(
              Icons.check_rounded,
              size: 14.w,
              color: AppColors.primaryColor,
            ),
            SizedBox(width: 4.w),
          ],
          Text(
            title,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
              color: selected ? AppColors.primaryColor : AppColors.text,
            ),
          ),
        ],
      ),
    );
  }
}
