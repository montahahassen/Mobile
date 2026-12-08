import 'api_helpers.dart';
import 'sensor.dart';
import 'sensor_reading.dart';

/// Single timestamped point inside `GET /api/dashboard/history`.
class DashboardHistoryPoint {
  final double value;
  final DateTime measuredAt;

  /// Creates an immutable [DashboardHistoryPoint].
  const DashboardHistoryPoint({
    required this.value,
    required this.measuredAt,
  });

  /// Parses one point from the `data` array of `/api/dashboard/history`.
  factory DashboardHistoryPoint.fromJson(Map<String, dynamic> json) {
    return DashboardHistoryPoint(
      value: (json['value'] as num).toDouble(),
      measuredAt: parseNullableDateTime(json['measuredAt']) ?? DateTime.now(),
    );
  }
}

/// Time-series payload returned by `GET /api/dashboard/history`.
class DashboardHistorySeries {
  final String sensor;
  final String unit;
  final int count;
  final List<DashboardHistoryPoint> data;

  /// Creates an immutable [DashboardHistorySeries].
  const DashboardHistorySeries({
    required this.sensor,
    required this.unit,
    required this.count,
    required this.data,
  });

  /// Parses a response from `GET /api/dashboard/history`.
  factory DashboardHistorySeries.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    final points = rawData is List
        ? rawData
            .whereType<Map<String, dynamic>>()
            .map(DashboardHistoryPoint.fromJson)
            .toList()
        : const <DashboardHistoryPoint>[];

    return DashboardHistorySeries(
      sensor: (json['sensor'] as String?) ?? '',
      unit: (json['unit'] as String?) ?? '',
      count: (json['count'] as num?)?.toInt() ?? points.length,
      data: points,
    );
  }

  /// Filters points within [lookback] and maps them to [SensorReading]s.
  List<SensorReading> toSensorReadings(
    GreenhouseSensorType targetType,
    Duration lookback, {
    DateTime? referenceTime,
  }) {
    final end = (referenceTime ?? DateTime.now()).toUtc();
    final start = end.subtract(lookback);

    final filtered = data.where((point) {
      final utc = point.measuredAt.toUtc();
      return !utc.isBefore(start) && !utc.isAfter(end);
    }).toList()
      ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));

    return filtered.map((point) {
      return SensorReading(
        temperature:
            targetType == GreenhouseSensorType.temperature ? point.value : 0.0,
        airHumidity:
            targetType == GreenhouseSensorType.airHumidity ? point.value : 0.0,
        soilMoisture:
            targetType == GreenhouseSensorType.soilMoisture ? point.value : 0.0,
        lightLevel:
            targetType == GreenhouseSensorType.lightLevel ? point.value : 0.0,
        measuredAt: point.measuredAt.toLocal(),
      );
    }).toList();
  }
}
