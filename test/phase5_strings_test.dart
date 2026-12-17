import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/phase5_strings.dart';

void main() {
  final tables = <String, Map<String, String>>{
    'ur': phase5StringsUr,
    'ar': phase5StringsAr,
    'hi': phase5StringsHi,
    'bn': phase5StringsBn,
    'fa': phase5StringsFa,
    'id': phase5StringsId,
    'ms': phase5StringsMs,
    'ps': phase5StringsPs,
    'tr': phase5StringsTr,
  };

  test('every language has every Phase 5 key', () {
    final expected = phase5StringsEn.keys.toSet();
    for (final entry in tables.entries) {
      expect(entry.value.keys.toSet(), expected, reason: 'keys in ${entry.key}');
      for (final key in expected) {
        expect(entry.value[key], isNotEmpty, reason: '${entry.key}: $key');
      }
    }
  });

  test('placeholders match the English source', () {
    final placeholder = RegExp(r'\{([a-zA-Z]+)\}');
    for (final entry in tables.entries) {
      for (final source in phase5StringsEn.entries) {
        final expected = placeholder
            .allMatches(source.value)
            .map((match) => match.group(1))
            .toSet();
        final actual = placeholder
            .allMatches(entry.value[source.key] ?? '')
            .map((match) => match.group(1))
            .toSet();
        expect(actual, expected, reason: '${entry.key}: ${source.key}');
      }
    }
  });
}
