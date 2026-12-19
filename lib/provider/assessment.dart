import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:posture_detector_app/common/widgets/custom_toast.dart';
import 'package:posture_detector_app/helpers/app_helper.dart';
import 'package:posture_detector_app/models/analysis/analysis_report.dart';
import 'package:posture_detector_app/models/analysis/capture.dart';
import 'package:posture_detector_app/models/analysis/rosa_score.dart';
import 'package:posture_detector_app/models/assessment/assessment_mode.dart';
import 'package:posture_detector_app/models/assessment/pain.dart';
import 'package:posture_detector_app/models/assessment/red_flag_screening.dart';
import 'package:posture_detector_app/models/assessment/scan_supplemental.dart';
import 'package:posture_detector_app/models/assessment/workstation_answers.dart';
import 'package:posture_detector_app/models/assessment/yellow_flag.dart';
import 'package:posture_detector_app/provider/report.dart';
import 'package:posture_detector_app/models/scan_type.dart';
import 'package:posture_detector_app/services/network/custom_http.dart';
import 'package:posture_detector_app/utils/l10n.dart';
import 'package:posture_detector_app/utils/print_helper.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:posture_detector_app/models/prepared_image.dart';
import 'package:posture_detector_app/utils/media.dart' as media;

// Re-exported so the many screens that import this provider keep naming the
// pain enums (and the ROSA models) without a separate import.
export 'package:posture_detector_app/models/assessment/assessment_mode.dart';
export 'package:posture_detector_app/models/assessment/pain.dart';
export 'package:posture_detector_app/models/assessment/red_flag_screening.dart';
export 'package:posture_detector_app/models/assessment/scan_supplemental.dart';
export 'package:posture_detector_app/models/assessment/yellow_flag.dart';
export 'package:posture_detector_app/models/analysis/rosa_score.dart';
export 'package:posture_detector_app/models/analysis/body_angles.dart';
export 'package:posture_detector_app/models/analysis/capture.dart';

part 'assessment.g.dart';

class AssessmentState {
  final Set<BodyRegion> selectedBodyRegions;
  final Map<BodyRegion, int> painIntensity;

  /// Pain duration per selected region — each region is reported independently.
  final Map<BodyRegion, PainDuration> painDuration;
  final Set<OptionalSymptom> selectedOptionalSymptoms;

  /// Yellow-flag / chronicity risk screen answers ("Work Ability & Recovery
  /// Outlook") — collected after Pain Duration, before the Workstation checklist.
  final YellowFlagAnswers yellowFlagAnswers;

  /// Medical red-flag safety screen — collected after Work Ability &
  /// Recovery Outlook, before the Workstation checklist.
  final RedFlagScreening redFlagScreening;

  /// Who answers the workstation checklist. With [AssessmentMode.ergonomist]
  /// only [WorkstationAnswers.frontPhotoAvailable] is set (it drives the
  /// capture), and the scan is sent without answers or a ROSA score.
  final AssessmentMode assessmentMode;

  /// Manual ROSA checklist answers, fed to the native PostureEngine.
  final WorkstationAnswers workstationAnswers;

  /// Height + the two supplemental phone questions. Never affects ROSA scoring
  /// — kept and submitted fully separately from [workstationAnswers].
  final ScanSupplemental scanSupplemental;

  /// The side-view shots from the capture session (image + score + angles each).
  final List<SideViewCapture> sideCaptures;

  /// The single front-view shot (image + abduction/wrist-deviation angles).
  final FrontViewCapture? frontCapture;

  const AssessmentState({
    this.selectedBodyRegions = const {},
    this.painIntensity = const {},
    this.painDuration = const {},
    this.selectedOptionalSymptoms = const {},
    this.yellowFlagAnswers = const YellowFlagAnswers(),
    this.redFlagScreening = const RedFlagScreening(),
    this.assessmentMode = AssessmentMode.employee,
    this.workstationAnswers = const WorkstationAnswers(),
    this.scanSupplemental = const ScanSupplemental(),
    this.sideCaptures = const [],
    this.frontCapture,
  });

  /// Session ROSA score — the side shots' scores averaged into one. Null until a
  /// capture completes. (Kept as a getter so screens read one score as before.)
  RosaScore? get rosaScore => sideCaptures.isEmpty
      ? null
      : RosaScore.average(sideCaptures.map((c) => c.rosaScore).toList());

