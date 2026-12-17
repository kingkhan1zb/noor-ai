import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/l10n/phase4_strings.dart';
import '../../../core/learning/kids_games.dart';
import '../../../core/prayer/duas.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Kids games: Arabic letter matching and dua memorisation.
class KidsGamesScreen extends StatelessWidget {
  const KidsGamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.p4('kids.title')),
          bottom: TabBar(
            tabs: <Widget>[
              Tab(text: context.p4('kids.letters')),
              Tab(text: context.p4('kids.dua')),
            ],
          ),
        ),
        body: const TabBarView(
          children: <Widget>[_LetterMatchTab(), _DuaMemoriseTab()],
        ),
      ),
    );
  }
}

class _LetterMatchTab extends StatefulWidget {
  const _LetterMatchTab();

  @override
  State<_LetterMatchTab> createState() => _LetterMatchTabState();
}

class _LetterMatchTabState extends State<_LetterMatchTab> {
  LetterMatchGame _game = LetterMatchGame(pairs: 6);
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _tap(int index) {
    final result = _game.flip(index);
    setState(() {});
    if (result == MatchFlip.secondMismatch) {
      _hideTimer?.cancel();
      _hideTimer = Timer(const Duration(milliseconds: 800), () {
        if (!mounted) return;
        setState(() => _game.clearMismatch());
      });
    }
  }

  void _restart() {
    _hideTimer?.cancel();
    setState(() => _game = LetterMatchGame(pairs: 6));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return NoorPage(
      scrollable: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Icon(Icons.touch_app_outlined, size: 18, color: noor.goldInk),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.p4('kids.lettersHint'), style: theme.textTheme.bodySmall),
                ),
                Text(
                  context.p4('kids.moves', <String, String>{'count': '${_game.moves}'}),
                  style: theme.textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: <Widget>[
              for (var index = 0; index < _game.cards.length; index++)
                _LetterCard(
                  letter: _game.cards[index],
                  visible: _game.matched.contains(index) || _game.flipped.contains(index),
                  matched: _game.matched.contains(index),
                  onTap: () => _tap(index),
                ),
            ],
          ),
          if (_game.finished) ...<Widget>[
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                children: <Widget>[
                  Text(context.p4('kids.win'), style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  FilledButton.tonalIcon(
                    onPressed: _restart,
                    icon: const Icon(Icons.replay_rounded, size: 18),
                    label: Text(context.p4('kids.restart')),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LetterCard extends StatelessWidget {
  const _LetterCard({
    required this.letter,
    required this.visible,
    required this.matched,
    required this.onTap,
  });

  final String letter;
  final bool visible;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    return Semantics(
      button: true,
      label: visible ? letter : context.p4('kids.hiddenCard'),
      child: Material(
        color: matched
            ? noor.gold.withValues(alpha: 0.22)
            : visible
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.7)
                : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NoorRadii.small + 2),
        child: InkWell(
          onTap: matched ? null : onTap,
          borderRadius: BorderRadius.circular(NoorRadii.small + 2),
          child: Center(
            child: Text(
              visible ? letter : '?',
              style: TextStyle(
                fontFamily: NoorFonts.arabicHeading,
                fontSize: 26,
                color: visible ? theme.colorScheme.onSurface : theme.colorScheme.outline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DuaMemoriseTab extends StatefulWidget {
  const _DuaMemoriseTab();

  @override
  State<_DuaMemoriseTab> createState() => _DuaMemoriseTabState();
}

class _DuaMemoriseTabState extends State<_DuaMemoriseTab> {
  Dua? _dua;
  DuaMemoriseRound? _round;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final duas = await DuaLibrary().load();
      Dua? picked;
      for (final dua in duas) {
        if (dua.arabic.split(RegExp(r'\s+')).length >= 4) {
          picked = dua;
          break;
        }
      }
      if (!mounted) return;
      setState(() {
        _dua = picked;
        _round = picked == null
            ? null
            : DuaMemoriseRound(
                arabic: picked.arabic,
                blankEvery: 3,
                random: Random(picked.id.hashCode),
              );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _place(String word) {
    final round = _round;
    final slot = round?.nextEmptySlot;
    if (round == null || slot == null) return;
    setState(() => round.place(slot, word));
  }

  void _clear(int slot) {
    final round = _round;
    if (round == null) return;
    setState(() => round.clear(slot));
  }

  void _reset() {
    final dua = _dua;
    if (dua == null) return;
    setState(() {
      _round = DuaMemoriseRound(
        arabic: dua.arabic,
        blankEvery: 3,
        random: Random(dua.id.hashCode),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final round = _round;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (round == null || !round.playable) {
      return NoorPage(
        scrollable: true,
        maxWidth: 640,
        child: SoftCard(child: Text(context.p4('kids.duaEmpty'))),
      );
    }
    return NoorPage(
      scrollable: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.auto_stories_outlined, size: 18, color: noor.goldInk),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(context.p4('kids.duaHint'), style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Directionality(
                  textDirection: TextDirection.rtl,
                  child: Text(
                    round.displayWords.join(' '),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontFamily: NoorFonts.quran,
                      fontFamilyFallback: const <String>[NoorFonts.quranFallback],
                      fontSize: 22,
                      height: 2,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (var slot = 0; slot < round.blanks.length; slot++)
                      InputChip(
                        label: Text(round.filled[slot] ?? '____'),
                        onDeleted: round.filled[slot] == null ? null : () => _clear(slot),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final word in round.bank)
                      ActionChip(
                        label: Text(
                          word,
                          style: const TextStyle(fontFamily: NoorFonts.quran, fontSize: 18),
                        ),
                        onPressed: () => _place(word),
                      ),
                  ],
                ),
                if (round.solved) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(context.p4('kids.duaDone'), style: theme.textTheme.titleSmall),
                ],
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    if (_dua != null)
                      Expanded(
                        child: Text(
                          _dua!.source,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                    TextButton.icon(
                      onPressed: _reset,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: Text(context.p4('kids.restart')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
