import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/svg.dart';
import 'package:posture_detector_app/common/widgets/image_uploader.dart';
import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/gen/assets.gen.dart';
import 'package:posture_detector_app/provider/author.dart';

/// Settings page building blocks: a profile header card, titled groups of
/// rows in one card, and rows with a tinted icon tile.
class SettingsGroup extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  const SettingsGroup({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 64.w,
            color: AppUi.cardBorder,
          ),
        );
      }
      rows.add(children[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: EdgeInsets.only(left: 4.w, bottom: 8.h),
            child: Text(
              title!.toUpperCase(),
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.secondaryText.withValues(alpha: 0.8),
              ),
            ),
          ),
        AppCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16.r),
            child: Column(children: rows),
          ),
        ),
      ],
    );
  }
}

class SettingsRow extends StatelessWidget {
  final String? iconPath;
  final IconData? icon;
  final Color tint;
  final String title;
  final String? value;
  final VoidCallback onTap;
  final bool destructive;

  const SettingsRow({
    super.key,
    this.iconPath,
    this.icon,
    this.tint = AppColors.primaryColor,
    required this.title,
    this.value,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.red : tint;
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
          child: Row(
            children: [
              Container(
                width: 36.w,
                height: 36.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: iconPath != null
                    ? SvgPicture.asset(
                        iconPath!,
                        width: 18.w,
                        height: 18.w,
                        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                      )
                    : Icon(icon, size: 19.sp, color: color),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w500,
                    color: destructive ? AppColors.red : AppColors.text,
                  ),
                ),
              ),
              if (value != null) ...[
                Text(
                  value!,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: AppColors.secondaryText,
                  ),
                ),
                SizedBox(width: 6.w),
              ],
              if (!destructive)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22.sp,
                  color: AppColors.secondaryText.withValues(alpha: 0.6),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Avatar (tap to change), name, email and role, in one card.
class ProfileHeaderCard extends ConsumerWidget {
  final String name;
  final String role;
  final String? email;

  const ProfileHeaderCard({
    super.key,
    required this.name,
    required this.role,
    this.email,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(authorNotifierProvider).value?.avatar;
    final currentImage = avatar?.webp_url;
    return AppCard(
      padding: EdgeInsets.all(16.w),
      child: Row(
        children: [
          ImageUploaderVOne(
            currentImage: currentImage,
            defaultImage: currentImage ?? Assets.icons.auth.user.path,
            onImageSelected: (file) {
              ref.read(authorNotifierProvider.notifier).updateImage(file);
            },
            height: 72.w,
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                if (email != null && email!.isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    email!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
                SizedBox(height: 8.h),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 10.w,
                    vertical: 4.h,
                  ),
                  decoration: BoxDecoration(
                    color: AppUi.selectedFill,
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    _prettyRole(role),
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryColor,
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

  /// "EMPLOYEE" → "Employee", "COMPANY_ADMIN" → "Company admin".
  static String _prettyRole(String role) {
    final r = role.replaceAll('_', ' ').trim().toLowerCase();
    if (r.isEmpty) return role;
    return r[0].toUpperCase() + r.substring(1);
  }
}

/// Native name of a supported app language, for the Language row.
String languageDisplayName(Locale locale) {
  switch (locale.languageCode) {
    case 'de':
      return 'Deutsch';
    case 'es':
      return 'Español';
    case 'nl':
      return 'Nederlands';
    default:
      return 'English';
  }
}
