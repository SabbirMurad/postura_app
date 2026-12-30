import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:posture_detector_app/common/widgets/app_top_section.dart';
import 'package:posture_detector_app/common/widgets/primary_button.dart';
import 'package:posture_detector_app/common/widgets/selection_chip.dart';
import 'package:posture_detector_app/common/widgets/ui_kit.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/models/assessment/workstation_answers.dart';
import 'package:posture_detector_app/provider/assessment.dart';
import 'package:posture_detector_app/routes.dart';

/// Pre-camera ROSA checklist covering the items the camera can't see
/// (adjustability, glare, phone use, duration). Armrest width and wrist
/// deviation are asked only when a front-view photo can't be taken. Writes a [WorkstationAnswers]
/// to the assessment provider, then continues to the optional-symptom step.
///
/// The employee can instead leave the checklist to their ergonomist: then only
/// the front-photo question is asked and the scan is sent as photos only
/// ([AssessmentMode.ergonomist]). The ergonomist answers the same checklist
/// from their review: pass [reviewFrontPhotoAvailable] (whether the scan has a
/// front photo) and the screen pops with a [ChecklistAnswers] instead.
///
/// Positive phrasing in the UI ("Chair height is adjustable") is inverted into
/// the ROSA-style negative modifier stored on [WorkstationAnswers].
class WorkstationQuestionnaireScreen extends ConsumerStatefulWidget {
  const WorkstationQuestionnaireScreen({
    super.key,
    this.reviewFrontPhotoAvailable,
    this.initialAnswers,
  });

  /// Non-null when an ergonomist is answering for a photos-only scan.
  final bool? reviewFrontPhotoAvailable;

  /// The ergonomist's earlier answers, when they reopen the checklist to edit.
  final ChecklistAnswers? initialAnswers;

  @override
  ConsumerState<WorkstationQuestionnaireScreen> createState() =>
      _WorkstationQuestionnaireScreenState();
}

