import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/firebase/firebase_api.dart';
import 'package:posture_detector_app/gen/assets.gen.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';

import 'package:posture_detector_app/view/cpe/home_screen_cpe.dart';
import 'package:posture_detector_app/view/cpe/setting_screen_cpe.dart';

class BottomNavCPE extends StatefulWidget {
  const BottomNavCPE({super.key});

  @override
  State<BottomNavCPE> createState() => _BottomNavCPEState();
}

class _BottomNavCPEState extends State<BottomNavCPE> {
  int currentIndex = 0;
  List<Widget> pages = [HomeScreenCPE(), SettingScreenCPE()];

  @override
  void initState() {
    super.initState();
    // Opens a notification tapped before home was shown; refreshes the badge.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => PushService.instance.home_ready(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Scaffold(
      body: pages[currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: currentIndex,
        backgroundColor: AppColors.onBoardingSurface,
        unselectedItemColor: AppColors.text,
        type: BottomNavigationBarType.fixed,
        onTap: (value) {
          setState(() {
            currentIndex = value;
          });
        },
        selectedItemColor: AppColors.primaryColor,
        unselectedFontSize: 13.sp,
        selectedFontSize: 13.sp,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w400),
        items: [
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.home.svg(width: 24.h, height: 24.h),
            ),
            label: loc.home,
            activeIcon: Padding(
              padding: EdgeInsets.symmetric(vertical: 4.h),
              child: Assets.icons.nav.homeFilled.svg(
                width: 24.h,
                height: 24.h,
                colorFilter: ColorFilter.mode(AppColors.primaryColor, BlendMode.srcIn),
              ),
            ),
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.settings.svg(width: 24.h, height: 24.h),
            ),
            activeIcon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.settingsFilled.svg(
                width: 24.h,
                height: 24.h,
                colorFilter: ColorFilter.mode(AppColors.primaryColor, BlendMode.srcIn),
              ),
            ),
            label: loc.settings,
          ),
        ],
      ),
    );
  }
}
