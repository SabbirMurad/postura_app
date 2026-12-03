import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/gen/assets.gen.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';

class CpeHomeHeader extends StatelessWidget {
  final String userName;
  final String avatarUrl;

  const CpeHomeHeader({
    super.key,
    required this.userName,
    required this.avatarUrl,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                loc.welcomeToPostura,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w500,
                  color: AppColors.secondaryText,
                ),
              ),
              SizedBox(height: 2.h),
              // First name only, matching the employee home.
              Text(
                '${loc.rvwGreetingName(userName.trim().split(RegExp(r'\s+')).first)} 👋',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24.r),
            color: const Color(0xFFEAF3FD),
            image: avatarUrl.isNotEmpty
                ? DecorationImage(image: CachedNetworkImageProvider(avatarUrl))
                : null,
          ),
          width: 48.w,
          height: 48.w,
          child: avatarUrl.isEmpty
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
              : null,
        ),
      ],
    );
  }
}
