import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/learning/quiz.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled quiz', () {
    late QuizContent content;

    setUpAll(() async {
      content = await QuizLibrary().load();
    });

    test('Qur\'an level 1 has the verified surah questions', () {
      final quran = content.levelFor(QuizSubject.quran, 1);
      expect(quran.questions, hasLength(5));
      for (final question in quran.questions) {
        expect(question.subject, QuizSubject.quran);
        expect(question.level, 1);
        expect(question.source, isNotEmpty);
        expect(question.answerIndex, inInclusiveRange(0, question.options.length - 1));
      }
    });

    test('Seerah and Hadith stay empty until reviewed content exists', () {
      expect(content.levelFor(QuizSubject.seerah, 1).isEmpty, isTrue);
      expect(content.levelFor(QuizSubject.hadith, 1).isEmpty, isTrue);
      expect(content.curated, isFalse);
    });
  });

  group('parsing', () {
    test('bad input yields empty content', () {
      expect(parseQuiz('not json').levels, isEmpty);
      expect(parseQuiz('{}').levels, isEmpty);
    });

    test('drops invalid questions and keeps valid ones', () {
      final content = parseQuiz('''
        {"levels":[{"subject":"hadith","level":2,"questions":[
          {"id":"ok","question":{"en":"Q","ur":"س"},"options":[{"en":"A"},{"en":"B"}],"answerIndex":1,"source":"S"},
          {"id":"","question":{"en":"Q"},"options":[{"en":"A"},{"en":"B"}],"answerIndex":0},
          {"id":"bad-index","question":{"en":"Q"},"options":[{"en":"A"},{"en":"B"}],"answerIndex":5},
          {"id":"one-option","question":{"en":"Q"},"options":[{"en":"A"}],"answerIndex":0}
        ]}]}
      ''');
      final level = content.levelFor(QuizSubject.hadith, 2);
      expect(level.questions, hasLength(1));
      expect(level.questions.single.id, 'ok');
      expect(level.questions.single.answer.en, 'B');
    });

    test('subjects default to Qur\'an and levels sort', () {
      final content = parseQuiz('''
        {"levels":[
          {"subject":"quran","level":2,"questions":[]},
          {"subject":"quran","level":1,"questions":[]},
          {"subject":"weird","level":1,"questions":[]}
        ]}
      ''');
      expect(content.levelsOf(QuizSubject.quran).map((level) => level.level), <int>[1, 1, 2]);
      expect(content.levels.last.subject, QuizSubject.quran);
    });
  });

  group('QuizSession', () {
    QuizQuestion question(int answer) => QuizQuestion(
          id: 'q$answer',
          subject: QuizSubject.quran,
          level: 1,
          question: const QuizText(en: 'Q'),
          options: const <QuizText>[QuizText(en: 'A'), QuizText(en: 'B')],
          answerIndex: answer,
        );

    test('scores correct answers and ignores repeats', () {
      final session = QuizSession(<QuizQuestion>[question(0), question(1)]);
      expect(session.answer(0), isTrue);
      expect(session.score, 1);
      expect(session.answer(1), isFalse, reason: 'already answered');
      session.next();
      expect(session.answer(0), isTrue);
      expect(session.score, 1);
      session.next();
      expect(session.finished, isTrue);
      expect(session.ratio, 0.5);
      expect(session.passed, isFalse);
    });

    test('rejects out-of-range options', () {
      final session = QuizSession(<QuizQuestion>[question(0)]);
      expect(session.answer(-1), isFalse);
      expect(session.answer(2), isFalse);
      expect(session.answered, isFalse);
    });

    test('passes at 60 percent', () {
      final session = QuizSession(<QuizQuestion>[for (var index = 0; index < 5; index++) question(0)]);
      for (var index = 0; index < 5; index++) {
        session.answer(index < 3 ? 0 : 1);
        session.next();
      }
      expect(session.score, 3);
      expect(session.ratio, closeTo(0.6, 1e-9));
      expect(session.passed, isTrue);
    });

    test('empty session never passes', () {
      final session = QuizSession(const <QuizQuestion>[]);
      expect(session.finished, isTrue);
      expect(session.passed, isFalse);
    });
  });

  group('levels', () {
    test('level 1 is open and the next needs the previous pass', () {
      expect(quizLevelUnlocked(subject: QuizSubject.quran, level: 1, passed: <String>{}), isTrue);
      expect(quizLevelUnlocked(subject: QuizSubject.quran, level: 2, passed: <String>{}), isFalse);
      expect(
        quizLevelUnlocked(subject: QuizSubject.quran, level: 2, passed: <String>{'quran:1'}),
        isTrue,
      );
      expect(
        quizLevelUnlocked(subject: QuizSubject.hadith, level: 2, passed: <String>{'quran:1'}),
        isFalse,
      );
    });
  });
}
