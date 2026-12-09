import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/firebase/firebase_api.dart';
import 'package:posture_detector_app/view/equipment/equipment_screen.dart';
import 'package:posture_detector_app/view/home/home_screen.dart';
import 'package:posture_detector_app/view/profile/profile_screen.dart';
import 'package:posture_detector_app/view/scan/scan_business_screen.dart';
import 'package:posture_detector_app/view/exercises/exercise_screen.dart';

import 'package:posture_detector_app/gen/assets.gen.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';

class BottomNavBusiness extends StatefulWidget {
  const BottomNavBusiness({super.key});

  @override
  State<BottomNavBusiness> createState() => _BottomNavState();
}

class _BottomNavState extends State<BottomNavBusiness> {
  int currentIndex = 0;
  List<Widget> pages = [
    HomeScreenBusiness(),
    ExerciseBusinessScreen(),
    EquipmentScreenBusiness(
      canSendListToCompany: false,
      dashboardButton: false,
      backButton: false,
    ),
    ScanBusinessScreen(),
    ProfileScreen(),
  ];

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
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.exercise.svg(width: 24.h, height: 24.h),
            ),
            label: loc.exercise,
            activeIcon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.exerciseFilled.svg(
                width: 24.h,
                height: 24.h,
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.equipment.svg(width: 24.h, height: 24.h),
            ),
            label: loc.genEquipment,
            activeIcon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.equipmentFill.svg(
                width: 24.h,
                height: 24.h,
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.cameraScan.svg(width: 24.h, height: 24.h),
            ),
            label: loc.scan,
            activeIcon: Padding(
              padding: EdgeInsets.only(top: 4.h, bottom: 5.h),
              child: Assets.icons.nav.cameraScanFilled.svg(
                width: 24.h,
                height: 24.h,
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor,
                  BlendMode.srcIn,
                ),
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
                colorFilter: ColorFilter.mode(
                  AppColors.primaryColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
            label: loc.settings,
          ),
        ],
      ),
    );
  }
}

class NavItem extends StatelessWidget {
  final String label;

  const NavItem({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(color: AppColors.secondaryText, fontSize: 13.sp),
        ),
        SizedBox(height: 2.h,),
        
      ],
    );
  }
}
