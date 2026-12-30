enum SeatDepthFit { ok, tooLong, tooShort }

enum PhoneUsage { none, headsetOrOneHand, reachFar }

enum DeskDuration { short, medium, long }

/// Top of the monitor relative to eye level — directional signal for
/// B_MON_LOW / B_MON_HIGH (Action Report v1.3 / Equipment Engine v1.3).
/// `monitorNonAdjustable` stays a separate ROSA modifier and does not carry
/// direction.
enum MonitorHeightDirection { below, atEyeLevel, above }

/// "What do you work on?" Never scored. The native camera uses it to pick the
/// person's own screen when a side photo shows more than one (prefers the
/// monitor or the laptop accordingly), and the ergonomist sees it.
enum ScreenSetup { laptop, laptopMonitor, monitor, twoMonitors }

String screenSetupWire(ScreenSetup s) => switch (s) {
  ScreenSetup.laptop => 'laptop',
  ScreenSetup.laptopMonitor => 'laptop_monitor',
  ScreenSetup.monitor => 'monitor',
  ScreenSetup.twoMonitors => 'two_monitors',
};

ScreenSetup? screenSetupFromWire(Object? v) => switch (v) {
  'laptop' => ScreenSetup.laptop,
  'laptop_monitor' => ScreenSetup.laptopMonitor,
  'monitor' => ScreenSetup.monitor,
  'two_monitors' => ScreenSetup.twoMonitors,
  _ => null,
};

/// Manual answers to the ROSA checklist items the camera can't see.
/// Field names mirror the official ROSA form's +1/+2 modifiers.
///
/// [toMap] is a contract: the native `RosaScorer.WorkstationModifiers.fromMap()`
/// on both Android and iOS parses these exact snake_case keys. Do not rename
/// them without changing both native sides.
class WorkstationAnswers {
  /// Whether the front-view photo can be taken. When true, the native camera
  /// measures [armrestTooWide] and [keyboardDeviation] from the front shot and
  /// ignores the values here. When false, the front shot is skipped and those
  /// two come from the questionnaire instead.
  final bool frontPhotoAvailable;

  /// What the person works on; null when not answered (scans from before the
  /// question). Sent as `screen_setup`.
  final ScreenSetup? screenSetup;

  // Section A — Chair
  final bool chairHeightNonAdjustable;
  final bool insufficientUnderDeskSpace;
  final SeatDepthFit seatDepthFit;
  final bool seatPanNonAdjustable;
  // False = the chair has no armrests. The native scorer then gives the
  // armrest area a flat 2 and ignores the three armrest modifiers below.
  final bool chairHasArmrests;
  final bool armrestNonAdjustable;
  final bool armrestHardDamaged;
  final bool armrestTooWide;
  // "Do you use the armrests while working?" — Action/Equipment Report only,
  // never scored. Null when the chair has no armrests.
  final bool? usesArmrests;
  final bool backrestNonAdjustable;
  final bool workSurfaceTooHigh;

  // ROSA base-score inputs (official form), also the A_LUMBAR / A_FEET /
  // A_NO_BACK / A_ARM_HILO sources for the Action Report. Each can only raise
  // the camera-derived base score, never lower it:
  //   lumbarSupport false   -> backrest score 2
  //   feetSupported false   -> seat-height score 3 (no foot contact)
  //   usableBackrest false  -> backrest score 2
  //   elbowsSupported false -> armrest score 2 (elbows unsupported)
  final bool lumbarSupport;
  final bool feetSupported;
  final bool usableBackrest;
  final bool elbowsSupported;

  // Section B — Monitor & Telephone
  final bool monitorNonAdjustable;
  final bool neckTwistOver30;
  final bool monitorTooFar;
  final bool screenGlare;
  final bool noDocumentHolder;
  final PhoneUsage phoneUsage;
  final bool phoneCradleNeckShoulder;
  final bool noHandsFreeOption;

  // B_MON_LOW / B_MON_HIGH direction (Action Report v1.3). Separate from
  // monitorNonAdjustable, which stays a ROSA-only modifier.
  final MonitorHeightDirection monitorHeightDirection;

  // Section C — Mouse & Keyboard
  final bool mouseKeyboardDifferentSurfaces;
  final bool mousePinchGrip;
  final bool mousePalmrest;
  final bool mouseNonAdjustable;
  final bool mouseTooFar;
  final bool keyboardDeviation;
  final bool keyboardTooHigh;
  final bool reachingOverhead;
  final bool keyboardPlatformNonAdjustable;

