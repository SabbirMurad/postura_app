import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_detector_app/routes.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';

import 'package:posture_detector_app/constants/colors.dart';
import 'back_button.dart';

class AppTopSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool? isSkip;
  final bool hasBackButton;

  const AppTopSection({
    super.key,
    this.hasBackButton = true,
    required this.title,
    required this.subtitle,
    this.isSkip = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (hasBackButton)
              Align(alignment: Alignment.centerLeft, child: AppBackButton()),
            if (isSkip ?? false)
              TextButton(
                onPressed: () {
                  context.push(AppRoute.cameraGuideScreen);
                },
                child: Text(
                  AppLocalizations.of(context)!.skip,
                  style: TextStyle(
                    fontWeight: FontWeight.w400,
                    fontSize: 16.sp,
                    color: AppColors.secondaryText,
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 12.h),
        Align(
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w700,
              color: AppColors.text,
              letterSpacing: -0.2,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(height: 6.h),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w400,
            height: 1.4,
            color: AppColors.text.withValues(alpha: 0.6),
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
