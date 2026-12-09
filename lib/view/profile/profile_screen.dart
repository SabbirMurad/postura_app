import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/provider/locale_provider.dart';
import 'package:posture_detector_app/routes.dart';
import 'package:posture_detector_app/provider/author.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/common/dialogs/logout_confirm_dialog.dart';
import 'package:posture_detector_app/common/widgets/settings_group.dart';
import 'package:posture_detector_app/gen/assets.gen.dart';
import 'package:posture_detector_app/firebase/firebase_api.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context)!;
    final profile = ref.watch(authorNotifierProvider).value;
    final locale = ref.watch(localeProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 32.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // EN: "Settings"
              Text(
                loc.settings,
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: AppColors.text,
                ),
              ),
              SizedBox(height: 16.h),
              ProfileHeaderCard(
                name: profile?.fullName ?? loc.userFallbackName,
                role: profile?.role ?? loc.role,
                email: profile?.email,
              ),
              SizedBox(height: 24.h),
              SettingsGroup(
                title: loc.settingsGroupAccount,
                children: [
                  SettingsRow(
                    iconPath: Assets.icons.auth.person.path,
                    tint: AppColors.primaryColor,
                    // EN: "Account Settings"
                    title: loc.accountSettings,
                    onTap: () => context.push(AppRoute.businessAccountSettings),
                  ),
                  // Shows the unread count, kept current by PushService.
                  ValueListenableBuilder<int>(
                    valueListenable: unread_notifications,
                    builder: (context, unread, _) => SettingsRow(
                      iconPath: Assets.icons.general.notification.path,
                      tint: const Color(0xFFE8912D),
                      // EN: "Notifications"
                      title: loc.notifications,
                      value: unread > 0 ? '$unread' : null,
                      onTap: () => context.push(AppRoute.notifications),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              SettingsGroup(
                title: loc.settingsGroupLearning,
                children: [
                  SettingsRow(
                    iconPath: Assets.icons.general.learning.path,
                    tint: const Color(0xFF7C5CDB),
                    // EN: "E-Learning"
                    title: loc.elearning,
                    onTap: () => context.push(AppRoute.elearning),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              SettingsGroup(
                title: loc.settingsGroupPreferences,
                children: [
                  SettingsRow(
                    iconPath: Assets.icons.general.language.path,
                    tint: const Color(0xFF1A9E8F),
                    // EN: "Language"
                    title: loc.language,
                    value: languageDisplayName(locale),
                    onTap: () => context.push(AppRoute.businessLanguage),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              SettingsGroup(
                title: loc.settingsGroupAbout,
                children: [
                  SettingsRow(
                    iconPath: Assets.icons.general.policy.path,
                    tint: const Color(0xFF5B6B82),
                    // EN: "Privacy & Policy"
                    title: loc.privacyPolicy,
                    onTap: () => context.push(AppRoute.privacyPolicy),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              SettingsGroup(
                children: [
                  SettingsRow(
                    iconPath: Assets.icons.general.logout.path,
                    // EN: "Logout"
                    title: loc.logout,
                    destructive: true,
                    onTap: () => showLogoutConfirmDialog(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
