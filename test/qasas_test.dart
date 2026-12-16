import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/l10n/noor_l10n.dart';
import 'package:noor_ai/core/l10n/qasas_strings.dart';
import 'package:noor_ai/core/qasas/qasas.dart';
import 'package:noor_ai/core/qasas/qasas_audio_cache.dart';
import 'package:noor_ai/core/qasas/qasas_progress.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled content', () {
    late QasasContent content;

    setUpAll(() async {
      content = await QasasLibrary().load();
    });

    test('lists all 25 prophets in timeline order', () {
      expect(content.prophets, hasLength(25));
      expect(content.prophets.map((story) => story.order), List<int>.generate(25, (i) => i + 1));
      expect(content.prophets.map((story) => story.id).toSet(), hasLength(25));
    });

    test('the five starting prophets have chapter outlines', () {
      final withChapters = content.prophets.where((story) => story.hasChapters).map((story) => story.id);
      expect(withChapters, containsAll(<String>['adam', 'nuh', 'ibrahim', 'yusuf', 'musa']));
      expect(withChapters, hasLength(5));
      for (final story in content.prophets.where((story) => story.hasChapters)) {
        for (final chapter in story.chapters) {
          expect(chapter.id, isNotEmpty);
          expect(chapter.ayahRefs, isNotEmpty, reason: chapter.id);
          expect(chapter.sources, isNotEmpty, reason: chapter.id);
          expect(chapter.lessons, isEmpty, reason: 'no AI-written lessons yet: ${chapter.id}');
          expect(chapter.hasText, isFalse, reason: 'prose waits for review: ${chapter.id}');
          expect(chapter.hasNarration, isFalse, reason: chapter.id);
        }
      }
    });

    test('every ayah reference is in range and every name is present', () {
      for (final story in content.prophets) {
        expect(story.name.en, isNotEmpty);
        expect(story.name.ur, isNotEmpty);
        expect(story.arabicName, isNotEmpty);
        for (final ref in story.ayahRefs) {
          expect(ref.surah, inInclusiveRange(1, 114));
          expect(ref.ayah, greaterThan(0));
        }
      }
    });

    test('the kids quiz only has valid answers', () {
      expect(content.quiz, hasLength(5));
      for (final question in content.quiz) {
        expect(question.options, isNotEmpty);
        expect(question.answerIndex, inInclusiveRange(0, question.options.length - 1));
        expect(question.question.en, isNotEmpty);
      }
    });

    test('the scaffold is explicitly not curated', () {
      expect(content.curated, isFalse);
      expect(content.note, contains('Structural scaffold'));
    });
  });

  group('parsing', () {
    test('bad input yields an empty content', () {
      expect(parseQasas('not json').prophets, isEmpty);
      expect(parseQasas('{}').prophets, isEmpty);
    });

    test('ayah refs reject out-of-range values', () {
      expect(AyahRef.fromJson(<String, dynamic>{'surah': 0, 'ayah': 1}), isNull);
      expect(AyahRef.fromJson(<String, dynamic>{'surah': 115, 'ayah': 1}), isNull);
      expect(AyahRef.fromJson(<String, dynamic>{'surah': 2}), isNull);
      expect(AyahRef.fromJson(<String, dynamic>{'surah': 2, 'ayah': 30})?.label, '2:30');
    });

    test('a minimal payload parses and sorts by order', () {
      final content = parseQasas(jsonEncode(<String, dynamic>{
        'prophets': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'b', 'order': 2, 'name': <String, String>{'en': 'B'}, 'arabicName': 'ب'},
          <String, dynamic>{'id': 'a', 'order': 1, 'name': <String, String>{'en': 'A'}, 'arabicName': 'ا'},
        ],
      }));
      expect(content.prophets.map((story) => story.id), <String>['a', 'b']);
      expect(content.prophets.first.hasChapters, isFalse);
    });
  });

  group('progress', () {
    test('bookmarks toggle per chapter and round-trip', () {
      var progress = const QasasProgress();
      expect(progress.isBookmarked('adam', 'c1'), isFalse);
      progress = progress.toggleBookmark('adam', 'c1');
      expect(progress.isBookmarked('adam', 'c1'), isTrue);
      final restored = QasasProgress.fromJson(progress.toJson());
      expect(restored.isBookmarked('adam', 'c1'), isTrue);
      progress = progress.toggleBookmark('adam', 'c1');
      expect(progress.isBookmarked('adam', 'c1'), isFalse);
    });

    test('one position per story is shared across modes', () {
      var progress = const QasasProgress();
      progress = progress.withPosition(
        'yusuf',
        const QasasPosition(chapterId: 'yusuf-trial', paragraphIndex: 2, mode: 'text'),
      );
      expect(progress.positionFor('yusuf')?.chapterId, 'yusuf-trial');
      progress = progress.withPosition(
        'yusuf',
        progress.positionFor('yusuf')!.copyWith(audioSeconds: 61, mode: 'listen'),
      );
      expect(progress.positionFor('yusuf')?.chapterId, 'yusuf-trial');
      expect(progress.positionFor('yusuf')?.paragraphIndex, 2);
      expect(progress.positionFor('yusuf')?.audioSeconds, 61);
      expect(progress.positionFor('yusuf')?.mode, 'listen');
      final restored = QasasProgress.fromJson(progress.toJson());
      expect(restored.positionFor('yusuf')?.audioSeconds, 61);
    });

    test('font scale is clamped and tolerates corrupt data', () {
      expect(const QasasProgress().withFontScale(0.1).fontScale, QasasProgress.minFontScale);
      expect(const QasasProgress().withFontScale(9).fontScale, QasasProgress.maxFontScale);
      final restored = QasasProgress.fromJson(<String, dynamic>{
        'bookmarks': <dynamic>['bad', 'adam/c1'],
        'positions': <String, dynamic>{
          'adam': <String, dynamic>{'chapterId': ''},
          'nuh': <String, dynamic>{'chapterId': 'ark', 'audioSeconds': -4},
        },
        'fontScale': 99,
      });
      expect(restored.bookmarks, <String>{'adam/c1'});
      expect(restored.positions.keys, <String>['nuh']);
      expect(restored.positionFor('nuh')?.audioSeconds, 0);
      expect(restored.fontScale, QasasProgress.maxFontScale);
    });
  });

  group('read-and-listen highlight', () {
    test('paragraph starts are read in order', () {
      const paragraphs = <QasasParagraph>[
        QasasParagraph(text: LocalizedText(en: 'a'), audioStartSeconds: 0),
        QasasParagraph(text: LocalizedText(en: 'b')),
        QasasParagraph(text: LocalizedText(en: 'c'), audioStartSeconds: 12),
      ];
      expect(paragraphAudioStarts(paragraphs), <int?>[0, null, 12]);
    });

    test('the active paragraph follows the position, never guessing', () {
      expect(activeParagraphIndex(<int?>[0, 10, 20], Duration.zero), 0);
      expect(activeParagraphIndex(<int?>[0, 10, 20], const Duration(seconds: 9)), 0);
      expect(activeParagraphIndex(<int?>[0, 10, 20], const Duration(seconds: 10)), 1);
      expect(activeParagraphIndex(<int?>[0, 10, 20], const Duration(seconds: 25)), 2);
      expect(activeParagraphIndex(<int?>[null, null], const Duration(seconds: 25)), isNull);
      expect(activeParagraphIndex(<int?>[10, 20], const Duration(seconds: 5)), isNull);
      expect(activeParagraphIndex(const <int?>[], Duration.zero), isNull);
    });
  });

  group('audio cache names', () {
    test('sanitises ids into a single safe file name', () {
      expect(qasasAudioFileName('adam', 'adam-in-quran'), 'adam--adam-in-quran.mp3');
      expect(qasasAudioFileName('../a', 'b/c'), '___a--b_c.mp3');
      expect(qasasAudioFileName('a', 'b'), isNot(contains('/')));
      expect(qasasAudioFileName('a', 'b'), isNot(contains('\\')));
    });
  });

  group('localisation', () {
    test('every language resolves the Qasas title', () {
      for (final language in AppLanguage.values) {
        final title = NoorStrings(language).qasas('qasas.title');
        expect(title, isNotEmpty);
        expect(title, isNot('qasas.title'), reason: 'missing ${language.code}');
      }
    });

    test('placeholders are filled', () {
      expect(
        NoorStrings(AppLanguage.english).qasas(
          'qasas.chapters',
          <String, String>{'count': '3'},
        ),
        contains('3'),
      );
    });
  });
}