  /// Representative image for the assessment — the first side shot.
  File? get capturedImage =>
      sideCaptures.isEmpty ? null : sideCaptures.first.image;

  static const Set<BodyRegion> allPainRegions = {
    BodyRegion.neck,
    BodyRegion.upperBack,
    BodyRegion.lowerBack,
    BodyRegion.leftShoulder,
    BodyRegion.rightShoulder,
    BodyRegion.leftWrist,
    BodyRegion.rightWrist,
    BodyRegion.leftElbow,
    BodyRegion.rightElbow,
    BodyRegion.leftHip,
    BodyRegion.rightHip,
    BodyRegion.leftKnee,
    BodyRegion.rightKnee,
  };

  static const Set<PainDuration> allPainDurations = {
    PainDuration.lessThan1Week,
    PainDuration.oneToFourWeeks,
    PainDuration.sixToTwelveWeeks,
    PainDuration.oneToThreeMonths,
    PainDuration.threeToSixMonths,
    PainDuration.moreThanSixMonths,
  };

  static const Set<OptionalSymptom> allOptionalSymptoms = {
    OptionalSymptom.numbness,
    OptionalSymptom.stiffness,
    OptionalSymptom.swelling,
    OptionalSymptom.reducedRange,
    OptionalSymptom.headaches,
    OptionalSymptom.eyeStrain,
    OptionalSymptom.fatigue,
  };

  AssessmentState copyWith({
    Set<BodyRegion>? selectedBodyRegions,
    Map<BodyRegion, int>? painIntensity,
    Map<BodyRegion, PainDuration>? painDuration,
    Set<OptionalSymptom>? selectedOptionalSymptoms,
    YellowFlagAnswers? yellowFlagAnswers,
    RedFlagScreening? redFlagScreening,
    AssessmentMode? assessmentMode,
    WorkstationAnswers? workstationAnswers,
    ScanSupplemental? scanSupplemental,
    List<SideViewCapture>? sideCaptures,
    FrontViewCapture? frontCapture,
  }) {
    return AssessmentState(
      selectedBodyRegions: selectedBodyRegions ?? this.selectedBodyRegions,
      painIntensity: painIntensity ?? this.painIntensity,
      painDuration: painDuration ?? this.painDuration,
      selectedOptionalSymptoms:
          selectedOptionalSymptoms ?? this.selectedOptionalSymptoms,
      yellowFlagAnswers: yellowFlagAnswers ?? this.yellowFlagAnswers,
      redFlagScreening: redFlagScreening ?? this.redFlagScreening,
      assessmentMode: assessmentMode ?? this.assessmentMode,
      workstationAnswers: workstationAnswers ?? this.workstationAnswers,
      scanSupplemental: scanSupplemental ?? this.scanSupplemental,
      sideCaptures: sideCaptures ?? this.sideCaptures,
      frontCapture: frontCapture ?? this.frontCapture,
    );
  }
}

@Riverpod(keepAlive: true)
class AssessmentNotifier extends _$AssessmentNotifier {
  @override
  // Height is pre-filled from the device, where the last scan saved it.
  AssessmentState build() => AssessmentState(
    scanSupplemental: ScanSupplemental(heightCm: AppHelper.savedHeightCm),
  );

  void toggleRegion(BodyRegion region) {
    final regions = Set<BodyRegion>.from(state.selectedBodyRegions);
    final pain = Map<BodyRegion, int>.from(state.painIntensity);
    final duration = Map<BodyRegion, PainDuration>.from(state.painDuration);

    if (regions.contains(region)) {
      regions.remove(region);
      pain.remove(region);
      duration.remove(region);
    } else {
      regions.add(region);
      pain[region] = 1;
    }

    state = state.copyWith(
      selectedBodyRegions: regions,
      painIntensity: pain,
      painDuration: duration,
    );
  }

  int getPainForRegion(BodyRegion region) => state.painIntensity[region] ?? 1;

  void setPainForRegion(BodyRegion region, int value) {
    final pain = Map<BodyRegion, int>.from(state.painIntensity);
    pain[region] = value;
    state = state.copyWith(painIntensity: pain);
  }

