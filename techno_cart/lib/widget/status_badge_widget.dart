import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/text_widget.dart';

enum OrderStatus {
  pending,
  inProgress,
  done,
  failed,
  dispatched,
  closed,
}

class StatusBadgeWidget extends StatelessWidget {
  final OrderStatus status;

  const StatusBadgeWidget({super.key, required this.status});

  static String _label(OrderStatus s) {
    switch (s) {
      case OrderStatus.pending:     return 'Pending';
      case OrderStatus.inProgress:  return 'In Progress';
      case OrderStatus.done:        return 'Done';
      case OrderStatus.failed:      return 'Failed';
      case OrderStatus.dispatched:  return 'Dispatched';
      case OrderStatus.closed:      return 'Closed';
    }
  }

  static Color _color(OrderStatus s) {
    switch (s) {
      case OrderStatus.pending:     return accentAmber;
      case OrderStatus.inProgress:  return accentBlue;
      case OrderStatus.done:        return accentGreen;
      case OrderStatus.failed:      return accentRed;
      case OrderStatus.dispatched:  return sec;
      case OrderStatus.closed:      return success;
    }
  }

  static IconData _icon(OrderStatus s) {
    switch (s) {
      case OrderStatus.pending:     return Icons.schedule_rounded;
      case OrderStatus.inProgress:  return Icons.autorenew_rounded;
      case OrderStatus.done:        return Icons.check_circle_rounded;
      case OrderStatus.failed:      return Icons.cancel_rounded;
      case OrderStatus.dispatched:  return Icons.local_shipping_rounded;
      case OrderStatus.closed:      return Icons.verified_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(status), size: 13, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: TextWidget(
              text: _label(status),
              fontsize: 11,
              fontWeight: bold,
              color: color,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
