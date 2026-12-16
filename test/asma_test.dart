import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/asma_ul_husna.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bundled asset is an honest empty scaffold', () async {
    final names = await AsmaLibrary().load();
    expect(names, isEmpty, reason: 'no name is invented');
  });

  test('parses and sorts reviewed entries', () {
    final names = parseAsma('''
      {"entries":[
        {"number":2,"arabic":"الرحيم","transliteration":"Ar-Rahim","meaning":{"en":"Most Merciful","ur":"بہت رحم کرنے والا"},"audioPath":"asma/2.mp3"},
        {"number":1,"arabic":"الرحمن","meaning":{"en":"Most Compassionate"}}
      ]}
    ''');
    expect(names.map((name) => name.number), <int>[1, 2]);
    expect(names.last.meaning(false), 'Most Merciful');
    expect(names.last.meaning(true), 'بہت رحم کرنے والا');
    expect(names.last.hasAudio, isTrue);
    expect(names.first.hasAudio, isFalse);
  });

  test('drops invalid entries', () {
    final names = parseAsma('''
      {"entries":[
        {"number":0,"arabic":"x"},
        {"number":100,"arabic":"x"},
        {"number":5,"arabic":"  "},
        {"number":6,"arabic":"الله","audioPath":"  "},
        "junk"
      ]}
    ''');
    expect(names, hasLength(1));
    expect(names.single.number, 6);
    expect(names.single.hasAudio, isFalse);
  });

  test('bad JSON yields an empty list', () {
    expect(parseAsma('not json'), isEmpty);
    expect(parseAsma('{}'), isEmpty);
    expect(parseAsma('{"entries": 5}'), isEmpty);
  });
}