  PainDuration? getPainDurationForRegion(BodyRegion region) =>
      state.painDuration[region];

  void setPainDurationForRegion(BodyRegion region, PainDuration duration) {
    final durations = Map<BodyRegion, PainDuration>.from(state.painDuration);
    durations[region] = duration;
    state = state.copyWith(painDuration: durations);
  }

  /// True once every selected region has a duration — gates the Continue button.
  bool get allRegionsHaveDuration =>
      state.selectedBodyRegions.every(state.painDuration.containsKey);

  void toggleSymptom(OptionalSymptom symptom) {
    final symptoms = Set<OptionalSymptom>.from(state.selectedOptionalSymptoms);
    if (symptoms.contains(symptom)) {
      symptoms.remove(symptom);
    } else {
      symptoms.add(symptom);
    }
    state = state.copyWith(selectedOptionalSymptoms: symptoms);
  }

  void setYellowFlagAnswers(YellowFlagAnswers answers) =>
      state = state.copyWith(yellowFlagAnswers: answers);

  void setRedFlagScreening(RedFlagScreening answers) =>
      state = state.copyWith(redFlagScreening: answers);

  void setWorkstationAnswers(WorkstationAnswers answers) =>
      state = state.copyWith(workstationAnswers: answers);

  void setAssessmentMode(AssessmentMode mode) =>
      state = state.copyWith(assessmentMode: mode);

  /// Height doesn't change scan-to-scan, so it's set independently of (and
  /// earlier than) the two supplemental phone answers below.
  /// Sets the height for this scan and saves it on the device, so the next
  /// scan is pre-filled. A changed value replaces the saved one.
  void setHeightCm(double heightCm) {
    AppHelper.instance.setHeightCm(heightCm);
    _setHeightInState(heightCm);
  }

  void _setHeightInState(double heightCm) => state = state.copyWith(
    scanSupplemental: state.scanSupplemental.copyWith(heightCm: heightCm),
  );

  void setSupplementalPhoneFindings({
    required bool phoneCradle,
    required bool handsFreeAvailable,
  }) => state = state.copyWith(
    scanSupplemental: state.scanSupplemental.copyWith(
      phoneCradle: phoneCradle,
      handsFreeAvailable: handsFreeAvailable,
    ),
  );

  /// Store the captures returned by the native PostureEngine.
  ///
  /// Assigns a fresh state (not `copyWith`) so a scan with no front shot clears
  /// any previous `frontCapture` — `copyWith(frontCapture: null)` would keep the
  /// old one and the review screen would show the earlier scan's front photo.
  /// Also evicts every capture file from the image cache: the native pipeline
  /// can reuse the same file paths across scans, and `Image.file` caches decoded
  /// bytes by path, so without eviction the review screen shows the prior scan's
  /// image even though the file on disk is new.
  void setCaptures(List<SideViewCapture> side, FrontViewCapture? front) {
    for (final c in side) {
      _evictFromImageCache(c.image);
    }
    if (front != null) _evictFromImageCache(front.image);

    state = AssessmentState(
      selectedBodyRegions: state.selectedBodyRegions,
      painIntensity: state.painIntensity,
      painDuration: state.painDuration,
      selectedOptionalSymptoms: state.selectedOptionalSymptoms,
      yellowFlagAnswers: state.yellowFlagAnswers,
      redFlagScreening: state.redFlagScreening,
      assessmentMode: state.assessmentMode,
      workstationAnswers: state.workstationAnswers,
      scanSupplemental: state.scanSupplemental,
      sideCaptures: side,
      frontCapture: front,
    );
  }

  void _evictFromImageCache(File file) {
    PaintingBinding.instance.imageCache.evict(FileImage(file));
  }

  /// The phone's platform, brand, model and OS version, from the native side.
  /// Null if it can't be read: the scan is still sent without it.
  Future<Map<String, String>?> _deviceInfo() async {
    try {
      final info = await const MethodChannel('device_integrity')
          .invokeMapMethod<String, dynamic>('deviceInfo');
      if (info == null) return null;
      return info.map((k, v) => MapEntry(k, '${v ?? ''}'));
    } catch (e) {
      printLine('deviceInfo error: $e');
      return null;
    }
  }

