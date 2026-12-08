
import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_app/config/api_config.dart';
import 'package:greenhouse_app/models/api_helpers.dart';
import 'package:greenhouse_app/models/auth_session.dart';
import 'package:greenhouse_app/models/command.dart';
import 'package:greenhouse_app/models/dashboard_history.dart';
import 'package:greenhouse_app/models/dashboard_sensor_latest.dart';
import 'package:greenhouse_app/models/device.dart';
import 'package:greenhouse_app/models/measurement.dart';
import 'package:greenhouse_app/models/sensor.dart';

void main() {
  group('ApiConfig & helpers', () {
    test('ApiConfig builds URIs with normalized slashes and query params', () {
      expect(
        ApiConfig.uri('/api/devices').toString(),
        'https://greenhouse-backend-9usj.onrender.com/api/devices',
      );

      expect(
        ApiConfig.uri('api/measurements', {'page': '2'}).toString(),
        'https://greenhouse-backend-9usj.onrender.com/api/measurements?page=2',
      );
    });

    test('extractIdFromIri parses IRI strings, ints, and nested maps', () {
      expect(extractIdFromIri('/api/devices/12'), 12);
      expect(extractIdFromIri(7), 7);
      expect(extractIdFromIri({'@id': '/api/users/4'}), 4);
      expect(extractIdFromIri({'id': 9}), 9);
      expect(extractIdFromIri(''), isNull);
    });

    test('extractJsonLdMembers and extractNextPagePath handle API Platform 5', () {
      final payload = <String, dynamic>{
        '@context': '/api/contexts/Measurement',
        '@id': '/api/measurements',
        '@type': 'Collection',
        'totalItems': 35,
        'member': [
          {'id': 1, 'value': 24.5},
          {'id': 2, 'value': 25.0},
        ],
        'view': {
          '@id': '/api/measurements?page=1',
          'next': '/api/measurements?page=2',
        },
      };

      expect(extractJsonLdMembers(payload), hasLength(2));
      expect(extractNextPagePath(payload), '/api/measurements?page=2');
    });
  });

  group('Backend models', () {
    test('AuthSession parses POST /auth payload with lowercase names', () {
      final session = AuthSession.fromJson(<String, dynamic>{
        'token': 'jwt-abc',
        'id': 3,
        'firstname': 'Atef',
        'lastname': 'Ben',
        'email': 'atef@example.com',
      });

      expect(session.token, 'jwt-abc');
      expect(session.userId, 3);
      expect(session.userIri, '/api/users/3');
      expect(session.displayName, 'Atef Ben');
      expect(
        AuthSession.fromJson(session.toJson()).email,
        'atef@example.com',
      );
    });

    test('Device parses both isActive and active fields', () {
      final device = Device.fromJson(<String, dynamic>{
        '@id': '/api/devices/1',
        'id': 1,
        'name': 'Serre Nord',
        'location': 'Tunis',
        'active': false,
        'lastSeenAt': '2026-11-26T20:00:00+00:00',
        'owner': '/api/users/2',
        'sensors': ['/api/sensors/1', '/api/sensors/2'],
      });

      expect(device.id, 1);
      expect(device.name, 'Serre Nord');
      expect(device.isActive, isFalse);
      expect(device.ownerId, 2);
      expect(device.sensorIris, ['/api/sensors/1', '/api/sensors/2']);
    });

    test('Sensor normalizes common backend sensor type variants', () {
      expect(
        Sensor.fromJson({'id': 1, 'type': 'temperature', 'unit': '°C'})
            .normalizedType,
        GreenhouseSensorType.temperature,
      );

      expect(
        Sensor.fromJson({'id': 2, 'type': 'air_humidity', 'unit': '%'})
            .normalizedType,
        GreenhouseSensorType.airHumidity,
      );

      expect(
        Sensor.fromJson({'id': 3, 'type': 'soil_moisture', 'unit': '%'})
            .normalizedType,
        GreenhouseSensorType.soilMoisture,
      );

      expect(
        Sensor.fromJson({
          'id': 4,
          'type': 'light_level',
          'unit': 'lux',
          'device': '/api/devices/5',
        }).deviceId,
        5,
      );
    });

    test('Measurement and DeviceCommand parse JSON-LD items', () {
      final m = Measurement.fromJson(<String, dynamic>{
        'id': 10,
        'value': 29,
        'measuredAt': '2026-11-26T21:15:00Z',
        'sensor': '/api/sensors/1',
      });

      expect(m.value, 29.0);
      expect(m.sensorId, 1);

      final cmd = DeviceCommand.fromJson(<String, dynamic>{
        'id': 4,
        'actuator': 'pump',
        'action': 'ON',
        'durationSeconds': 30,
        'status': 'pending',
        'device': '/api/devices/1',
        'createdBy': '/api/users/2',
      });

      expect(cmd.actuator, 'pump');
      expect(cmd.action, 'ON');
      expect(cmd.durationSeconds, 30);
      expect(cmd.deviceId, 1);
    });

    test('DashboardSensorLatest parses status, thresholds, and light alias', () {
      final temp = DashboardSensorLatest.fromJson(<String, dynamic>{
        'id': 1,
        'type': 'temperature',
        'unit': '°C',
        'minThreshold': 15,
        'maxThreshold': 30,
        'value': 35,
        'status': 'high',
        'measuredAt': '2026-12-02T15:48:43+00:00',
      });

      expect(temp.normalizedType, GreenhouseSensorType.temperature);
      expect(temp.status, 'high');
      expect(temp.value, 35.0);
      expect(temp.formattedThresholdRange, '15–30 °C');

      final light = DashboardSensorLatest.fromJson(<String, dynamic>{
        'id': 4,
        'type': 'light',
        'unit': 'lux',
        'value': 620,
        'status': 'normal',
      });

      expect(light.normalizedType, GreenhouseSensorType.lightLevel);
      expect(light.formattedThresholdRange, isNull);
    });

    test('DashboardHistorySeries filters by lookback and sorts chronologically', () {
      final ref = DateTime.utc(2026, 12, 8, 12, 0);
      final series = DashboardHistorySeries.fromJson(<String, dynamic>{
        'sensor': 'temperature',
        'unit': '°C',
        'count': 3,
        'data': [
          {'value': 27.5, 'measuredAt': ref.subtract(const Duration(minutes: 10)).toIso8601String()},
          {'value': 18.0, 'measuredAt': ref.subtract(const Duration(days: 3)).toIso8601String()},
          {'value': 24.0, 'measuredAt': ref.subtract(const Duration(hours: 2)).toIso8601String()},
        ],
      });

      final last24h = series.toSensorReadings(
        GreenhouseSensorType.temperature,
        const Duration(hours: 24),
        referenceTime: ref,
      );

      expect(last24h, hasLength(2));
      expect(last24h[0].temperature, 24.0);
      expect(last24h[1].temperature, 27.5);
    });
  });
}