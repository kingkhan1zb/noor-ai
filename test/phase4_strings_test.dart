import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/phase4_strings.dart';

void main() {
  final tables = <String, Map<String, String>>{
    'ur': phase4StringsUr,
    'ar': phase4StringsAr,
    'hi': phase4StringsHi,
    'bn': phase4StringsBn,
    'fa': phase4StringsFa,
    'id': phase4StringsId,
    'ms': phase4StringsMs,
    'ps': phase4StringsPs,
    'tr': phase4StringsTr,
  };

  test('every language has every Phase 4 key', () {
    final expected = phase4StringsEn.keys.toSet();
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
      for (final source in phase4StringsEn.entries) {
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
