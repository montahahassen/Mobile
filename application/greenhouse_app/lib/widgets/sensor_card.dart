import 'package:flutter/material.dart';

// Reusable sensor card
class SensorCard extends StatelessWidget {
  final String title;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;
  final String? status;
  final String? thresholdText;

  const SensorCard({
    super.key,
    required this.title,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
    this.status,
    this.thresholdText,
  });

  @override
  Widget build(BuildContext context) {
    final badgeStyle = _statusBadgeStyle(status);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: badgeStyle?.borderColor ?? Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 30),
              if (badgeStyle != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeStyle.backgroundColor,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: badgeStyle.borderColor),
                  ),
                  child: Text(
                    badgeStyle.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: badgeStyle.textColor,
                    ),
                  ),
                ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (thresholdText != null && thresholdText!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Range: $thresholdText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  _StatusBadgeStyle? _statusBadgeStyle(String? rawStatus) {
    final normalized = rawStatus?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;

    switch (normalized) {
      case 'high':
        return const _StatusBadgeStyle(
          label: 'High',
          backgroundColor: Color(0xFFFFEBEE),
          borderColor: Color(0xFFEF9A9A),
          textColor: Color(0xFFC62828),
        );
      case 'low':
        return const _StatusBadgeStyle(
          label: 'Low',
          backgroundColor: Color(0xFFE3F2FD),
          borderColor: Color(0xFF90CAF9),
          textColor: Color(0xFF1565C0),
        );
      case 'normal':
        return const _StatusBadgeStyle(
          label: 'Normal',
          backgroundColor: Color(0xFFE8F5E9),
          borderColor: Color(0xFFA5D6A7),
          textColor: Color(0xFF2E7D32),
        );
      default:
        return _StatusBadgeStyle(
          label: '${normalized[0].toUpperCase()}${normalized.substring(1)}',
          backgroundColor: const Color(0xFFF5F5F5),
          borderColor: const Color(0xFFE0E0E0),
          textColor: const Color(0xFF616161),
        );
    }
  }
}

class _StatusBadgeStyle {
  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color textColor;

  const _StatusBadgeStyle({
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.textColor,
  });
}
