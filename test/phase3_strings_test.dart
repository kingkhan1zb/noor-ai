import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/phase3_strings.dart';

void main() {
  test('every language has every Phase 3 key', () {
    final tables = <String, Map<String, String>>{
      'ur': phase3StringsUr,
      'ar': phase3StringsAr,
      'hi': phase3StringsHi,
      'bn': phase3StringsBn,
      'fa': phase3StringsFa,
      'id': phase3StringsId,
      'ms': phase3StringsMs,
      'ps': phase3StringsPs,
      'tr': phase3StringsTr,
    };
    final expected = phase3StringsEn.keys.toSet();
    for (final entry in tables.entries) {
      expect(
        entry.value.keys.toSet(),
        expected,
        reason: 'missing or extra keys in ${entry.key}',
      );
      for (final key in expected) {
        expect(entry.value[key], isNotEmpty, reason: '${entry.key}: $key');
      }
    }
  });

  test('placeholders match the English source', () {
    final placeholder = RegExp(r'\{([a-zA-Z]+)\}');
    final tables = <Map<String, String>>[
      phase3StringsUr,
      phase3StringsAr,
      phase3StringsHi,
      phase3StringsBn,
      phase3StringsFa,
      phase3StringsId,
      phase3StringsMs,
      phase3StringsPs,
      phase3StringsTr,
    ];
    for (final table in tables) {
      for (final entry in phase3StringsEn.entries) {
        final expected = placeholder
            .allMatches(entry.value)
            .map((match) => match.group(1))
            .toSet();
        final actual = placeholder
            .allMatches(table[entry.key] ?? '')
            .map((match) => match.group(1))
            .toSet();
        expect(actual, expected, reason: entry.key);
      }
    }
  });
}
