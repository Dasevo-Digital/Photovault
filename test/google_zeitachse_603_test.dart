import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:photo_vault/services/google_zeitachse.dart';
import 'package:photo_vault/services/gpx.dart';

void main() {
  group('Google-Zeitachse (#603)', () {
    test('Records.json, mit timestamp und timestampMs', () {
      final spur = liesZeitachse(
        jsonEncode({
          'locations': [
            {
              'latitudeE7': 481371790,
              'longitudeE7': 115753820,
              'timestamp': '2019-07-01T10:00:00.000Z',
            },
            {
              'latitudeE7': 481400000,
              'longitudeE7': 115800000,
              'timestampMs': '1561975200000', // 2019-07-01T10:00:00Z
            },
          ],
        }),
      );
      expect(spur, hasLength(2));
      expect(spur.first.breite, closeTo(48.137179, 1e-6));
      expect(spur.last.zeit, DateTime.utc(2019, 7, 1, 10));
    });

    test('Semantic Location History: Aufenthalt wird gefüllt', () {
      final spur = liesZeitachse(
        jsonEncode({
          'timelineObjects': [
            {
              'placeVisit': {
                'location': {'latitudeE7': 450000000, 'longitudeE7': 70000000},
                'duration': {
                  'startTimestamp': '2020-08-01T09:00:00Z',
                  'endTimestamp': '2020-08-01T11:00:00Z',
                },
              },
            },
            {
              'activitySegment': {
                'startLocation': {
                  'latitudeE7': 450000000,
                  'longitudeE7': 70000000,
                },
                'endLocation': {
                  'latitudeE7': 451000000,
                  'longitudeE7': 71000000,
                },
                'duration': {
                  'startTimestamp': '2020-08-01T11:00:00Z',
                  'endTimestamp': '2020-08-01T11:40:00Z',
                },
                'simplifiedRawPath': {
                  'points': [
                    {
                      'latE7': 450500000,
                      'lngE7': 70500000,
                      'timestamp': '2020-08-01T11:20:00Z',
                    },
                  ],
                },
              },
            },
          ],
        }),
      );
      // Zwei Stunden in Schritten von 20 Minuten: 7 Punkte, dazu die
      // drei des Weges.
      expect(spur, hasLength(10));
      // Mitten im Aufenthalt ist man noch dort.
      final mitte = ortZurZeit(spur, DateTime.utc(2020, 8, 1, 10, 10));
      expect(mitte!.breite, closeTo(45, 1e-9));
    });

    test('Export vom Telefon: Android und iPhone', () {
      final android = liesZeitachse(
        jsonEncode({
          'semanticSegments': [
            {
              'startTime': '2024-05-01T12:00:00.000+02:00',
              'endTime': '2024-05-01T12:30:00.000+02:00',
              'timelinePath': [
                {
                  'point': '48.1234567°, 11.1234567°',
                  'time': '2024-05-01T12:05:00.000+02:00',
                },
              ],
            },
          ],
          'rawSignals': [
            {
              'position': {
                'LatLng': '48.2°, 11.2°',
                'timestamp': '2024-05-01T12:10:00.000+02:00',
              },
            },
          ],
        }),
      );
      expect(android, hasLength(2));
      expect(android.first.zeit, DateTime.utc(2024, 5, 1, 10, 5));

      final iphone = liesZeitachse(
        jsonEncode([
          {
            'startTime': '2024-05-02T08:00:00.000+02:00',
            'endTime': '2024-05-02T09:00:00.000+02:00',
            'activity': {'start': 'geo:48.1,11.5', 'end': 'geo:48.2,11.6'},
          },
          {
            'startTime': '2024-05-02T09:00:00.000+02:00',
            'endTime': '2024-05-02T10:00:00.000+02:00',
            'timelinePath': [
              {
                'point': 'geo:48.3,11.7',
                'durationMinutesOffsetFromStartTime': '15',
              },
            ],
          },
        ]),
      );
      expect(iphone.map((p) => p.zeit), [
        DateTime.utc(2024, 5, 2, 6),
        DateTime.utc(2024, 5, 2, 7),
        DateTime.utc(2024, 5, 2, 7, 15),
      ]);
    });

    test('kein JSON, oder JSON ohne Punkte', () {
      expect(
        () => liesZeitachse('<gpx/>'),
        throwsA(
          isA<GpxFehler>().having((f) => f.grund, 'grund', GpxAbbruch.unlesbar),
        ),
      );
      expect(
        () => liesZeitachse('{"foo": 1}'),
        throwsA(
          isA<GpxFehler>().having((f) => f.grund, 'grund', GpxAbbruch.leer),
        ),
      );
    });
  });
}
