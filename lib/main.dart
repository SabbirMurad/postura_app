import 'dart:async';
import 'dart:io';
import 'package:posture_detector_app/common/widgets/device_integrity_gate.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:posture_detector_app/firebase/firebase_options.dart';
import 'package:posture_detector_app/firebase/firebase_api.dart';
import 'package:posture_detector_app/services/db/sqlite_service.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/helpers/app_helper.dart';
import 'package:posture_detector_app/helpers/cache_cleaner.dart';
import 'package:posture_detector_app/provider/locale_provider.dart';
import 'package:posture_detector_app/utils/l10n.dart';

final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// DEBUG-ONLY: accepts self-signed certs so the app can talk to a local dev
/// server over TLS. This bypass MUST never run in release builds — doing so
/// would disable certificate validation and allow trivial MITM. It is gated on
/// `kDebugMode` below and is never installed in a release build.
class DevHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}

void main() async {
  // debugPrint still writes to the device log in release builds, which would
  // leak request URLs, error details and IDs. Silence it outside debug.
  if (!kDebugMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }
  // Only relax certificate validation in debug builds; release enforces TLS.
  if (kDebugMode) {
    HttpOverrides.global = DevHttpOverrides();
  }
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  await AppHelper.init();

  // Remove cached files (posture photos, upload copies, shared reports) older
  // than a month. Deliberately not awaited: it must not delay startup.
  unawaited(CacheCleaner.purgeOldFiles());
  await Sqlite.instance.init();

  final savedLang = await AppHelper.instance.getLanguage();
  final savedLocale = savedLang != null ? Locale(savedLang) : null;
  L10n.setLocale(savedLocale ?? const Locale('en'));

  // Push notifications: listen for pushes and taps. Not awaited, so a slow
  // Firebase never delays startup. Permission is asked after sign-in.
  unawaited(PushService.instance.init());

  runApp(
    ProviderScope(
      overrides: [
        localeProvider.overrideWith((ref) => savedLocale ?? const Locale('en')),
      ],
      child: const DeviceIntegrityGate(child: MyApp()),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    // Code without a BuildContext (PDF report, service messages) reads this.
    L10n.setLocale(locale);

    return ScreenUtilInit(
      designSize: Size(375, 812),
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        title: 'Postura',
        theme: ThemeData(
          fontFamily: GoogleFonts.inter().fontFamily,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.primaryColor,
            primary: AppColors.primaryColor,
            surface: AppColors.surface,
          ),
          scaffoldBackgroundColor: AppColors.surface,
          bottomSheetTheme: BottomSheetThemeData(
            backgroundColor: AppColors.surface,
          ),
          // One slider look across the pain, outlook and settings screens:
          // a thicker track, a white thumb and no tick dots.
          sliderTheme: SliderThemeData(
            trackHeight: 6,
            activeTrackColor: AppColors.primaryColor,
            inactiveTrackColor: const Color(0xFFE3E8EF),
            thumbColor: Colors.white,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 11,
              elevation: 3,
              pressedElevation: 5,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
            tickMarkShape: SliderTickMarkShape.noTickMark,
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          dividerTheme: const DividerThemeData(
            color: Color(0xFFE6EAF0),
            thickness: 1,
          ),
        ),
        themeMode: ThemeMode.light,
        routerConfig: AppRoute.allRoutes,
        scaffoldMessengerKey: scaffoldMessengerKey,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: [
          Locale('en'),
          Locale('es'),
          Locale('de'),
          Locale('nl'),
        ],
        locale: locale,
        localeResolutionCallback: (deviceLocale, supportedLocales) {
          for (final supported in supportedLocales) {
            if (supported.languageCode == deviceLocale?.languageCode)
              return supported;
          }
          return const Locale('en');
        },
      ),
    );
  }
}
