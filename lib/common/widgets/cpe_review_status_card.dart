import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/common/widgets/primary_button.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/models/analysis/cpe_review.dart';
import 'package:posture_detector_app/provider/report.dart';
import 'package:posture_detector_app/utils/date_helper.dart';

/// Selective CPE review, employee side: a calm note when a low-risk result
/// was released without a professional review (with a button to ask for one),
/// or when the employee has asked for a review. Renders nothing when the
/// server sent no review state.
class CpeReviewStatusCard extends ConsumerStatefulWidget {
  final EmployeeCpeReview? review;
  const CpeReviewStatusCard({super.key, required this.review});

  /// Whether the card has anything to show for [review].
  static bool shows(EmployeeCpeReview? review) => review?.hasStatus ?? false;

  @override
  ConsumerState<CpeReviewStatusCard> createState() =>
      _CpeReviewStatusCardState();
}

class _CpeReviewStatusCardState extends ConsumerState<CpeReviewStatusCard> {
  bool _sending = false;

  Future<void> _request() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _RequestReviewDialog(),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _sending = true);
    await ref.read(reportNotifierProvider.notifier).requestReview();
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    if (review == null || !review.hasStatus) return const SizedBox.shrink();
    final loc = AppLocalizations.of(context)!;

    final requested = review.reviewRequested;
    final title = requested ? loc.cpeRevRequestedTitle : loc.cpeRevReleasedTitle;
    final body = requested
        ? loc.cpeRevRequestedBody(prettyDate(review.reviewRequestedAt))
        : loc.cpeRevReleasedBody;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: AppColors.onBoardingSurface,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                requested
                    ? Icons.schedule_rounded
                    : Icons.verified_user_outlined,
                size: 22.sp,
                color: requested ? AppColors.primaryColor : AppColors.green,
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!requested && review.reviewRequestAvailable) ...[
            SizedBox(height: 12.h),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _sending ? null : _request,
                icon: _sending
                    ? SizedBox(
                        width: 14.sp,
                        height: 14.sp,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.support_agent_rounded, size: 16.sp),
                label: Text(
                  loc.cpeRevRequestButton,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryColor,
                  side: BorderSide(
                    color: AppColors.primaryColor.withValues(alpha: 0.4),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.w,
                    vertical: 8.h,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Request a professional review?" — pops true when confirmed.
class _RequestReviewDialog extends StatelessWidget {
  const _RequestReviewDialog();

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return AlertDialog(
      backgroundColor: AppColors.onBoardingSurface,
      shape: OutlineInputBorder(borderRadius: BorderRadius.circular(20.r)),
      title: Text(
        loc.cpeRevRequestDialogTitle,
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18.sp),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            loc.cpeRevRequestDialogBody,
            style: TextStyle(fontSize: 14.sp, color: AppColors.secondaryText),
          ),
          SizedBox(height: 20.h),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  height: 46.h,
                  onTap: () => Navigator.of(context).pop(false),
                  text: loc.cancel,
                  backgroundColor: AppColors.greyDeemed,
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: PrimaryButton(
                  height: 46.h,
                  onTap: () => Navigator.of(context).pop(true),
                  text: loc.cpeRevRequestConfirm,
                  backgroundColor: AppColors.primaryColor,
                  textColor: AppColors.onBoardingSurface,
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
