import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:posture_detector_app/common/widgets/network_hashed_image_viewer.dart';
import 'package:posture_detector_app/gen/assets.gen.dart';

import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/models/media/image.dart';

class HomeTopSection extends StatelessWidget {
  final String name;
  final ImageModel? image;

  const HomeTopSection({super.key, required this.name, this.image});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // EN: "Welcome to Postura"
            Text(
              loc.welcomeToPostura,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
                color: AppColors.secondaryText,
              ),
            ),
            SizedBox(height: 2.h),
            // First name only: "Hi Emma 👋" reads friendlier than the full name.
            Text(
              loc.mdlHiName(name.trim().split(RegExp(r'\s+')).first),
              style: TextStyle(
                fontSize: 22.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: AppColors.text,
              ),
            ),
          ],
        ),

        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.r),
            color: const Color(0xFFEAF3FD),
          ),
          width: 48.w,
          height: 48.w,
          child: image == null
              ? Center(
                  child: SvgPicture.asset(
                    Assets.icons.auth.user.path,
                    width: 24.w,
                    height: 24.w,
                    colorFilter: ColorFilter.mode(
                      AppColors.primaryColor,
                      BlendMode.srcIn,
                    ),
                  ),
                )
              : NetworkHashedImageViewer(
                  image: image!,
                  width: 28.w,
                  height: 28.w,
                  fit: BoxFit.cover,
                ),
        ),
      ],
    );
  }
}
