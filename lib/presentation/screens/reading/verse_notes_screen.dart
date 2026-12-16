import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/reading_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../data/models/user_models.dart';
import '../../../state/study_controller.dart';
import '../../widgets/noor_ornaments.dart';
import 'reader_screen.dart';
import 'verse_note_sheet.dart';

/// All saved verse notes, grouped by surah. Tapping one reopens the reader at
/// that ayah.
class VerseNotesScreen extends StatelessWidget {
  const VerseNotesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final notes = study.verseNotes.values.toList()
      ..sort((a, b) {
        final bySurah = a.surahNumber.compareTo(b.surahNumber);
        return bySurah != 0 ? bySurah : a.verseNumber.compareTo(b.verseNumber);
      });
    final grouped = <int, List<VerseNote>>{};
    for (final note in notes) {
      (grouped[note.surahNumber] ??= <VerseNote>[]).add(note);
    }
    final surahNames = <int, String>{
      for (final surah in study.quran.surahs) surah.number: surah.englishName,
    };

    return Scaffold(
      appBar: AppBar(title: Text(context.reading('reading.myNotes'))),
      body: notes.isEmpty
          ? NoorEmptyState(
              title: context.reading('reading.noNotesTitle'),
              message: context.reading('reading.noNotesBody'),
              glyph: NoorGlyph.book,
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 32),
                  children: <Widget>[
                    for (final entry in grouped.entries) ...<Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          4,
                          10,
                          4,
                          8,
                        ),
                        child: Row(
                          children: <Widget>[
                            NoorIcon(
                              NoorGlyph.star8,
                              size: 13,
                              color: noor.goldInk,
                              strokeWidth: 1.4,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                surahNames[entry.key] ?? '${entry.key}',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontFamily: NoorFonts.heading,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              context.reading(
                                'reading.notesCount',
                                <String, Object>{'count': entry.value.length},
                              ),
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      for (final note in entry.value)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(bottom: 8),
                          child: SoftCard(
                            key: Key('note_entry_${note.globalNumber}'),
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              14,
                              12,
                              14,
                              12,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ReaderScreen(
                                  surahNumber: note.surahNumber,
                                  initialVerse: note.verseNumber,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  width: 10,
                                  height: 10,
                                  margin: const EdgeInsets.only(top: 5),
                                  decoration: BoxDecoration(
                                    color: verseNoteColor(
                                      note.color,
                                      night: noor.isDark,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '${note.surahNumber}:${note.verseNumber}',
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              fontFeatures: const <FontFeature>[
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                      if (note.note
                                          .trim()
                                          .isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 4),
                                        Text(
                                          note.note,
                                          maxLines: 4,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
