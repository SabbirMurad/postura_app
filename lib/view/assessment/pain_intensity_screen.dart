import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_detector_app/common/widgets/app_top_section.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/common/widgets/primary_button.dart';
import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/provider/assessment.dart';
import 'package:posture_detector_app/routes.dart';

class PainIntensityScreen extends ConsumerWidget {
  const PainIntensityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = AppLocalizations.of(context)!;
    final assessment = ref.watch(assessmentNotifierProvider);
    final notifier = ref.read(assessmentNotifierProvider.notifier);

    Color intensityColor(int value) {
      if (value <= 3) return AppColors.green;
      if (value <= 6) return AppColors.warning;
      return AppColors.red;
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: 12.h),
                // EN: painIntensity = "Pain Intensity", painIntensitySubtitle = "Rate the pain intensity for each region"
                AppTopSection(
                  title: loc.painIntensity,
                  subtitle: loc.painIntensitySubtitle,
                ),
                ListView.separated(
                  clipBehavior: Clip.none,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  shrinkWrap: true,
                  separatorBuilder: (_, __) => SizedBox(height: 12.h),
                  itemCount: assessment.selectedBodyRegions.length,
                  itemBuilder: (context, index) {
                    final region = assessment.selectedBodyRegions
                        .toList()[index];
                    final value = assessment.painIntensity[region] ?? 1;

                    return AppCard(
                      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 6.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                region.label,
                                style: TextStyle(
                                  color: AppColors.text,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              ValueBadge(
                                text: '$value / 10',
                                color: intensityColor(value.toInt()),
                              ),
                            ],
                          ),
                          SizedBox(height: 6.h),
                          Slider(
                            value: (assessment.painIntensity[region] ?? 1)
                                .toDouble(),
                            min: 1,
                            max: 10,
                            divisions: 9,
                            activeColor: intensityColor(value.toInt()),
                            inactiveColor: const Color(0xFFE3E8EF),
                            onChanged: (value) {
                              notifier.setPainForRegion(region, value.round());
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),

                SizedBox(height: 80.h),
              ],
            ),
          ),
        ),
      ),
      bottomSheet: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 25.h, horizontal: 20.w),
          child: PrimaryButton(
            onTap: () => context.push(AppRoute.employeePainDurationScreen),
            // EN: "Continue"
            text: loc.continueButton,
            backgroundColor: AppColors.primaryColor,
            textStyle: TextStyle(
              color: AppColors.surface,
              fontSize: 16.sp,
              fontWeight: FontWeight.w500,
            ),
            borderRadius: BorderRadius.circular(14.r),
          ),
        ),
      ),
    );
  }
}