  /// Submits the assessment. Uploads every capture image (side shots + the front
  /// shot), then posts the grouped structure.
  /// Returns true on success, false on failure.
  Future<bool> submitAnalysis(ScanType type) async {
    if (state.sideCaptures.isEmpty) {
      showCustomToast(text: l10n.mdlNoCaptureToSubmit);
      return false;
    }

    // Upload every image in one request. The /image endpoint returns ids in the
    // same order it received the parts, and Dart's MultipartRequest preserves file
    // order, so the response maps back to captures by position. Order is
    // [side_1, …, side_N, front?].
    final front = state.frontCapture;
    final files = <File>[
      ...state.sideCaptures.map((c) => c.image),
      if (front != null) front.image,
    ];
    final prepared = <PreparedImage>[];
    for (final f in files) {
      final p = PreparedImage.fromFile(f);
      p.meta = await p.get_prepare_meta();
      p.prepared = true;
      prepared.add(p);
    }

    final imageIds = await media.upload_images(
      images: prepared,
      used_at: media.AssetUsedAt.Capture,
      temporary: true,
    );
    if (imageIds == null || imageIds.length != prepared.length) {
      showCustomToast(text: l10n.mdlFailedToUploadImages);
      return false;
    }

    final sideIds = imageIds.take(state.sideCaptures.length).toList();
    final frontId = front != null ? imageIds.last : null;
    final employeeAnswered = state.assessmentMode == AssessmentMode.employee;
    final device = await _deviceInfo();

    final response = await CustomHttp.post(
      endpoint: 'assessments/scan-analyse',
      body: {
        'assessment_mode': state.assessmentMode.apiValue,
        'symptoms': state.selectedOptionalSymptoms.map((s) => s.apiValue).toList(),
        // One pain unit per selected region: { body_region, intensity, duration }.
        'pain_units': state.selectedBodyRegions
            .map(
              (r) => {
                'body_region': r.apiValue,
                'intensity': (state.painIntensity[r] ?? 0).toInt(),
                'duration': state.painDuration[r]?.apiValue ?? '',
              },
            )
            .toList(),
        // Manual ROSA checklist answers (native scorer input contract). Left
        // out of a photos-only scan: the ergonomist answers them later.
        if (employeeAnswered)
          'workstation_answers': state.workstationAnswers.toMap(),
        // Yellow-flag / chronicity screen answers — backend computes the level.
        'yellow_flag_answers': state.yellowFlagAnswers.toMap(),
        // Medical red-flag safety screening — backend computes red_flag_positive.
        'red_flag_screening': state.redFlagScreening.toMap(),
        // Height + supplemental phone questions — never affects ROSA scoring.
        'scan_supplemental': state.scanSupplemental.toMap(),
        // One ROSA score per scan (the side shots' scores averaged). A
        // photos-only scan is scored by the backend once the ergonomist answers.
        if (employeeAnswered) 'rosa_score': state.rosaScore?.toJson() ?? {},
        // Grouped captures: one entry per side shot (image + measured angles),
        // plus the single front shot (image + abduction/wrist-deviation angles).
        'side_captures': [
          for (var i = 0; i < state.sideCaptures.length; i++)
            state.sideCaptures[i].toJson(sideIds[i]),
        ],
        if (front != null && frontId != null)
          'front_capture': front.toJson(frontId),
        // Which phone took the photos (brand, model, OS version).
        if (device != null) 'device': device,
      },
    );

    printLine(response.ok);
    printLine(response.status_code);

    if (response.ok) {
      printLine('Successfully processed analysis');
      final model = AnalysisReport.fromJson(response.data);

      ref.read(reportNotifierProvider.notifier).setData(model);

      // The scan marks the user onboarded server-side; persist it locally too so
      // the splash screen routes to home (not onboarding) on the next launch.
      await AppHelper.instance.setIsonBoarding(true);

      return true;
    }

    showCustomToast(text: response.error ?? l10n.failedToProcessAnalysis);

    return false;
  }

  /// Resets for a new scan. Height never changes between scans, so it's the
  /// one piece of state carried forward — everything else starts fresh. It is
  /// taken from the device rather than the old state, so after a sign-out
  /// (which removes it) the next user is asked again.
  void reset() => state = AssessmentState(
    scanSupplemental: ScanSupplemental(heightCm: AppHelper.savedHeightCm),
  );
}
