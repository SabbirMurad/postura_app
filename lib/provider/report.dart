import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:posture_detector_app/models/analysis/analysis_report.dart';
import 'package:posture_detector_app/models/analysis/cpe_review.dart';
import 'package:posture_detector_app/services/network/custom_http.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:posture_detector_app/common/widgets/custom_toast.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/main.dart';

part 'report.g.dart';

class ReportState {
  final AnalysisReport? analysisReport;
  final bool isLoading;

  const ReportState({
    this.analysisReport,
    this.isLoading = false,
  });

  ReportState copyWith({
    AnalysisReport? analysisReport,
    bool clearData = false,
    bool? isLoading,
  }) => ReportState(
    analysisReport: clearData ? null : (analysisReport ?? this.analysisReport),
    isLoading: isLoading ?? this.isLoading,
  );
}

@Riverpod(keepAlive: true)
class ReportNotifier extends _$ReportNotifier {
  AppLocalizations get _loc =>
      AppLocalizations.of(scaffoldMessengerKey.currentContext!)!;

  bool isLoading = true;

  @override
  ReportState build() {
    _loadCachedData();
    return const ReportState();
  }

  Future<void> _loadCachedData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString('cached_analysis_data');
      if (jsonString != null) {
        final data = await compute(_parseAnalysisReport, jsonString);
        state = state.copyWith(analysisReport: data);
      }
    } catch (e) {
      debugPrint('Error loading cached analysis data: $e');
    }
  }

  Future<void> saveData(AnalysisReport data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = await compute(_encodeAnalysisReport, data);
      await prefs.setString('cached_analysis_data', jsonString);
    } catch (e) {
      debugPrint('Error caching analysis data: $e');
    }
  }

  void setData(AnalysisReport data) {
    state = state.copyWith(analysisReport: data);
    saveData(data);
  }

  void clearData() {
    state = state.copyWith(clearData: true);
  }

  Future<void> fetchMyReports() async {
    try {
      state = state.copyWith(isLoading: true);

      final response = await CustomHttp.get(endpoint: 'assessments/my-reports');

      if (response.ok) {
        final model = AnalysisReport.fromJson(response.data);
        state = state.copyWith(analysisReport: model, isLoading: false);
        saveData(model);
        return;
      }

      state = state.copyWith(isLoading: false);
      // EN: "Failed to fetch reports"
      showCustomToast(text: response.error ?? _loc.failedToFetchReports);
    } catch (e) {
      state = state.copyWith(isLoading: false);
      debugPrint('Fetch reports error: $e');
      // EN: "Failed to fetch reports"
      showCustomToast(text: _loc.failedToFetchReports);
    }
  }

  /// Selective CPE review: the employee asks for a CPE review of an
  /// assessment that was released without one.
  /// POST assessments/{scan_id}/request-review (no body).
  /// Returns true when the request went through.
  Future<bool> requestReview() async {
    final report = state.analysisReport;
    if (report == null || report.scanId.isEmpty) {
      showCustomToast(text: _loc.cpeRevRequestFailed);
      return false;
    }
    try {
      final response = await CustomHttp.post(
        endpoint: 'assessments/${report.scanId}/request-review',
        showFloatingError: false,
      );
      if (response.ok) {
        final data = response.data;
        final review = data is Map
            ? EmployeeCpeReview.fromJson(data['cpe_review'])
            : null;
        _replaceCpeReview(
          report.scanId,
          review ??
              EmployeeCpeReview(
                reviewRequestedAt: DateTime.now().toUtc().toIso8601String(),
              ),
        );
        showCustomToast(
          text: _loc.cpeRevRequestSent,
          toastType: ToastTypesInfo(ToastTypes.success),
        );
        return true;
      }
      if (response.status_code == 400) {
        // Already reviewed, or already in the CPE queue: show the current state.
        showCustomToast(text: _loc.cpeRevAlreadyInReview);
        fetchMyReports();
        return false;
      }
      showCustomToast(text: response.error ?? _loc.cpeRevRequestFailed);
    } catch (e) {
      debugPrint('Request review error: $e');
      showCustomToast(text: _loc.cpeRevRequestFailed);
    }
    return false;
  }

  /// Swap in the new review state, unless the shown report changed meanwhile.
  void _replaceCpeReview(String scanId, EmployeeCpeReview review) {
    final current = state.analysisReport;
    if (current == null || current.scanId != scanId) return;
    setData(current.withCpeReview(review));
  }
}

String _encodeAnalysisReport(AnalysisReport data) {
  return jsonEncode(data.toJson());
}

AnalysisReport _parseAnalysisReport(String jsonString) {
  final Map<String, dynamic> jsonMap = jsonDecode(jsonString);
  return AnalysisReport.fromJson(jsonMap);
}
