import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/reading_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/quran_models.dart';
import '../../../data/models/user_models.dart';
import '../../../state/study_controller.dart';

/// Palette used for note highlights, in reader and in the notes list.
Color verseNoteColor(NoteColor color, {bool night = false}) => switch (color) {
  NoteColor.gold => night ? NoorColors.goldLight : NoorColors.gold,
  NoteColor.emerald => night ? NoorColors.mint : NoorColors.emerald,
  NoteColor.lapis => night ? NoorColors.lapisLight : NoorColors.lapis,
  NoteColor.rose => night ? const Color(0xFFE39AAC) : const Color(0xFFB4516E),
};

String _noteColorLabelKey(NoteColor color) => switch (color) {
  NoteColor.gold => 'reading.noteColorGold',
  NoteColor.emerald => 'reading.noteColorEmerald',
  NoteColor.lapis => 'reading.noteColorLapis',
  NoteColor.rose => 'reading.noteColorRose',
};

/// Opens the note editor for [verse]: colour chips, a multiline note field and
/// save/delete actions. Saving an empty note removes an existing note.
Future<void> showVerseNoteSheet(
  BuildContext context, {
  required Verse verse,
}) async {
  final study = context.read<StudyController>();
  final existing = study.noteFor(verse.globalNumber);
  final text = TextEditingController(text: existing?.note ?? '');
  var color = existing?.color ?? NoteColor.gold;
  final theme = Theme.of(context);

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      context.reading(
                        existing == null
                            ? 'reading.addNote'
                            : 'reading.editNote',
                      ),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    verse.reference,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                context.reading('reading.noteColor'),
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  for (final option in NoteColor.values)
                    ChoiceChip(
                      avatar: CircleAvatar(
                        radius: 8,
                        backgroundColor: verseNoteColor(option),
                      ),
                      label: Text(context.reading(_noteColorLabelKey(option))),
                      selected: color == option,
                      onSelected: (_) => setSheetState(() => color = option),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: text,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: context.reading('reading.noteHint'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  if (existing != null)
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: Text(context.reading('reading.deleteNote')),
                      onPressed: () async {
                        await study.deleteVerseNote(verse.globalNumber);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: Text(context.reading('common.close')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    icon: const Icon(Icons.check_rounded),
                    label: Text(context.reading('reading.saveNote')),
                    onPressed: () async {
                      final body = text.text.trim();
                      if (body.isEmpty) {
                        if (existing != null) {
                          await study.deleteVerseNote(verse.globalNumber);
                        }
                      } else {
                        await study.upsertVerseNote(
                          VerseNote(
                            uid: study.uid ?? '',
                            globalNumber: verse.globalNumber,
                            surahNumber: verse.surahNumber,
                            verseNumber: verse.numberInSurah,
                            note: body,
                            color: color,
                            updatedAt: DateTime.now(),
                          ),
                        );
                      }
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  text.dispose();
}
