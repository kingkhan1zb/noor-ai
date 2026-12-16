import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/data/sources/backup_service.dart';

void main() {
  const service = BackupService();

  const sample = <String, List<Map<String, dynamic>>>{
    'users': <Map<String, dynamic>>[
      <String, dynamic>{'id': 'user-1', 'displayName': 'Reader'},
    ],
    'bookmarks': <Map<String, dynamic>>[
      <String, dynamic>{'id': 'user-1_1', 'globalNumber': 1},
    ],
  };

  test('encode/decode round-trips a backup as pretty JSON', () {
    final json = service.encode(sample);

    expect(json, contains('\n  '));
    expect(service.decode(json), sample);
  });

  test('decode rejects malformed JSON', () {
    expect(
      () => service.decode('{not json'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('decode rejects a payload that is not an object', () {
    expect(
      () => service.decode('[1, 2, 3]'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('decode rejects collections that are not lists', () {
    expect(
      () => service.decode('{"users": {}}'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('decode rejects documents that are not objects', () {
    expect(
      () => service.decode('{"users": [1]}'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('decode rejects an empty backup', () {
    expect(
      () => service.decode('{}'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  test('parseBackup applies the same validation', () {
    expect(parseBackup(service.encode(sample)), sample);
  });
}