  // Daily duration — applies to chair, monitor/phone, and mouse/keyboard sections
  final DeskDuration deskDuration;

  const WorkstationAnswers({
    this.frontPhotoAvailable = true,
    this.screenSetup,
    this.chairHeightNonAdjustable = false,
    this.insufficientUnderDeskSpace = false,
    this.seatDepthFit = SeatDepthFit.ok,
    this.seatPanNonAdjustable = false,
    this.chairHasArmrests = true,
    this.armrestNonAdjustable = false,
    this.armrestHardDamaged = false,
    this.armrestTooWide = false,
    this.usesArmrests,
    this.backrestNonAdjustable = false,
    this.workSurfaceTooHigh = false,
    this.lumbarSupport = true,
    this.feetSupported = true,
    this.usableBackrest = true,
    this.elbowsSupported = true,
    this.monitorNonAdjustable = false,
    this.neckTwistOver30 = false,
    this.monitorTooFar = false,
    this.screenGlare = false,
    this.noDocumentHolder = false,
    this.phoneUsage = PhoneUsage.none,
    this.phoneCradleNeckShoulder = false,
    this.noHandsFreeOption = false,
    this.monitorHeightDirection = MonitorHeightDirection.atEyeLevel,
    this.mouseKeyboardDifferentSurfaces = false,
    this.mousePinchGrip = false,
    this.mousePalmrest = false,
    this.mouseNonAdjustable = false,
    this.mouseTooFar = false,
    this.keyboardDeviation = false,
    this.keyboardTooHigh = false,
    this.reachingOverhead = false,
    this.keyboardPlatformNonAdjustable = false,
    this.deskDuration = DeskDuration.medium,
  });

  WorkstationAnswers copyWith({
    bool? frontPhotoAvailable,
    ScreenSetup? screenSetup,
    bool? chairHeightNonAdjustable,
    bool? insufficientUnderDeskSpace,
    SeatDepthFit? seatDepthFit,
    bool? seatPanNonAdjustable,
    bool? chairHasArmrests,
    bool? armrestNonAdjustable,
    bool? armrestHardDamaged,
    bool? armrestTooWide,
    bool? usesArmrests,
    bool? backrestNonAdjustable,
    bool? workSurfaceTooHigh,
    bool? lumbarSupport,
    bool? feetSupported,
    bool? usableBackrest,
    bool? elbowsSupported,
    bool? monitorNonAdjustable,
    bool? neckTwistOver30,
    bool? monitorTooFar,
    bool? screenGlare,
    bool? noDocumentHolder,
    PhoneUsage? phoneUsage,
    bool? phoneCradleNeckShoulder,
    bool? noHandsFreeOption,
    MonitorHeightDirection? monitorHeightDirection,
    bool? mouseKeyboardDifferentSurfaces,
    bool? mousePinchGrip,
    bool? mousePalmrest,
    bool? mouseNonAdjustable,
    bool? mouseTooFar,
    bool? keyboardDeviation,
    bool? keyboardTooHigh,
    bool? reachingOverhead,
    bool? keyboardPlatformNonAdjustable,
    DeskDuration? deskDuration,
  }) {
    return WorkstationAnswers(
      frontPhotoAvailable: frontPhotoAvailable ?? this.frontPhotoAvailable,
      screenSetup: screenSetup ?? this.screenSetup,
      chairHeightNonAdjustable:
          chairHeightNonAdjustable ?? this.chairHeightNonAdjustable,
      insufficientUnderDeskSpace:
          insufficientUnderDeskSpace ?? this.insufficientUnderDeskSpace,
      seatDepthFit: seatDepthFit ?? this.seatDepthFit,
      seatPanNonAdjustable: seatPanNonAdjustable ?? this.seatPanNonAdjustable,
      chairHasArmrests: chairHasArmrests ?? this.chairHasArmrests,
      armrestNonAdjustable: armrestNonAdjustable ?? this.armrestNonAdjustable,
      armrestHardDamaged: armrestHardDamaged ?? this.armrestHardDamaged,
      armrestTooWide: armrestTooWide ?? this.armrestTooWide,
      usesArmrests: usesArmrests ?? this.usesArmrests,
      backrestNonAdjustable:
          backrestNonAdjustable ?? this.backrestNonAdjustable,
      workSurfaceTooHigh: workSurfaceTooHigh ?? this.workSurfaceTooHigh,
      lumbarSupport: lumbarSupport ?? this.lumbarSupport,
      feetSupported: feetSupported ?? this.feetSupported,
      usableBackrest: usableBackrest ?? this.usableBackrest,
      elbowsSupported: elbowsSupported ?? this.elbowsSupported,
      monitorNonAdjustable: monitorNonAdjustable ?? this.monitorNonAdjustable,
      neckTwistOver30: neckTwistOver30 ?? this.neckTwistOver30,
      monitorTooFar: monitorTooFar ?? this.monitorTooFar,
      screenGlare: screenGlare ?? this.screenGlare,
      noDocumentHolder: noDocumentHolder ?? this.noDocumentHolder,
      phoneUsage: phoneUsage ?? this.phoneUsage,
      phoneCradleNeckShoulder:
          phoneCradleNeckShoulder ?? this.phoneCradleNeckShoulder,
      noHandsFreeOption: noHandsFreeOption ?? this.noHandsFreeOption,
      monitorHeightDirection:
          monitorHeightDirection ?? this.monitorHeightDirection,
      mouseKeyboardDifferentSurfaces:
          mouseKeyboardDifferentSurfaces ?? this.mouseKeyboardDifferentSurfaces,
      mousePinchGrip: mousePinchGrip ?? this.mousePinchGrip,
      mousePalmrest: mousePalmrest ?? this.mousePalmrest,
      mouseNonAdjustable: mouseNonAdjustable ?? this.mouseNonAdjustable,
      mouseTooFar: mouseTooFar ?? this.mouseTooFar,
      keyboardDeviation: keyboardDeviation ?? this.keyboardDeviation,
      keyboardTooHigh: keyboardTooHigh ?? this.keyboardTooHigh,
      reachingOverhead: reachingOverhead ?? this.reachingOverhead,
      keyboardPlatformNonAdjustable:
          keyboardPlatformNonAdjustable ?? this.keyboardPlatformNonAdjustable,
      deskDuration: deskDuration ?? this.deskDuration,
    );
  }

