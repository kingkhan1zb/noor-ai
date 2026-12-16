import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/data/models/user_models.dart';
import 'package:noor_ai/data/repositories/quran_asset_repository.dart';
import 'package:noor_ai/data/repositories/study_repository_impl.dart';
import 'package:noor_ai/data/sources/in_memory_study_data_source.dart';
import 'package:noor_ai/state/study_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late InMemoryStudyDataSource dataSource;
  late QuranAssetRepository quran;

  setUp(() async {
    dataSource = InMemoryStudyDataSource(now: DateTime(2026, 1, 15));
    quran = QuranAssetRepository();
    await quran.load();
  });

  test('verse notes round-trip through the repository', () async {
    final repository = StudyRepositoryImpl(dataSource);
    await repository.hydrate('demo-user');
    final study = StudyController(quran: quran, repository: repository);

    final verse = quran
        .versesForSurah(112)
        .firstWhere((v) => v.globalNumber == 6222);
    await study.upsertVerseNote(
      VerseNote(
        uid: 'demo-user',
        globalNumber: verse.globalNumber,
        surahNumber: verse.surahNumber,
        verseNumber: verse.numberInSurah,
        note: 'A reflection',
        color: NoteColor.lapis,
        updatedAt: DateTime(2026, 1, 15),
      ),
    );

    expect(study.noteFor(6222)?.note, 'A reflection');
    expect(study.noteFor(6222)?.color, NoteColor.lapis);

    // A fresh repository hydrates the note from storage.
    final reloaded = StudyRepositoryImpl(dataSource);
    await reloaded.hydrate('demo-user');
    expect(reloaded.verseNotes[6222]?.note, 'A reflection');
    expect(reloaded.verseNotes[6222]?.color, NoteColor.lapis);

    await study.deleteVerseNote(6222);
    expect(study.noteFor(6222), isNull);
  });

  test(
    'bookmark collections persist and older docs default to General',
    () async {
      final repository = StudyRepositoryImpl(dataSource);
      await repository.hydrate('demo-user');

      // The seeded bookmark predates collections.
      expect(
        repository.bookmarks.single.collection,
        Bookmark.defaultCollection,
      );

      final verse = quran
          .versesForSurah(112)
          .firstWhere((v) => v.globalNumber == 6222);
      await repository.setBookmarkCollection(verse, 'Hifz');

      final reloaded = StudyRepositoryImpl(dataSource);
      await reloaded.hydrate('demo-user');
      expect(reloaded.bookmarks.single.collection, 'Hifz');

      // Bookmarks without a collection field still parse.
      final legacy = Bookmark.fromJson(<String, dynamic>{
        'id': 'demo-user_1',
        'uid': 'demo-user',
        'surahNumber': 1,
        'verseNumber': 1,
        'globalNumber': 1,
        'createdAt': '2026-01-01T00:00:00.000Z',
      });
      expect(legacy.collection, 'General');
    },
  );
}
