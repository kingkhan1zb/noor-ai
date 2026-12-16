import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/data/sources/study_cache.dart';

void main() {
  group('PendingStudyOp', () {
    test('upsert round-trips through JSON with its data', () {
      final op = PendingStudyOp.upsert(
        collection: 'bookmarks',
        docId: 'b1',
        data: <String, dynamic>{'surah': 2, 'verse': 255},
      );

      final decoded = PendingStudyOp.fromJson(op.toJson());

      expect(decoded.op, PendingStudyOp.upsertOp);
      expect(decoded.isUpsert, isTrue);
      expect(decoded.collection, 'bookmarks');
      expect(decoded.docId, 'b1');
      expect(decoded.data, <String, dynamic>{'surah': 2, 'verse': 255});
    });

    test('remove round-trips without data', () {
      const op = PendingStudyOp(
        op: PendingStudyOp.removeOp,
        collection: 'hifzPlans',
        docId: 'p1',
      );

      final decoded = PendingStudyOp.fromJson(op.toJson());

      expect(decoded.isUpsert, isFalse);
      expect(decoded.data, isNull);
    });
  });

  group('StudyCache.applyOp', () {
    test('adds a new document and stamps the doc id', () {
      final result = StudyCache.applyOp(
        <String, List<Map<String, dynamic>>>{},
        PendingStudyOp.upsert(
          collection: 'bookmarks',
          docId: 'b1',
          data: <String, dynamic>{'surah': 1},
        ),
      );

      expect(result['bookmarks'], <Map<String, dynamic>>[
        <String, dynamic>{'surah': 1, 'id': 'b1'},
      ]);
    });

    test('replaces an existing document in place', () {
      final result = StudyCache.applyOp(
        <String, List<Map<String, dynamic>>>{
          'bookmarks': <Map<String, dynamic>>[
            <String, dynamic>{'id': 'b1', 'surah': 1},
            <String, dynamic>{'id': 'b2', 'surah': 2},
          ],
        },
        PendingStudyOp.upsert(
          collection: 'bookmarks',
          docId: 'b1',
          data: <String, dynamic>{'surah': 10},
        ),
      );

      expect(result['bookmarks'], <Map<String, dynamic>>[
        <String, dynamic>{'surah': 10, 'id': 'b1'},
        <String, dynamic>{'id': 'b2', 'surah': 2},
      ]);
    });

    test('removes the last document and drops the empty collection', () {
      final result = StudyCache.applyOp(<String, List<Map<String, dynamic>>>{
        'bookmarks': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'b1'},
        ],
      }, PendingStudyOp.remove(collection: 'bookmarks', docId: 'b1'));

      expect(result, isEmpty);
    });

    test('does not mutate the input snapshot', () {
      final snapshot = <String, List<Map<String, dynamic>>>{
        'bookmarks': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'b1'},
        ],
      };

      StudyCache.applyOp(
        snapshot,
        PendingStudyOp.remove(collection: 'bookmarks', docId: 'b1'),
      );

      expect(snapshot['bookmarks'], hasLength(1));
    });
  });
}