  /// Inverse of [toMap], for answers read back from the API (missing keys
  /// fall back to the constructor defaults).
  factory WorkstationAnswers.fromMap(Map<String, dynamic> m) {
    bool b(String key, bool fallback) => m[key] is bool ? m[key] as bool : fallback;
    int n(String key, int fallback) => m[key] is num ? (m[key] as num).toInt() : fallback;
    return WorkstationAnswers(
      frontPhotoAvailable: b('front_photo_available', true),
      screenSetup: screenSetupFromWire(m['screen_setup']),
      chairHeightNonAdjustable: b('chair_height_non_adjustable', false),
      insufficientUnderDeskSpace: b('insufficient_under_desk_space', false),
      seatDepthFit: switch (m['seat_depth_direction']) {
        'too_long' => SeatDepthFit.tooLong,
        'too_short' => SeatDepthFit.tooShort,
        _ => SeatDepthFit.ok,
      },
      seatPanNonAdjustable: b('seat_pan_non_adjustable', false),
      chairHasArmrests: b('chair_has_armrests', true),
      armrestNonAdjustable: b('armrest_non_adjustable', false),
      armrestHardDamaged: b('armrest_hard_damaged', false),
      armrestTooWide: b('armrest_too_wide', false),
      usesArmrests: m['uses_armrests'] as bool?,
      backrestNonAdjustable: b('backrest_non_adjustable', false),
      workSurfaceTooHigh: b('work_surface_too_high', false),
      lumbarSupport: b('lumbar_support', true),
      feetSupported: b('feet_supported', true),
      usableBackrest: b('usable_backrest', true),
      elbowsSupported: b('elbows_supported', true),
      monitorNonAdjustable: b('monitor_non_adjustable', false),
      neckTwistOver30: b('neck_twist_over_30', false),
      monitorTooFar: b('monitor_too_far', false),
      screenGlare: b('screen_glare', false),
      noDocumentHolder: b('no_document_holder', false),
      phoneUsage: switch (n('phone_score', 0)) {
        2 => PhoneUsage.reachFar,
        1 => PhoneUsage.headsetOrOneHand,
        _ => PhoneUsage.none,
      },
      phoneCradleNeckShoulder: b('phone_cradle_neck_shoulder', false),
      noHandsFreeOption: b('no_hands_free_option', false),
      monitorHeightDirection: switch (m['monitor_height_direction']) {
        'below' => MonitorHeightDirection.below,
        'above' => MonitorHeightDirection.above,
        _ => MonitorHeightDirection.atEyeLevel,
      },
      mouseKeyboardDifferentSurfaces: b('mouse_keyboard_different_surfaces', false),
      mousePinchGrip: b('mouse_pinch_grip', false),
      mousePalmrest: b('mouse_palmrest', false),
      mouseNonAdjustable: b('mouse_non_adjustable', false),
      mouseTooFar: b('mouse_too_far', false),
      keyboardDeviation: b('keyboard_deviation', false),
      keyboardTooHigh: b('keyboard_too_high', false),
      reachingOverhead: b('reaching_overhead', false),
      keyboardPlatformNonAdjustable: b('keyboard_platform_non_adjustable', false),
      deskDuration: switch (n('duration_modifier', 0)) {
        -1 => DeskDuration.short,
        1 => DeskDuration.long,
        _ => DeskDuration.medium,
      },
    );
  }

