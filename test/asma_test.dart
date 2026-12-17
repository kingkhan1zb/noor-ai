import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/asma_ul_husna.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled asset has 99 attributed names', () async {
    final content = await AsmaLibrary().load();
    expect(content.names, hasLength(99));
    expect(content.names.map((name) => name.number).toSet(), hasLength(99));
    expect(content.names.first.number, 1);
    expect(content.names.last.number, 99);
    expect(content.source, contains('github.com'));
    expect(content.license, isNotEmpty);
    expect(content.curated, isFalse);
    for (final name in content.names) {
      expect(name.arabic, isNotEmpty, reason: '${name.number}');
      expect(name.meaningEn, isNotEmpty, reason: '${name.number}');
      expect(name.meaningUr, isNotEmpty, reason: '${name.number}');
    }
  });

  test('parses and sorts entries with meanings and Qur’an refs', () {
    final content = parseAsma('''
      {"source":"example","entries":[
        {"number":2,"arabic":"الرحيم","transliteration":"Ar-Rahim","meaning":{"en":"Most Merciful","ur":"بہت رحم کرنے والا"},"quranRefs":["1:3"],"audioPath":"asma/2.mp3"},
        {"number":1,"arabic":"الرحمن","meaning":{"en":"Most Compassionate"}}
      ]}
    ''');
    expect(content.names.map((name) => name.number), <int>[1, 2]);
    expect(content.source, 'example');
    expect(content.names.last.meaning(false), 'Most Merciful');
    expect(content.names.last.meaning(true), 'بہت رحم کرنے والا');
    expect(content.names.last.quranRefs, <String>['1:3']);
    expect(content.names.last.hasAudio, isTrue);
    expect(content.names.first.hasAudio, isFalse);
  });

  test('drops invalid entries', () {
    final content = parseAsma('''
      {"entries":[
        {"number":0,"arabic":"x"},
        {"number":100,"arabic":"x"},
        {"number":5,"arabic":"  "},
        {"number":6,"arabic":"الله","audioPath":"  "},
        "junk"
      ]}
    ''');
    expect(content.names, hasLength(1));
    expect(content.names.single.number, 6);
    expect(content.names.single.hasAudio, isFalse);
  });

  test('bad JSON yields empty content', () {
    expect(parseAsma('not json').names, isEmpty);
    expect(parseAsma('{}').names, isEmpty);
    expect(parseAsma('{"entries": 5}').names, isEmpty);
  });
}
