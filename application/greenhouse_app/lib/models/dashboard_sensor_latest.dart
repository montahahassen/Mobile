import 'api_helpers.dart';
import 'sensor.dart';

/// Represents one sensor entry returned by `GET /api/dashboard/latest`.
class DashboardSensorLatest {
  final int id;
  final String type;
  final String unit;
  final double? minThreshold;
  final double? maxThreshold;
  final double? value;
  final String status;
  final DateTime? measuredAt;

  /// Creates an immutable [DashboardSensorLatest].
  const DashboardSensorLatest({
    required this.id,
    required this.type,
    required this.unit,
    this.minThreshold,
    this.maxThreshold,
    this.value,
    required this.status,
    this.measuredAt,
  });

  /// Normalized sensor category used by the UI cards.
  GreenhouseSensorType? get normalizedType => Sensor.normalizeType(type);

  /// Human-readable threshold range (e.g. `15 - 30 °C`), or `null` if unset.
  String? get formattedThresholdRange {
    if (minThreshold == null && maxThreshold == null) return null;
    final minStr = minThreshold?.toStringAsFixed(
          minThreshold! % 1 == 0 ? 0 : 1,
        ) ??
        '–';
    final maxStr = maxThreshold?.toStringAsFixed(
          maxThreshold! % 1 == 0 ? 0 : 1,
        ) ??
        '–';
    return '$minStr–$maxStr $unit'.trim();
  }

  /// Parses a sensor item returned by `GET /api/dashboard/latest`.
  factory DashboardSensorLatest.fromJson(Map<String, dynamic> json) {
    return DashboardSensorLatest(
      id: (json['id'] as num).toInt(),
      type: (json['type'] as String?) ?? '',
      unit: (json['unit'] as String?) ?? '',
      minThreshold: (json['minThreshold'] as num?)?.toDouble(),
      maxThreshold: (json['maxThreshold'] as num?)?.toDouble(),
      value: (json['value'] as num?)?.toDouble(),
      status: (json['status'] as String?) ?? 'normal',
      measuredAt: parseNullableDateTime(json['measuredAt']),
    );
  }
}
