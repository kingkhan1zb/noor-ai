import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/library_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../widgets/noor_ornaments.dart';
import 'hadith_screen.dart';

/// Full text of one hadith with its reference, book and narrator.
class HadithDetailScreen extends StatelessWidget {
  const HadithDetailScreen({super.key, required this.hadith});

  final HadithEntry hadith;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: hadith.copyText));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.strings.library('library.hadith.copied'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.library('library.hadith.detailTitle')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.library('library.hadith.copy'),
            icon: const Icon(Icons.copy_rounded),
            onPressed: () => _copy(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SoftCard(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      NoorIcon(NoorGlyph.book, size: 18, color: noor.goldInk),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          hadith.reference,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (hadith.grade != null) ...<Widget>[
                        const SizedBox(width: 8),
                        NoorBadge(
                          label: hadithGradeLabel(context, hadith),
                          glyph: NoorGlyph.medallion,
                          tint: noor.accent,
                        ),
                      ],
                    ],
                  ),
                  if (hadith.bookName.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(hadith.bookName, style: theme.textTheme.labelSmall),
                  ],
                  const SizedBox(height: 14),
                  GoldRule(width: 120),
                  const SizedBox(height: 14),
                  Text(
                    hadith.text,
                    style: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
              child: Column(
                children: <Widget>[
                  _MetaRow(
                    icon: Icons.library_books_outlined,
                    label: context.strings.library('library.hadith.collection'),
                    value: hadith.collectionName,
                  ),
                  const Divider(height: 1),
                  _MetaRow(
                    icon: Icons.menu_book_outlined,
                    label: context.strings.library('library.hadith.book'),
                    value: hadith.bookName,
                  ),
                  const Divider(height: 1),
                  _MetaRow(
                    icon: Icons.person_outline_rounded,
                    label: context.strings.library('library.hadith.narrator'),
                    value: hadith.narrator ?? '—',
                  ),
                  const Divider(height: 1),
                  _MetaRow(
                    icon: Icons.tag_rounded,
                    label: context.strings.library('library.hadith.number'),
                    value: '${hadith.number}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(context.strings.library('library.hadith.copy')),
            ),
            const SizedBox(height: 12),
            Text(
              context.strings.library('library.hadith.sourceNote'),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: theme.textTheme.labelSmall),
                const SizedBox(height: 2),
                Text(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
