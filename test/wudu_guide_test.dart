import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/prayer_school.dart';
import 'package:noor_ai/core/prayer/wudu_guide.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled guide', () {
    late WuduNamazGuide guide;

    setUpAll(() async {
      guide = await WuduGuideLibrary().load();
    });

    test('has Wudu and Namaz steps in order', () {
      expect(guide.wudu.steps.length, greaterThanOrEqualTo(8));
      expect(guide.namaz.steps.length, greaterThanOrEqualTo(8));
      expect(guide.wudu.steps.first.id, 'wudu-niyyah');
      expect(guide.namaz.steps.first.id, 'namaz-qibla');
      final ids = <String>[
        for (final step in <GuideStep>[...guide.wudu.steps, ...guide.namaz.steps]) step.id,
      ];
      expect(ids.toSet(), hasLength(ids.length), reason: 'ids are unique');
    });

    test('every step has a bilingual title and an honest empty detail', () {
      for (final step in <GuideStep>[...guide.wudu.steps, ...guide.namaz.steps]) {
        expect(step.titleEn, isNotEmpty, reason: step.id);
        expect(step.titleUr, isNotEmpty, reason: step.id);
        expect(step.hasDetail, isFalse, reason: 'no AI-written ruling: ${step.id}');
        expect(step.status, 'pending_review');
      }
    });

    test('references are valid and the guide is not curated', () {
      for (final ref in <GuideRef>[...guide.wudu.refs, ...guide.namaz.refs]) {
        expect(ref.surah, inInclusiveRange(1, 114));
        expect(ref.ayah, greaterThan(0));
      }
      expect(guide.curated, isFalse);
      expect(guide.note, contains('not a fatwa'));
    });
  });

  group('parsing', () {
    test('bad input yields an empty guide', () {
      expect(parseWuduNamazGuide('not json').wudu.steps, isEmpty);
      expect(parseWuduNamazGuide('{}').namaz.steps, isEmpty);
    });

    test('reads a step with a detail', () {
      final guide = parseWuduNamazGuide('''
        {"wudu":{"steps":[{"id":"a","title":{"en":"T","ur":"ٹ"},"detail":{"en":"D","ur":""},"status":"reviewed"}]}}
      ''');
      final step = guide.wudu.steps.single;
      expect(step.title(false), 'T');
      expect(step.title(true), 'ٹ');
      expect(step.detail(false), 'D');
      expect(step.hasDetail, isTrue);
    });

    test('rejects out-of-range references', () {
      expect(GuideRef.fromJson(<String, dynamic>{'surah': 0, 'ayah': 1}), isNull);
      expect(GuideRef.fromJson(<String, dynamic>{'surah': 115, 'ayah': 1}), isNull);
      expect(GuideRef.fromJson(<String, dynamic>{'surah': 2}), isNull);
      expect(GuideRef.fromJson(<String, dynamic>{'surah': 2, 'ayah': 255})?.label, '2:255');
    });

    test('school variants win over the shared detail', () {
      final guide = parseWuduNamazGuide('''
        {"wudu":{"steps":[
          {"id":"a","title":{"en":"T","ur":"ٹ"},"detail":{"en":"common","ur":""},
           "variants":{"hanafi":{"detail":{"en":"hanafi detail","ur":"حنفی تفصیل"},"status":"reviewed"}}}
        ]}}
      ''');
      final step = guide.wudu.steps.single;
      expect(step.hasDetailFor(PrayerSchool.hanafi), isTrue);
      expect(step.detailFor(PrayerSchool.hanafi, false), 'hanafi detail');
      expect(step.detailFor(PrayerSchool.hanafi, true), 'حنفی تفصیل');
      expect(step.detailFor(PrayerSchool.shafi, false), 'common');
      expect(step.variantFor(PrayerSchool.shafi), isNull);
    });
  });
}
