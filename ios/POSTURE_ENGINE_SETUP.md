# iOS PostureEngine — remaining Xcode setup

The native iOS posture-detection engine was copied into this project from the
`posture_detector` reference app. All the **text-editable** wiring is already
done:

- `Runner/PostureEngine/*.swift` + `TFLiteCAPI.h` — copied in.
- `Runner/Models/{pose_landmarker_full.task, hand_landmarker.task, yolov8n_float16.tflite, guide_frontview.jpg}` — copied in.
- `Runner/AppDelegate.swift` — registers the `posture_detection` MethodChannel
  and presents `PoseDetectionViewController`.
- `Runner/Runner-Bridging-Header.h` — imports `PostureEngine/TFLiteCAPI.h`.
- `Podfile` — `platform :ios, '15.0'`, `pod 'MediaPipeTasksVision', '~> 0.10.21'`,
  and a post_install deployment-target bump.
- `Info.plist` — already has `NSCameraUsageDescription`.

## Xcode project registration (done)

The files are registered in `Runner.xcodeproj/project.pbxproj` (added by
hand-editing the project, since there's no Mac on the team):

- `PostureEngine` group: the 13 `.swift` files are in **Compile Sources**;
  `TFLiteCAPI.h` is a file reference only (it's reached through the bridging
  header).
- `Models` group: `pose_landmarker_full.task`, `pose_landmarker_heavy.task`,
  `hand_landmarker.task`, `yolov8n_float16.tflite` and `guide_frontview.jpg`
  are in **Copy Bundle Resources**. The heavy model measures the captured
  stills, as on Android; without it the app silently falls back to the full one.
- The deployment target is iOS 15.0, the minimum for MediaPipeTasksVision.

If you add a Swift file or a model, register it the same way (or in Xcode).

## Building without a Mac

`.github/workflows/ios.yml` builds the app on a GitHub macOS runner when the
version in `pubspec.yaml` changes, and uploads it to TestFlight (or, without
the App Store Connect secrets, attaches an unsigned `.ipa` to the run). The
camera + MediaPipe pipeline needs a physical iPhone to test.

## Contract

The channel returns `{ photo_paths: [String], rosa_scores: [[String:Any]],
body_angles: [[String:Any]] }` (or `nil` on cancel), matching the Android side
and the Dart parser in `lib/view/assessment/camera_guide_screen.dart`.
