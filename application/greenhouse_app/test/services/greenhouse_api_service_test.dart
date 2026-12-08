import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:greenhouse_app/models/auth_session.dart';
import 'package:greenhouse_app/models/device.dart';
import 'package:greenhouse_app/models/sensor.dart';
import 'package:greenhouse_app/services/api_exception.dart';
import 'package:greenhouse_app/services/greenhouse_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const session = AuthSession(
    token: 'jwt-xyz',
    userId: 2,
    email: 'atef@example.com',
    firstName: 'Atef',
    lastName: 'B',
  );

  group('GreenhouseApiService', () {
    test('fetches devices, paginated measurements, and maps snapshot accurately', () async {
      final client = MockClient((request) async {
        expect(request.headers['Accept'], 'application/ld+json');
        expect(request.headers['Authorization'], 'Bearer jwt-xyz');

        if (request.url.path == '/api/devices') {
          return http.Response(
            jsonEncode({
              '@type': 'Collection',
              'member': [
                {
                  'id': 1,
                  'name': 'Serre Principale',
                  'location': 'Jardin',
                  'isActive': true,
                  'lastSeenAt': '2026-11-26T22:00:00Z',
                  'owner': '/api/users/2',
                },
                {
                  'id': 99,
                  'name': 'Autre Serre',
                  'isActive': true,
                  'owner': '/api/users/5',
                },
              ],
            }),
            200,
          );
        }

        if (request.url.path == '/api/sensors') {
          return http.Response(
            jsonEncode({
              '@type': 'Collection',
              'member': [
                {'id': 10, 'type': 'temperature', 'unit': '°C', 'device': '/api/devices/1'},
                {'id': 11, 'type': 'air_humidity', 'unit': '%', 'device': '/api/devices/1'},
                {'id': 12, 'type': 'soil_moisture', 'unit': '%', 'device': '/api/devices/1'},
                {'id': 13, 'type': 'light_level', 'unit': 'lux', 'device': '/api/devices/1'},
                {'id': 14, 'type': 'temperature', 'unit': '°C', 'device': '/api/devices/99'},
              ],
            }),
            200,
          );
        }

        if (request.url.path == '/api/measurements' &&
            request.url.queryParameters['page'] != '2') {
          return http.Response(
            jsonEncode({
              '@type': 'Collection',
              'member': [
                {
                  'id': 1,
                  'value': 24.0,
                  'measuredAt': '2026-11-26T20:00:00Z',
                  'sensor': '/api/sensors/10',
                },
                {
                  'id': 2,
                  'value': 60.0,
                  'measuredAt': '2026-11-26T20:00:00Z',
                  'sensor': '/api/sensors/11',
                },
              ],
              'view': {'next': '/api/measurements?page=2'},
            }),
            200,
          );
        }

        if (request.url.path == '/api/measurements' &&
            request.url.queryParameters['page'] == '2') {
          return http.Response(
            jsonEncode({
              '@type': 'Collection',
              'member': [
                {
                  'id': 3,
                  'value': 29.5,
                  'measuredAt': '2026-11-26T22:00:00Z',
                  'sensor': '/api/sensors/10',
                },
                {
                  'id': 4,
                  'value': 42.0,
                  'measuredAt': '2026-11-26T22:00:00Z',
                  'sensor': '/api/sensors/12',
                },
                {
                  'id': 5,
                  'value': 820.0,
                  'measuredAt': '2026-11-26T22:00:00Z',
                  'sensor': '/api/sensors/13',
                },
              ],
            }),
            200,
          );
        }

        return http.Response('Not found', 404);
      });

      final api = GreenhouseApiService(session: session, client: client);
      final devices = await api.fetchUserDevices();
      expect(devices, hasLength(1));
      expect(devices.first.name, 'Serre Principale');

      final snapshot = await api.fetchDeviceSnapshot(devices.first);
      expect(snapshot.sensors, hasLength(4));
      expect(snapshot.measurements, hasLength(5));

      final latest = snapshot.latestReading;
      expect(latest, isNotNull);
      expect(latest!.temperature, 29.5);
      expect(latest.airHumidity, 60.0);
      expect(latest.soilMoisture, 42.0);
      expect(latest.lightLevel, 820.0);

      final history = snapshot.historyForLookback(
        const Duration(hours: 24),
        referenceTime: DateTime.utc(2026, 11, 26, 22, 30),
      );
      expect(history, hasLength(2));
      expect(history.first.temperature, 24.0);
      expect(history.last.temperature, 29.5);
      // Pre-seeded so soilMoisture is not 0.0 on the first bucket.
      expect(history.first.soilMoisture, 42.0);
    });

    test('sendCommand sends JSON-LD payload with device and user IRIs', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/commands');
        expect(
          request.headers['Content-Type'],
          startsWith('application/ld+json'),
        );
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['actuator'], 'pump');
        expect(body['action'], 'ON');
        expect(body['durationSeconds'], 30);
        expect(body['device'], '/api/devices/1');
        expect(body['createdBy'], '/api/users/2');

        return http.Response(
          jsonEncode({
            'id': 55,
            'actuator': 'pump',
            'action': 'ON',
            'durationSeconds': 30,
            'status': 'pending',
            'device': '/api/devices/1',
            'createdBy': '/api/users/2',
          }),
          201,
        );
      });

      final api = GreenhouseApiService(session: session, client: client);
      final cmd = await api.sendCommand(
        deviceId: 1,
        actuator: 'pump',
        action: 'ON',
        durationSeconds: 30,
      );

      expect(cmd.id, 55);
      expect(cmd.status, 'pending');
    });

    test('fetchMeasurementsSnapshot skips devices and sensors endpoints', () async {
      final calledPaths = <String>[];
      final client = MockClient((request) async {
        calledPaths.add(request.url.path);
        return http.Response(
          jsonEncode({
            '@type': 'Collection',
            'member': [
              {
                'id': 1,
                'value': 26.2,
                'measuredAt': '2026-11-26T22:00:00Z',
                'sensor': '/api/sensors/10',
              },
            ],
          }),
          200,
        );
      });

      final api = GreenhouseApiService(session: session, client: client);
      const device = Device(id: 1, name: 'Serre', isActive: true);
      const sensors = [
        Sensor(id: 10, type: 'temperature', unit: '°C', deviceIri: '/api/devices/1'),
      ];

      final snapshot = await api.fetchMeasurementsSnapshot(device, sensors);
      expect(calledPaths, ['/api/measurements']);
      expect(snapshot.latestReading?.temperature, 26.2);
    });

    test('times out cleanly when collection endpoint hangs', () async {
      final completer = Completer<http.Response>();
      final api = GreenhouseApiService(
        session: session,
        client: MockClient((_) => completer.future),
        requestTimeout: const Duration(milliseconds: 50),
      );

      await expectLater(
        api.fetchUserDevices,
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('timed out'),
          ),
        ),
      );
    });

    test('checkHealth, fetchAlerts, and markAlertAsRead call new backend endpoints', () async {
      final calls = <String>[];
      final client = MockClient((request) async {
        calls.add('${request.method} ${request.url.path}');
        if (request.url.path == '/api/health') {
          return http.Response(
            jsonEncode({'status': 'ok', 'database': 'connected'}),
            200,
          );
        }
        if (request.url.path == '/api/alerts') {
          return http.Response(
            jsonEncode([
              {
                'id': 3,
                'sensor': 'temperature',
                'type': 'THRESHOLD_HIGH',
                'message': 'Temperature trop élevée : 36.0 °C (seuil : 15 - 32)',
                'isRead': false,
                'createdAt': '2026-12-08T16:00:00+00:00',
              },
            ]),
            200,
          );
        }
        if (request.url.path == '/api/alerts/3/read' && request.method == 'PATCH') {
          return http.Response(
            jsonEncode({'status': 'updated', 'id': 3}),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final api = GreenhouseApiService(session: session, client: client);
      expect(await api.checkHealth(), isTrue);

      final alerts = await api.fetchAlerts();
      expect(alerts, hasLength(1));
      expect(alerts.first.id, 3);
      expect(alerts.first.type, 'THRESHOLD_HIGH');
      expect(alerts.first.isRead, isFalse);

      await api.markAlertAsRead(3);
      expect(
        calls,
        ['GET /api/health', 'GET /api/alerts', 'PATCH /api/alerts/3/read'],
      );
    });

    test('fetchDashboardLatest and fetchDashboardHistory support latest and light fallback', () async {
      final requestedUris = <String>[];
      final client = MockClient((request) async {
        requestedUris.add('${request.url.path}?${request.url.query}');
        if (request.url.path == '/api/dashboard/latest') {
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'type': 'temperature',
                'unit': '°C',
                'minThreshold': 15,
                'maxThreshold': 30,
                'value': 35,
                'status': 'high',
                'measuredAt': '2026-12-02T15:48:43+00:00',
              },
              {
                'id': 4,
                'type': 'light',
                'unit': 'lux',
                'minThreshold': 200,
                'maxThreshold': 800,
                'value': 640,
                'status': 'normal',
                'measuredAt': '2026-12-02T15:49:43+00:00',
              },
            ]),
            200,
          );
        }

        if (request.url.path == '/api/dashboard/history') {
          final sensor = request.url.queryParameters['sensor'];
          if (sensor == 'light_level') {
            return http.Response(jsonEncode({'error': 'Sensor not found'}), 404);
          }
          if (sensor == 'light') {
            return http.Response(
              jsonEncode({
                'sensor': 'light',
                'unit': 'lux',
                'count': 1,
                'data': [
                  {'value': 640, 'measuredAt': '2026-12-02T15:49:43+00:00'},
                ],
              }),
              200,
            );
          }
        }
        return http.Response('Not found', 404);
      });

      final api = GreenhouseApiService(session: session, client: client);
      final latest = await api.fetchDashboardLatest();
      expect(latest, hasLength(2));
      final combined = GreenhouseApiService.buildReadingFromDashboardLatest(latest);
      expect(combined?.temperature, 35.0);
      expect(combined?.lightLevel, 640.0);

      final lightHistory = await api.fetchDashboardHistory(
        sensorType: 'light_level',
        limit: 50,
      );
      expect(lightHistory.sensor, 'light');
      expect(lightHistory.data.single.value, 640.0);
      expect(requestedUris, [
        '/api/dashboard/latest?',
        '/api/dashboard/history?sensor=light_level&limit=50',
        '/api/dashboard/history?sensor=light&limit=50',
      ]);
    });
  });
}
