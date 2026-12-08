import 'api_helpers.dart';

/// Represents a threshold alert returned by `GET /api/alerts`.
class GreenhouseAlert {
  final int id;
  final String? sensor;
  final String type;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  /// Creates an immutable [GreenhouseAlert].
  const GreenhouseAlert({
    required this.id,
    this.sensor,
    required this.type,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  /// Returns a copy with updated [isRead] state.
  GreenhouseAlert copyWith({bool? isRead}) {
    return GreenhouseAlert(
      id: id,
      sensor: sensor,
      type: type,
      message: message,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  /// Parses an alert item returned by `GET /api/alerts`.
  factory GreenhouseAlert.fromJson(Map<String, dynamic> json) {
    return GreenhouseAlert(
      id: (json['id'] as num).toInt(),
      sensor: json['sensor'] as String?,
      type: (json['type'] as String?) ?? '',
      message: (json['message'] as String?) ?? '',
      isRead: (json['isRead'] as bool?) ?? false,
      createdAt: parseNullableDateTime(json['createdAt']) ?? DateTime.now(),
    );
  }
}
