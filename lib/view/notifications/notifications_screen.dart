import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/common/widgets/back_button.dart';
import 'package:posture_detector_app/constants/colors.dart';
import 'package:posture_detector_app/firebase/firebase_api.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/routes.dart';
import 'package:posture_detector_app/services/network/custom_http.dart';

/// One in-app notification from GET /api/notifications/.
class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type;
  final DateTime? createdAt;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    required this.isRead,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        type: json['notification_type'] as String? ?? '',
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '')
            ?.toLocal(),
        isRead: json['is_read'] == true,
      );
}

/// The person's notifications, newest first: renewal reminders, reviewed
/// assessments. Tapping one marks it read and opens where it leads.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final response = await CustomHttp.get(
      endpoint: 'notifications/',
      queries: {'limit': '100'},
      showFloatingError: false,
    );
    if (!mounted) return;
    final list = response.ok ? (response.data?['data']) : null;
    setState(() {
      _failed = list is! List;
      if (list is List) {
        _items = list
            .whereType<Map>()
            .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    });
    if (list is List) {
      unread_notifications.value = _items!.where((n) => !n.isRead).length;
    }
  }

  Future<void> _markAllRead() async {
    final response = await CustomHttp.post(
      endpoint: 'notifications/read-all/',
      showFloatingError: true,
    );
    if (!response.ok || !mounted) return;
    setState(() {
      for (final n in _items ?? <AppNotification>[]) {
        n.isRead = true;
      }
    });
    unread_notifications.value = 0;
  }

  void _open(AppNotification n) {
    if (!n.isRead) {
      setState(() => n.isRead = true);
      PushService.instance.mark_read(n.id);
    }
    final route = PushService.route_for(n.type);
    if (route != null) AppRoute.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    final items = _items;
    final hasUnread = items?.any((n) => !n.isRead) ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        // EN: "Notifications"
        title: Text(loc.notifications),
        automaticallyImplyLeading: false,
        centerTitle: true,
        leading: Padding(
          padding: EdgeInsets.only(left: 20.w, top: 7.h),
          child: AppBackButton(),
        ),
        actions: [
          if (hasUnread)
            IconButton(
              // EN: "Mark all as read"
              tooltip: loc.notificationsMarkAllRead,
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all_rounded),
              color: AppColors.primaryColor,
            ),
          SizedBox(width: 8.w),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primaryColor,
          onRefresh: _load,
          child: _body(loc, items),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations loc, List<AppNotification>? items) {
    if (items == null && !_failed) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items == null || items.isEmpty) {
      // A scrollable so pull-to-refresh works on an empty screen too.
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 120.h),
        children: [
          Icon(
            Icons.notifications_none_rounded,
            size: 56.sp,
            color: AppColors.secondaryText.withValues(alpha: 0.5),
          ),
          SizedBox(height: 16.h),
          Text(
            // EN: "Couldn't load your notifications. Pull down to try again."
            // or "No notifications yet"
            _failed ? loc.notificationsLoadError : loc.notificationsEmpty,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17.sp,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
          if (!_failed) ...[
            SizedBox(height: 8.h),
            Text(
              loc.notificationsEmptyBody,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.sp, color: AppColors.secondaryText),
            ),
          ],
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 32.h),
      itemCount: items.length,
      separatorBuilder: (_, __) => SizedBox(height: 10.h),
      itemBuilder: (context, i) => _NotificationCard(
        notification: items[i],
        onTap: () => _open(items[i]),
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationCard({required this.notification, required this.onTap});

  IconData get _icon => notification.type.startsWith('certificate')
      ? Icons.workspace_premium_outlined
      : notification.type == 'review_signed'
      ? Icons.fact_check_outlined
      : Icons.notifications_none_rounded;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final material = MaterialLocalizations.of(context);
    final when = n.createdAt == null
        ? ''
        : '${material.formatMediumDate(n.createdAt!)} · '
              '${material.formatTimeOfDay(TimeOfDay.fromDateTime(n.createdAt!))}';

    return Material(
      color: n.isRead
          ? Colors.white
          : AppColors.primaryColor.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(14.r),
      child: InkWell(
        borderRadius: BorderRadius.circular(14.r),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(
              color: AppColors.secondaryText.withValues(alpha: 0.15),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38.w,
                height: 38.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(_icon, size: 20.sp, color: AppColors.primaryColor),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: n.isRead
                            ? FontWeight.w500
                            : FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      n.body,
                      style: TextStyle(
                        fontSize: 13.sp,
                        height: 1.35,
                        color: AppColors.secondaryText,
                      ),
                    ),
                    if (when.isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Text(
                        when,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: AppColors.secondaryText.withValues(
                            alpha: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!n.isRead)
                Container(
                  margin: EdgeInsets.only(left: 8.w, top: 6.h),
                  width: 9.w,
                  height: 9.w,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryColor,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
