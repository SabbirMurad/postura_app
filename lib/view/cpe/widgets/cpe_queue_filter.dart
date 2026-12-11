import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:posture_detector_app/l10n/app_localizations.dart';
import 'package:posture_detector_app/provider/cpe_home.dart';

const _accent = Color(0xFF0078B5);

/// Review-queue chips on the CPE home screen (selective CPE review): All,
/// Needs signature, Priority, Released, Audit sample. Scrolls sideways on
/// narrow phones.
class CpeQueueFilter extends StatelessWidget {
  final CpeQueue selected;
  final ValueChanged<CpeQueue> onSelected;

  const CpeQueueFilter({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  static String label(AppLocalizations loc, CpeQueue queue) => switch (queue) {
    CpeQueue.all => loc.cpeQueueAll,
    CpeQueue.required => loc.cpeQueueRequired,
    CpeQueue.priority => loc.cpeQueuePriority,
    CpeQueue.released => loc.cpeQueueReleased,
    CpeQueue.audit => loc.cpeQueueAudit,
  };

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final queue in CpeQueue.values) ...[
            if (queue != CpeQueue.values.first) SizedBox(width: 8.w),
            _Chip(
              text: label(loc, queue),
              selected: queue == selected,
              onTap: () => onSelected(queue),
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? _accent : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? _accent : const Color(0xFFD5DAE1)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : const Color(0xFF5B6B82),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
