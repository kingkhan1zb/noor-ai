import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/masjid_finder.dart';

const String sampleOverpass = '''
{"elements":[
  {"type":"node","id":1,"lat":24.4686,"lon":54.3612,"tags":{"name":"Grand Mosque"}},
  {"type":"way","id":2,"center":{"lat":24.4700,"lon":54.3650},"tags":{"name":"Masjid Umar"}},
  {"type":"relation","id":3,"center":{"lat":24.4600,"lon":54.3600},"tags":{}},
  {"type":"node","id":1,"lat":1.0,"lon":1.0},
  {"type":"node","id":4},
  {"type":"node","id":5,"lat":999,"lon":1}
]}
''';

void main() {
  group('parsing', () {
    test('reads nodes and centered ways, dropping dupes and bad rows', () {
      final masjids = parseOverpass(sampleOverpass);
      expect(masjids, hasLength(3));
      expect(masjids.first.id, 'node/1');
      expect(masjids.first.name, 'Grand Mosque');
      expect(masjids[1].id, 'way/2');
      expect(masjids[2].name, isEmpty);
    });

    test('bad JSON yields an empty list', () {
      expect(parseOverpass('not json'), isEmpty);
      expect(parseOverpass('{}'), isEmpty);
      expect(parseOverpass('{"elements": 5}'), isEmpty);
    });
  });

  group('distance and bearing', () {
    test('the same point is zero', () {
      expect(masjidDistanceKm(24.0, 54.0, 24.0, 54.0), closeTo(0, 1e-9));
    });

    test('one degree of latitude is about 111 km', () {
      expect(masjidDistanceKm(0, 0, 1, 0), closeTo(111.19, 0.1));
      expect(masjidDistanceKm(0, 0, 0, 1), closeTo(111.19, 0.1));
    });

    test('distance is symmetric', () {
      final a = masjidDistanceKm(24.4, 54.3, 24.5, 54.5);
      final b = masjidDistanceKm(24.5, 54.5, 24.4, 54.3);
      expect(a, closeTo(b, 1e-9));
    });

    test('bearing points north, east, south and west', () {
      expect(masjidBearingDegrees(0, 0, 1, 0), closeTo(0, 1e-6));
      expect(masjidBearingDegrees(0, 0, 0, 1), closeTo(90, 1e-6));
      expect(masjidBearingDegrees(0, 0, -1, 0), closeTo(180, 1e-6));
      expect(masjidBearingDegrees(0, 0, 0, -1), closeTo(270, 1e-6));
    });
  });

  group('ranking and query', () {
    test('nearest first with distance and bearing attached', () {
      final ranked = rankMasjids(
        parseOverpass(sampleOverpass),
        latitude: 24.4686,
        longitude: 54.3612,
      );
      expect(ranked.first.masjid.id, 'node/1');
      expect(ranked.first.distanceKm, closeTo(0, 0.001));
      for (var index = 1; index < ranked.length; index++) {
        expect(
          ranked[index].distanceKm,
          greaterThanOrEqualTo(ranked[index - 1].distanceKm),
        );
      }
    });

    test('query targets Muslim places of worship around the point', () {
      final query = masjidOverpassQuery(latitude: 24.4686, longitude: 54.3612);
      expect(query, contains('around:5000,24.468600,54.361200'));
      expect(query, contains('"religion"="muslim"'));
      expect(query, contains('out center'));
      expect(
        masjidOverpassQuery(latitude: 1, longitude: 2, radiusMeters: 999999),
        contains('around:50000,1.000000,2.000000'),
      );
    });

    test('directions URL carries the destination', () {
      final url = masjidDirectionsUrl(24.4686, 54.3612);
      expect(url, startsWith('https://www.google.com/maps/dir/?api=1'));
      expect(url, contains('destination=24.4686,54.3612'));
    });
  });
}
