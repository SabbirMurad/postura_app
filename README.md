# Postura

A workstation posture assessment app: a Flutter shell over a native camera pipeline that detects body landmarks on-device and turns them into a ROSA (Rapid Office Strain Assessment) score.

![Flutter](https://img.shields.io/badge/Flutter-3.38%2B-02569B?style=flat-square&logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.9%2B-0175C2?style=flat-square&logo=dart&logoColor=white)
![Kotlin](https://img.shields.io/badge/Kotlin-native%20pipeline-7F52FF?style=flat-square&logo=kotlin&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20iOS-3DDC84?style=flat-square)
[![Backend](https://img.shields.io/badge/backend-postura__backend-informational?style=flat-square&logo=github)](https://github.com/SabbirMurad/postura_backend)

## What it does

- Walks an employee through a short intake: body regions, pain intensity and duration, a safety screening, and a workstation checklist for the things a camera cannot see (chair adjustability, glare, phone use and so on).
- Opens a guided camera session. A second person holds the phone; the app checks lighting, finds the person and the monitor, and coaches the holder on tilt, rotation, distance, height and side-on angle before it captures anything.
- Captures three side-view photos and one front-view photo automatically once every condition holds steady. Faces are blurred on the device before the photos leave the camera screen.
- Scores each side shot with ROSA (1-10, with chair, monitor/phone and mouse/keyboard sub-scores) and shows the photos, measured angles and risk level for review.
- Submits the assessment to the backend and shows the resulting report: corrective actions, equipment recommendations and an exercise session.
- Includes an e-learning course with quizzes and a certificate, and a separate reviewer role (ergonomist) that can open an assessment, comment, record a decision and sign it off.
- Runs in English, Spanish, German and Dutch.

## How the posture pipeline works

The whole capture session lives in one native screen, `PoseDetectionActivity`, built on CameraX. Each analysis frame goes through a four-stage state machine (`LIGHT_CHECK -> DETECTING -> POSE -> FRONT`), so the expensive models only run once the cheaper checks have passed.

1. **Light check.** The frame's average luminance is computed first. Too dark or too bright and the session waits with a hint.
2. **Scene check.** `YoloDetector` runs a YOLOv8n TensorFlow Lite model (GPU delegate, CPU fallback) and looks for a person and a monitor or laptop. Both must be seen in four consecutive frames. The detector is then released and the pose model is loaded.
3. **Pose landmarks.** MediaPipe `PoseLandmarker` (full model, live-stream mode, GPU) returns 33 body landmarks per frame.
4. **Smoothing.** `LandmarkSmoother` runs every landmark's x and y through its own `OneEuroFilter`, which filters heavily when the subject is still and lightly when they move, so the skeleton neither jitters nor lags.
5. **Hidden legs.** A desk usually hides the knees and ankles in a side view. `LegEstimator` reconstructs them from torso proportions and a voted facing direction, marks them as estimated, and steps aside if the person is standing.
6. **Capture gates.** A shot is only taken when all of these hold for a run of consecutive frames:
   - `TiltMonitor` (low-pass filtered accelerometer) says the phone is upright and level; `CameraLevelView` shows this as a level indicator.
   - `DistanceEstimator` places the subject about 1.7-2.1 m away, using the camera's focal length and sensor size from Camera2 and the nose-to-hip span in pixels.
   - The shoulders sit in the middle band of the frame, and the hip spread relative to torso height says the camera is side-on.
7. **Angles.** `RosaAnglesCalculator` picks the camera-facing side and measures knee, trunk, elbow and neck angles, plus shoulder shrug, wrist extension and mouse reach. When the knee was reconstructed rather than seen, the result carries a low-confidence flag instead of passing as a measurement.
8. **Front shot.** After three side shots the holder moves in front of the subject. MediaPipe `HandLandmarker` runs once on the still, and the elbow abduction and wrist deviation measured there feed two ROSA modifiers.
9. **Score.** `RosaScorer` combines the camera-derived base scores with the checklist answers passed in from Flutter, runs them through the ROSA lookup tables, and takes the worst section as the final score and risk level.
10. **Back to Flutter.** `FaceBlurrer` pixelates the face, the skeleton is drawn onto each photo, the JPEGs are written to disk, and one JSON result (`side_captures` and `front_capture`) is returned over the platform channel. Flutter averages the side-shot scores into the session score and shows the review screen.

Nothing in this path needs the network; detection and scoring happen on the device.

## Tech stack

| Area | What is used |
| --- | --- |
| Framework | Flutter 3.38+, Dart SDK ^3.9.2 |
| State management | Riverpod (`flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`) |
| Routing | `go_router` |
| Networking | `http` behind a small `CustomHttp` wrapper with bearer auth and de-duplicated refresh-token rotation; `connectivity_plus` |
| Auth | Email and password with email verification and password reset; enterprise SSO over OIDC (`flutter_appauth`), with the issuer and client id fetched per company at runtime |
| Local storage | `flutter_secure_storage` (tokens), `shared_preferences` (settings), `sqflite` (quiz results) |
| Firebase | `firebase_core`, `firebase_messaging` (device token registration with the backend; notification display is in progress) |
| Localization | `flutter_localizations` with ARB files: English, Spanish, German, Dutch |
| UI | `flutter_screenutil`, `google_fonts`, `flutter_svg`, `cached_network_image`, `flutter_blurhash`, `flutter_gen` for typed assets |
| Native Android | Kotlin, CameraX, Camera2 characteristics, MediaPipe Tasks Vision (pose and hand landmarkers), TensorFlow Lite with GPU delegate, accelerometer via `SensorManager` |

## Architecture

```
lib/
  main.dart            app bootstrap: Firebase, storage, locale, ProviderScope
  routes.dart          go_router route table
  provider/            Riverpod notifiers (assessment, auth, report, e-learning, reviewer)
  models/              analysis, assessment, equipment, quiz and profile models
  services/            network (CustomHttp), auth (OIDC), db (sqflite), equipment engine, nudges
  view/                screens by feature: onboarding, auth, assessment, exercises,
                       equipment, e_learning, cpe (reviewer), profile
  common/              shared widgets, dialogs and screens
  l10n/                ARB files and generated localizations
  firebase/            Firebase options and messaging handlers

android/app/src/main/kotlin/com/sabbir/postura/
  MainActivity.kt            registers the platform channel
  PoseDetectionActivity.kt   camera session and capture state machine
  YoloDetector.kt            person / monitor detection (TFLite)
  LandmarkSmoother.kt, OneEuroFilter.kt, LegEstimator.kt
  TiltMonitor.kt, DistanceEstimator.kt, CameraLevelView.kt, PoseOverlayView.kt
  RosaAnglesCalculator.kt, RosaScorer.kt, FaceBlurrer.kt
```

The boundary between the two layers is a single `MethodChannel` named `posture_detection` with one method, `startDetection`. Flutter (`CameraGuideScreen`) sends the workstation checklist answers as a map; `MainActivity` launches `PoseDetectionActivity` and completes the call with the capture result when the activity finishes, or with `null` if the user backs out. All keys in the result are snake_case and are parsed into `SideViewCapture` and `FrontViewCapture` on the Dart side.

A Swift port of the same engine lives in `ios/Runner/PostureEngine/`. This README documents the Android implementation.

## Getting started

Prerequisites: Flutter 3.38 or newer, Android Studio with the Android SDK, and a physical Android device (the capture session needs a real camera and accelerometer). Xcode and CocoaPods for iOS.

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # Riverpod and asset codegen
flutter run
```

Configuration you need to supply for your own environment:

- **API base URL**: set `AppCredentials.domain` in `lib/constants/credential.dart` to a running instance of the [backend](https://github.com/SabbirMurad/postura_backend).
- **Firebase**: point the app at your own Firebase project (`flutterfire configure` regenerates `lib/firebase/firebase_options.dart` and the platform config files).
- **SSO**: register the app's redirect URI with your OIDC provider and keep the redirect scheme in `credential.dart` in sync with the Android manifest placeholder and the iOS URL scheme. The issuer and client id come from the backend.
- **Signing**: add your own release keystore and signing config before building a release.

The on-device models (`pose_landmarker_full.task`, `hand_landmarker.task`, `yolov8n_float16.tflite`) are bundled with the native projects, so there is no download step. The posture pipeline is native code and runs on Android and iOS only; the desktop and web folders are Flutter scaffolding.

## Further reading

- [ROSA_SCORE_CALCULATION.md](ROSA_SCORE_CALCULATION.md): every measurement and checklist answer and the points each one adds, through to the final score.

## About

Built by [Sabbir Hassan](https://sabbirhassan.com).
