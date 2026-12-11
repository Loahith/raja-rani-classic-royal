import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/models/online_models.dart';

/// Compact connection pill showing live Socket.IO status.
class OnlineConnectionPill extends StatelessWidget {
  const OnlineConnectionPill({
    super.key,
    required this.status,
  });

  final OnlineConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    final IconData icon;

    switch (status) {
      case OnlineConnectionStatus.connected:
        color = RoyalTheme.emeraldSuccess;
        label = 'Connected';
        icon = Icons.wifi_rounded;
      case OnlineConnectionStatus.connecting:
        color = RoyalTheme.brightGold;
        label = 'Connecting';
        icon = Icons.sync_rounded;
      case OnlineConnectionStatus.reconnecting:
        color = RoyalTheme.amberGold;
        label = 'Reconnecting';
        icon = Icons.sync_problem_rounded;
      case OnlineConnectionStatus.disconnected:
        color = RoyalTheme.crimsonAlert;
        label = 'Disconnected';
        icon = Icons.wifi_off_rounded;
    }

    return Container(
      key: const ValueKey('online_connection_pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.75)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