class _WorkstationQuestionnaireScreenState
    extends ConsumerState<WorkstationQuestionnaireScreen> {
  bool get _isReview => widget.reviewFrontPhotoAvailable != null;

  // Who answers the checklist — asked of the employee only.
  AssessmentMode _answeredBy = AssessmentMode.employee;
  bool get _photosOnly =>
      !_isReview && _answeredBy == AssessmentMode.ergonomist;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialAnswers;
    if (initial != null) _restore(initial);
    if (_isReview) _frontPhotoAvailable = widget.reviewFrontPhotoAvailable!;
  }

  /// The inverse of [_answers]: puts saved answers back into the form.
  void _restore(ChecklistAnswers c) {
    final a = c.answers;
    _frontPhotoAvailable = a.frontPhotoAvailable;
    _screenSetup = a.screenSetup;
    _armrestTooWide = a.armrestTooWide;
    _wristDeviation = a.keyboardDeviation;
    _chairHeightAdjustable = !a.chairHeightNonAdjustable;
    _enoughUnderDeskSpace = !a.insufficientUnderDeskSpace;
    _seatDepthFit = a.seatDepthFit;
    _seatPanAdjustable = !a.seatPanNonAdjustable;
    _chairHasArmrests = a.chairHasArmrests;
    _armrestAdjustable = !a.armrestNonAdjustable;
    _armrestHardDamaged = a.armrestHardDamaged;
    _usesArmrests = a.usesArmrests ?? true;
    _backrestAdjustable = !a.backrestNonAdjustable;
    _workSurfaceTooHigh = a.workSurfaceTooHigh;
    _lumbarSupport = a.lumbarSupport;
    _usableBackrest = a.usableBackrest;
    _feetSupported = a.feetSupported;
    _elbowsSupported = a.elbowsSupported;
    _monitorAdjustable = !a.monitorNonAdjustable;
    _monitorHeightDirection = a.monitorHeightDirection;
    _neckTwistOver30 = a.neckTwistOver30;
    _monitorTooFar = a.monitorTooFar;
    _screenGlare = a.screenGlare;
    _hasDocumentHolder = !a.noDocumentHolder;
    _phoneUsage = a.phoneUsage;
    _phoneCradleNeckShoulder = a.phoneCradleNeckShoulder;
    _hasHandsFreeOption = !a.noHandsFreeOption;
    _phoneCradleSupplemental = c.phoneCradle;
    _handsFreeAvailableSupplemental = c.handsFreeAvailable;
    _mouseKeyboardDifferentSurfaces = a.mouseKeyboardDifferentSurfaces;
    _mousePinchGrip = a.mousePinchGrip;
    _mousePalmrest = a.mousePalmrest;
    _mouseAdjustable = !a.mouseNonAdjustable;
    _mouseTooFar = a.mouseTooFar;
    _keyboardTooHigh = a.keyboardTooHigh;
    _reachingOverhead = a.reachingOverhead;
    _keyboardPlatformAdjustable = !a.keyboardPlatformNonAdjustable;
    _deskDuration = a.deskDuration;
  }

  // Front photo — when it can't be taken, the two front-view measurements
  // (armrests too wide, wrist deviation) are asked as questions instead.
  bool _frontPhotoAvailable = true;
  bool _armrestTooWide = false;
  bool _wristDeviation = false;

  // "What do you work on?" Asked in every mode (the camera needs it even for a
  // photos-only scan); no default, so it must be answered.
  ScreenSetup? _screenSetup;

  // Section A — Chair
  bool _chairHeightAdjustable = true;
  bool _enoughUnderDeskSpace = true;
  SeatDepthFit _seatDepthFit = SeatDepthFit.ok;
  bool _seatPanAdjustable = false;
  // When false, the armrest questions are hidden and not submitted.
  bool _chairHasArmrests = true;
  bool _armrestAdjustable = true;
  bool _armrestHardDamaged = false;
  bool _usesArmrests = true;
  bool _backrestAdjustable = true;
  bool _workSurfaceTooHigh = false;
  bool _lumbarSupport = true;
  bool _usableBackrest = true;
  bool _feetSupported = true;
  bool _elbowsSupported = true;

  // Section B — Monitor & Telephone
  bool _monitorAdjustable = true;
  MonitorHeightDirection _monitorHeightDirection =
      MonitorHeightDirection.atEyeLevel;
  bool _neckTwistOver30 = false;
  bool _monitorTooFar = false;
  bool _screenGlare = false;
  bool _hasDocumentHolder = false;
  // When "Don't use", the cradle and hands-free questions (the ROSA ones and
  // the two supplemental ones below) are hidden, reset and not submitted.
  PhoneUsage _phoneUsage = PhoneUsage.none;
  bool _phoneCradleNeckShoulder = false;
  bool _hasHandsFreeOption = true;
  bool get _usesPhone => _phoneUsage != PhoneUsage.none;

  // Supplemental CPE findings — never affect ROSA scoring or the workstation
  // checklist, submitted as a fully separate payload. Only surfaced in the
  // Action Report's "Supplemental CPE Findings" section.
  bool _phoneCradleSupplemental = false;
  bool _handsFreeAvailableSupplemental = true;
  // What is submitted: without a desk phone the neutral answers (no cradling,
  // hands-free available), so neither supplemental finding is raised.
  bool get _phoneCradleSubmitted => _usesPhone && _phoneCradleSupplemental;
  bool get _handsFreeSubmitted =>
      !_usesPhone || _handsFreeAvailableSupplemental;

  // Section C — Mouse & Keyboard
  bool _mouseKeyboardDifferentSurfaces = false;
  bool _mousePinchGrip = false;
  bool _mousePalmrest = false;
  bool _mouseAdjustable = true;
  bool _mouseTooFar = false;
  bool _keyboardTooHigh = false;
  bool _reachingOverhead = false;
  bool _keyboardPlatformAdjustable = false;

  // Duration
  DeskDuration _deskDuration = DeskDuration.medium;

  WorkstationAnswers _answers() => WorkstationAnswers(
    frontPhotoAvailable: _frontPhotoAvailable,
    screenSetup: _screenSetup,
    // Only answered when there's no front photo; otherwise the camera
    // measures these and the native scorer overrides them.
    armrestTooWide:
        _chairHasArmrests && !_frontPhotoAvailable && _armrestTooWide,
    keyboardDeviation: !_frontPhotoAvailable && _wristDeviation,
    chairHeightNonAdjustable: !_chairHeightAdjustable,
    insufficientUnderDeskSpace: !_enoughUnderDeskSpace,
    seatDepthFit: _seatDepthFit,
    seatPanNonAdjustable: !_seatPanAdjustable,
    chairHasArmrests: _chairHasArmrests,
    armrestNonAdjustable: _chairHasArmrests && !_armrestAdjustable,
    armrestHardDamaged: _chairHasArmrests && _armrestHardDamaged,
    usesArmrests: _chairHasArmrests ? _usesArmrests : null,
    backrestNonAdjustable: !_backrestAdjustable,
    workSurfaceTooHigh: _workSurfaceTooHigh,
    lumbarSupport: _lumbarSupport,
    feetSupported: _feetSupported,
    usableBackrest: _usableBackrest,
    // Without armrests the armrest score is already 2, so this answer
    // can't change it; it isn't asked then.
    elbowsSupported: !_chairHasArmrests || _elbowsSupported,
    monitorNonAdjustable: !_monitorAdjustable,
    neckTwistOver30: _neckTwistOver30,
    monitorTooFar: _monitorTooFar,
    screenGlare: _screenGlare,
    noDocumentHolder: !_hasDocumentHolder,
    phoneUsage: _phoneUsage,
    // Hidden when no desk phone is used: then never submitted as a problem.
    phoneCradleNeckShoulder: _usesPhone && _phoneCradleNeckShoulder,
    noHandsFreeOption: _usesPhone && !_hasHandsFreeOption,
    monitorHeightDirection: _monitorHeightDirection,
    mouseKeyboardDifferentSurfaces: _mouseKeyboardDifferentSurfaces,
    mousePinchGrip: _mousePinchGrip,
    mousePalmrest: _mousePalmrest,
    mouseNonAdjustable: !_mouseAdjustable,
    mouseTooFar: _mouseTooFar,
    keyboardTooHigh: _keyboardTooHigh,
    reachingOverhead: _reachingOverhead,
    keyboardPlatformNonAdjustable: !_keyboardPlatformAdjustable,
    deskDuration: _deskDuration,
  );

  void _continue() {
    if (_screenSetup == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.asmScreenSetupRequired),
        ),
      );
      return;
    }
    if (_isReview) {
      Navigator.of(context).pop(
        ChecklistAnswers(
          answers: _answers(),
          phoneCradle: _phoneCradleSubmitted,
          handsFreeAvailable: _handsFreeSubmitted,
        ),
      );
      return;
    }

    final notifier = ref.read(assessmentNotifierProvider.notifier);
    notifier.setAssessmentMode(_answeredBy);
    if (_photosOnly) {
      // Only the front-photo answer is needed now: it decides whether the
      // camera takes the front shot.
      notifier.setWorkstationAnswers(
        WorkstationAnswers(
          frontPhotoAvailable: _frontPhotoAvailable,
          screenSetup: _screenSetup,
        ),
      );
    } else {
      notifier.setWorkstationAnswers(_answers());
      notifier.setSupplementalPhoneFindings(
        phoneCradle: _phoneCradleSubmitted,
        handsFreeAvailable: _handsFreeSubmitted,
      );
    }
    context.push(AppRoute.employeeOptionalSymptom);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    // Running question number across the whole checklist; the conditional
    // phone block renumbers what follows it, which is what we want.
    var q = 0;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w),
          child: ListView(
            padding: EdgeInsets.only(top: 12.h, bottom: 96.h),
            children: [
              AppTopSection(
                title: _isReview
                    ? loc.workstationQuestions
                    : loc.yourWorkstation,
                subtitle: _isReview
                    ? loc.workstationReviewSubtitle
                    : loc.workstationSubtitle,
              ),
              SizedBox(height: 24.h),

              if (!_isReview) ...[
                _SectionHeader(loc.workstationQuestions),
                QuestionCard(
                  number: ++q,
                  label: loc.whoAnswersWorkstationQuestions,
                  answer: SegmentedPills<AssessmentMode>(
                    expand: true,
                    segments: {
                      AssessmentMode.employee: loc.illAnswerThem,
                      AssessmentMode.ergonomist: loc.myErgonomistWillAnswer,
                    },
                    selected: _answeredBy,
                    onChanged: (v) => setState(() => _answeredBy = v),
                  ),
                ),
                if (_photosOnly)
                  Container(
                    margin: EdgeInsets.only(bottom: 10.h),
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: AppUi.selectedFill,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18.sp,
                          color: AppColors.primaryColor,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            loc.photosOnlyExplanation,
                            style: TextStyle(
                              fontSize: 13.sp,
                              height: 1.4,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(height: 8.h),

                _SectionHeader(loc.asmSectionFrontPhoto),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionFrontPhotoPossible,
                  _frontPhotoAvailable,
                  (v) => setState(() => _frontPhotoAvailable = v),
                ),
              ],

              _SectionHeader(loc.asmSectionScreen),
              QuestionCard(
                number: ++q,
                label: loc.asmQuestionScreenSetup,
                answer: _Segments<ScreenSetup>(
                  segments: {
                    ScreenSetup.laptop: loc.asmScreenLaptop,
                    ScreenSetup.laptopMonitor: loc.asmScreenLaptopMonitor,
                    ScreenSetup.monitor: loc.asmScreenMonitor,
                    ScreenSetup.twoMonitors: loc.asmScreenTwoMonitors,
                  },
                  selected: _screenSetup,
                  onChanged: (v) => setState(() => _screenSetup = v),
                ),
              ),

              if (!_photosOnly) ...[
                _SectionHeader(loc.asmSectionChair),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionChairHeightAdjustable,
                  _chairHeightAdjustable,
                  (v) => setState(() => _chairHeightAdjustable = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionUnderDeskSpace,
                  _enoughUnderDeskSpace,
                  (v) => setState(() => _enoughUnderDeskSpace = v),
                ),
                QuestionCard(
                  number: ++q,
                  label: loc.asmQuestionSeatPanDepth,
                  answer: _Segments<SeatDepthFit>(
                    segments: {
                      SeatDepthFit.ok: loc.asmSeatDepthOk,
                      SeatDepthFit.tooLong: loc.asmSeatDepthTooLong,
                      SeatDepthFit.tooShort: loc.asmSeatDepthTooShort,
                    },
                    selected: _seatDepthFit,
                    onChanged: (v) => setState(() => _seatDepthFit = v),
                  ),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionSeatPanAdjustable,
                  _seatPanAdjustable,
                  (v) => setState(() => _seatPanAdjustable = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.chairHasArmrests,
                  _chairHasArmrests,
                  (v) => setState(() => _chairHasArmrests = v),
                ),
                if (_chairHasArmrests) ...[
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionArmrestsAdjustable,
                    _armrestAdjustable,
                    (v) => setState(() => _armrestAdjustable = v),
                  ),
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionArmrestHardDamaged,
                    _armrestHardDamaged,
                    (v) => setState(() => _armrestHardDamaged = v),
                  ),
                  // Action/Equipment Report only — does not affect ROSA.
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionUsesArmrests,
                    _usesArmrests,
                    (v) => setState(() => _usesArmrests = v),
                  ),
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionElbowsSupported,
                    _elbowsSupported,
                    (v) => setState(() => _elbowsSupported = v),
                  ),
                  if (!_frontPhotoAvailable)
                    _BoolQuestion(
                      ++q,
                      loc.asmQuestionArmrestsTooWide,
                      _armrestTooWide,
                      (v) => setState(() => _armrestTooWide = v),
                    ),
                ],
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionBackrestAdjustable,
                  _backrestAdjustable,
                  (v) => setState(() => _backrestAdjustable = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionUsableBackrest,
                  _usableBackrest,
                  (v) => setState(() => _usableBackrest = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionLumbarSupport,
                  _lumbarSupport,
                  (v) => setState(() => _lumbarSupport = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionFeetSupported,
                  _feetSupported,
                  (v) => setState(() => _feetSupported = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionWorkSurfaceTooHigh,
                  _workSurfaceTooHigh,
                  (v) => setState(() => _workSurfaceTooHigh = v),
                ),

                _SectionHeader(loc.asmSectionMonitorPhone),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMonitorAdjustable,
                  _monitorAdjustable,
                  (v) => setState(() => _monitorAdjustable = v),
                ),
                QuestionCard(
                  number: ++q,
                  label: loc.asmQuestionMonitorTopVsEyeLevel,
                  answer: _Segments<MonitorHeightDirection>(
                    segments: {
                      MonitorHeightDirection.below: loc.asmMonitorBelow,
                      MonitorHeightDirection.atEyeLevel:
                          loc.asmMonitorAtEyeLevel,
                      MonitorHeightDirection.above: loc.asmMonitorAbove,
                    },
                    selected: _monitorHeightDirection,
                    onChanged: (v) =>
                        setState(() => _monitorHeightDirection = v),
                  ),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionNeckTurn,
                  _neckTwistOver30,
                  (v) => setState(() => _neckTwistOver30 = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMonitorTooFar,
                  _monitorTooFar,
                  (v) => setState(() => _monitorTooFar = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionScreenGlare,
                  _screenGlare,
                  (v) => setState(() => _screenGlare = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionDocumentHolder,
                  _hasDocumentHolder,
                  (v) => setState(() => _hasDocumentHolder = v),
                ),
                QuestionCard(
                  number: ++q,
                  label: loc.asmQuestionDeskPhoneUsage,
                  answer: _Segments<PhoneUsage>(
                    segments: {
                      PhoneUsage.none: loc.asmPhoneDontUse,
                      PhoneUsage.headsetOrOneHand: loc.asmPhoneHeadsetOneHand,
                      PhoneUsage.reachFar: loc.asmPhoneReachFar,
                    },
                    selected: _phoneUsage,
                    onChanged: (v) => setState(() {
                      _phoneUsage = v;
                      if (!_usesPhone) {
                        _phoneCradleNeckShoulder = false;
                        _hasHandsFreeOption = true;
                        _phoneCradleSupplemental = false;
                        _handsFreeAvailableSupplemental = true;
                      }
                    }),
                  ),
                ),
                if (_usesPhone) ...[
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionPhoneCradle,
                    _phoneCradleNeckShoulder,
                    (v) => setState(() => _phoneCradleNeckShoulder = v),
                  ),
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionHandsFreeOption,
                    _hasHandsFreeOption,
                    (v) => setState(() => _hasHandsFreeOption = v),
                  ),
                  // Supplemental — informational only, never affects ROSA
                  // scoring. Only asked of someone who uses a desk phone.
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionPhoneCradleSupplemental,
                    _phoneCradleSupplemental,
                    (v) => setState(() => _phoneCradleSupplemental = v),
                  ),
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionHandsFreeSupplemental,
                    _handsFreeAvailableSupplemental,
                    (v) => setState(() => _handsFreeAvailableSupplemental = v),
                  ),
                ],

                _SectionHeader(loc.asmSectionMouseKeyboard),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMouseKeyboardDifferentSurfaces,
                  _mouseKeyboardDifferentSurfaces,
                  (v) => setState(() => _mouseKeyboardDifferentSurfaces = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMousePinchGrip,
                  _mousePinchGrip,
                  (v) => setState(() => _mousePinchGrip = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMousePalmRest,
                  _mousePalmrest,
                  (v) => setState(() => _mousePalmrest = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMouseAdjustable,
                  _mouseAdjustable,
                  (v) => setState(() => _mouseAdjustable = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionMouseTooFar,
                  _mouseTooFar,
                  (v) => setState(() => _mouseTooFar = v),
                ),
                if (!_frontPhotoAvailable)
                  _BoolQuestion(
                    ++q,
                    loc.asmQuestionWristDeviation,
                    _wristDeviation,
                    (v) => setState(() => _wristDeviation = v),
                  ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionKeyboardTooHigh,
                  _keyboardTooHigh,
                  (v) => setState(() => _keyboardTooHigh = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionReachingOverhead,
                  _reachingOverhead,
                  (v) => setState(() => _reachingOverhead = v),
                ),
                _BoolQuestion(
                  ++q,
                  loc.asmQuestionKeyboardPlatformAdjustable,
                  _keyboardPlatformAdjustable,
                  (v) => setState(() => _keyboardPlatformAdjustable = v),
                ),

                _SectionHeader(loc.asmSectionDailyDuration),
                QuestionCard(
                  number: ++q,
                  label: loc.asmQuestionContinuousDeskTime,
                  answer: _Segments<DeskDuration>(
                    segments: {
                      DeskDuration.short: loc.asmDeskDurationUnder30Min,
                      DeskDuration.medium: loc.asmDeskDuration30To60Min,
                      DeskDuration.long: loc.asmDeskDurationOver1Hour,
                    },
                    selected: _deskDuration,
                    onChanged: (v) => setState(() => _deskDuration = v),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomSheet: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: 20.h, left: 20.w, right: 20.w),
          child: PrimaryButton(
            onTap: _continue,
            text: _isReview ? loc.saveAnswers : loc.continueButton,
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

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 18.h, bottom: 10.h, left: 2.w),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12.sp,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.primaryColor,
        ),
      ),
    );
  }
}

/// Numbered yes/no question — the two answers are pill chips, matching the
/// chip pickers used elsewhere in the assessment flow.
class _BoolQuestion extends StatelessWidget {
  final int number;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _BoolQuestion(this.number, this.label, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return QuestionCard(
      number: number,
      label: label,
      answer: YesNoPills(
        value: value,
        onChanged: onChanged,
        yes: loc.yes,
        no: loc.asmNo,
      ),
    );
  }
}

class _Segments<T> extends StatelessWidget {
  final Map<T, String> segments;
  // Null: nothing chosen yet (only for questions without a default).
  final T? selected;
  final ValueChanged<T> onChanged;
  const _Segments({
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8.w,
      runSpacing: 8.w,
      children: segments.entries.map((e) {
        return GestureDetector(
          onTap: () => onChanged(e.key),
          child: SelectionChip(title: e.value, selected: e.key == selected),
        );
      }).toList(),
    );
  }
}
