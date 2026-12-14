import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../core/app_theme.dart';
import '../models/models.dart';

/// Shows a strip at the top of every screen while the network is down or an
/// order is stuck sending, so staff know before they send it twice.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.issue, required this.child});

  final ValueListenable<SyncIssue> issue;
  final Widget child;

  static String message(SyncIssue issue) => switch (issue) {
        SyncIssue.none => '',
        SyncIssue.offline =>
          'No internet connection. New orders and changes will not reach other devices until it is back.',
        SyncIssue.stuck =>
          'Order is stuck sending. Waiting for the network, do not send it again.',
      };

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SyncIssue>(
      valueListenable: issue,
      builder: (context, value, _) {
        if (value == SyncIssue.none) return child;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final colors = value == SyncIssue.stuck
            ? (dark ? AppColors.darkError : AppColors.lightError)
            : (dark ? AppColors.darkWarning : AppColors.lightWarning);
        final media = MediaQuery.of(context);
        return Column(
          children: [
            Semantics(
              liveRegion: true,
              child: Material(
                color: colors.background,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, media.padding.top + 8, 16, 8),
                  child: Row(
                    children: [
                      Icon(
                        value == SyncIssue.stuck ? Icons.sync_problem : Icons.wifi_off,
                        size: 20,
                        color: colors.foreground,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          message(value),
                          key: const ValueKey('connection-banner'),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
            ),
          ],
        );
      },
    );
  }
}
