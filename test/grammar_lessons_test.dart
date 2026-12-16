import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('grammar lessons are complete and every example is Qur’anic text', () {
    final lessonsFile = File('assets/seed/grammar_lessons.json');
    expect(lessonsFile.existsSync(), isTrue);
    final lessons = jsonDecode(lessonsFile.readAsStringSync()) as List<dynamic>;
    expect(lessons.length, inInclusiveRange(8, 12));

    final dataset =
        jsonDecode(File('assets/quran/quran_dataset.json').readAsStringSync())
            as Map<String, dynamic>;
    final verses = <String, String>{
      for (final item in dataset['verses'] as List<dynamic>)
        '${(item as Map<String, dynamic>)['surahNumber']}:${item['numberInSurah']}':
            item['arabic'] as String,
    };

    final ids = <String>{};
    for (final raw in lessons) {
      final lesson = raw as Map<String, dynamic>;
      for (final key in <String>['id', 'titleEn', 'titleUr', 'bodyEn', 'bodyUr']) {
        expect(
          (lesson[key] as String?)?.trim(),
          isNotEmpty,
          reason: '$key in ${lesson['id']}',
        );
      }
      expect(ids.add(lesson['id'] as String), isTrue, reason: 'duplicate id');
      final examples = lesson['examples'] as List<dynamic>;
      expect(examples, isNotEmpty);
      for (final rawExample in examples) {
        final example = rawExample as Map<String, dynamic>;
        final reference = example['reference'] as String;
        final arabic = example['arabic'] as String;
        expect(verses.containsKey(reference), isTrue, reason: 'unknown reference $reference');
        expect(
          verses[reference]!.contains(arabic),
          isTrue,
          reason: '$reference is not real Qur’an text',
        );
        expect(example['meaning'], isNotEmpty);
        expect(example['explanationEn'], isNotEmpty);
        expect(example['explanationUr'], isNotEmpty);
      }
    }
  });
}
