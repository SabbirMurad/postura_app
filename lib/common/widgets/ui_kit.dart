import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/constants/colors.dart';

/// Shared surface tokens so cards, chips and inputs look the same everywhere.
class AppUi {
  AppUi._();

  static const Color cardBorder = Color(0xFFE6EAF0);
  static const Color chipBorder = Color(0xFFDDE2EA);
  static const Color selectedFill = Color(0xFFEAF3FD);
  static const Color mutedTrack = Color(0xFFEEF1F5);

  static List<BoxShadow> get softShadow => const [
    BoxShadow(color: Color(0x0F101828), blurRadius: 14, offset: Offset(0, 4)),
  ];

  static BoxDecoration card({Color color = Colors.white, double? radius}) =>
      BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius ?? 16.r),
        border: Border.all(color: cardBorder),
        boxShadow: softShadow,
      );
}

/// White rounded card with a hairline border and a soft shadow.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color color;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding ?? EdgeInsets.all(16.w),
      decoration: AppUi.card(color: color),
      child: child,
    );
  }
}

/// Small coloured pill showing a value such as "6 / 10".
class ValueBadge extends StatelessWidget {
  final String text;
  final Color color;

  const ValueBadge({
    super.key,
    required this.text,
    this.color = AppColors.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: darken(color, 0.1),
          fontSize: 13.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Two or more options in a grey track; the chosen one is a white raised pill.
class SegmentedPills<T> extends StatelessWidget {
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool expand;

  const SegmentedPills({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = segments.entries.map((e) {
      final isSelected = e.key == selected;
      final pill = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(e.key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10.r),
          ),
          alignment: expand ? Alignment.center : null,
          child: Text(
            e.value,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.secondaryText,
            ),
          ),
        ),
      );
      return expand ? Expanded(child: pill) : pill;
    }).toList();

    return Container(
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: AppUi.mutedTrack,
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: items,
      ),
    );
  }
}

/// Small circled question number.
class NumberDot extends StatelessWidget {
  final int number;
  const NumberDot(this.number, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24.w,
      height: 24.w,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppUi.selectedFill,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: TextStyle(
          fontSize: 12.sp,
          fontWeight: FontWeight.w700,
          color: AppColors.primaryColor,
        ),
      ),
    );
  }
}

/// A numbered question in a card, with its answer control underneath.
class QuestionCard extends StatelessWidget {
  final int? number;
  final String label;
  final Widget answer;
  final EdgeInsetsGeometry? margin;

  const QuestionCard({
    super.key,
    this.number,
    required this.label,
    required this.answer,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: margin ?? EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(14.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (number != null) ...[
                NumberDot(number!),
                SizedBox(width: 10.w),
              ],
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 2.h),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      color: AppColors.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Padding(
            padding: EdgeInsets.only(left: number != null ? 34.w : 0),
            child: answer,
          ),
        ],
      ),
    );
  }
}

/// Yes / No as a two-option segmented control.
class YesNoPills extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String yes;
  final String no;

  const YesNoPills({
    super.key,
    required this.value,
    required this.onChanged,
    required this.yes,
    required this.no,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170.w,
      child: SegmentedPills<bool>(
        segments: {true: yes, false: no},
        selected: value,
        onChanged: onChanged,
        expand: true,
      ),
    );
  }
}

/// A darker shade of [c] for text on a light tint of the same colour.
Color darken(Color c, [double amount = 0.18]) {
  final hsl = HSLColor.fromColor(c);
  return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
}