  Map<String, dynamic> toMap() => {
    'front_photo_available': frontPhotoAvailable,
    'screen_setup': screenSetup == null ? null : screenSetupWire(screenSetup!),
    'chair_height_non_adjustable': chairHeightNonAdjustable,
    'insufficient_under_desk_space': insufficientUnderDeskSpace,
    'seat_depth_score': seatDepthFit == SeatDepthFit.ok ? 1 : 2,
    // Direction the lossy seat_depth_score above can't carry — FINDING_ID
    // derivation only (A_SEAT_LONG / A_SEAT_SHORT), never fed into ROSA.
    'seat_depth_direction': switch (seatDepthFit) {
      SeatDepthFit.ok => 'ok',
      SeatDepthFit.tooLong => 'too_long',
      SeatDepthFit.tooShort => 'too_short',
    },
    'seat_pan_non_adjustable': seatPanNonAdjustable,
    'chair_has_armrests': chairHasArmrests,
    'armrest_non_adjustable': armrestNonAdjustable,
    'armrest_hard_damaged': armrestHardDamaged,
    'armrest_too_wide': armrestTooWide,
    'uses_armrests': usesArmrests,
    'backrest_non_adjustable': backrestNonAdjustable,
    'work_surface_too_high': workSurfaceTooHigh,
    'lumbar_support': lumbarSupport,
    'feet_supported': feetSupported,
    'usable_backrest': usableBackrest,
    'elbows_supported': elbowsSupported,
    'monitor_non_adjustable': monitorNonAdjustable,
    'neck_twist_over_30': neckTwistOver30,
    'monitor_too_far': monitorTooFar,
    'screen_glare': screenGlare,
    'no_document_holder': noDocumentHolder,
    'monitor_height_direction': switch (monitorHeightDirection) {
      MonitorHeightDirection.below => 'below',
      MonitorHeightDirection.atEyeLevel => 'at',
      MonitorHeightDirection.above => 'above',
    },
    'phone_score': switch (phoneUsage) {
      PhoneUsage.none => 0,
      PhoneUsage.headsetOrOneHand => 1,
      PhoneUsage.reachFar => 2,
    },
    'phone_cradle_neck_shoulder': phoneCradleNeckShoulder,
    'no_hands_free_option': noHandsFreeOption,
    'mouse_keyboard_different_surfaces': mouseKeyboardDifferentSurfaces,
    'mouse_pinch_grip': mousePinchGrip,
    'mouse_palmrest': mousePalmrest,
    'mouse_non_adjustable': mouseNonAdjustable,
    'mouse_too_far': mouseTooFar,
    'keyboard_deviation': keyboardDeviation,
    'keyboard_too_high': keyboardTooHigh,
    'reaching_overhead': reachingOverhead,
    'keyboard_platform_non_adjustable': keyboardPlatformNonAdjustable,
    'duration_modifier': switch (deskDuration) {
      DeskDuration.short => -1,
      DeskDuration.medium => 0,
      DeskDuration.long => 1,
    },
  };
}

/// An ergonomist's workstation answers: the checklist plus the two
/// supplemental phone questions asked alongside it (never scored). Sent as
/// `answers` with the review (submit-review), either to complete a photos-only
/// scan or as the one-time update of the employee's own answers.
class ChecklistAnswers {
  const ChecklistAnswers({
    required this.answers,
    required this.phoneCradle,
    required this.handsFreeAvailable,
  });

  final WorkstationAnswers answers;
  final bool phoneCradle;
  final bool handsFreeAvailable;

  Map<String, dynamic> toJson() => {
    'workstation_answers': answers.toMap(),
    'phone_cradle': phoneCradle,
    'hands_free_available': handsFreeAvailable,
  };
}
