import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/l10n/companion_strings.dart';
import '../../../core/l10n/misc_strings.dart';
import '../../../core/l10n/noor_l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/noor_icons.dart';
import '../../../core/theme/noor_motion.dart';
import '../../../data/models/user_models.dart';
import '../../../data/sources/chat_history_store.dart';
import '../../../data/sources/transcription_client.dart';
import '../../../state/ai_controller.dart';
import '../../../state/study_controller.dart';
import '../reading/reader_screen.dart';
import '../tajweed/tajweed_screen.dart';
import '../../widgets/disclaimer_banner.dart';
import '../../widgets/noor_ornaments.dart';

class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});

  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  final _request = TextEditingController();
  final TranscriptionClient _transcription = TranscriptionClient();
  Timer? _timer;
  Duration _elapsed = Duration.zero;
  bool _recording = false;
  bool _transcribing = false;
  bool _historyRequested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_historyRequested) return;
    _historyRequested = true;
    unawaited(context.read<AiController>().loadHistory());
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_disposeTranscription());
    _request.dispose();
    super.dispose();
  }

  Future<void> _disposeTranscription() async {
    await _transcription.cancel();
    await _transcription.dispose();
  }

  String _clock(Duration duration) {
    final minutes = duration.inMinutes.toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _voiceError(TranscriptionException error) {
    final strings = context.strings;
    return switch (error.code) {
      TranscriptionError.unsupported => strings.companion('companion.voice.unsupported'),
      TranscriptionError.notConfigured => strings.companion('companion.voice.notConfigured'),
      TranscriptionError.permission => strings.companion('companion.voice.permission'),
      TranscriptionError.empty => strings.companion('companion.voice.empty'),
      TranscriptionError.network ||
      TranscriptionError.timeout =>
        strings.companion('companion.voice.network'),
      _ => strings
          .companion('companion.voice.failed')
          .replaceFirst('{reason}', error.message),
    };
  }

  Future<void> _toggleRecording() async {
    if (_transcribing) return;
    if (_recording) {
      await _stopRecording();
      return;
    }
    try {
      await _transcription.start();
      if (!mounted) {
        await _transcription.cancel();
        return;
      }
      setState(() {
        _recording = true;
        _elapsed = Duration.zero;
      });
      final startedAt = DateTime.now();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _elapsed = DateTime.now().difference(startedAt));
      });
    } on TranscriptionException catch (error) {
      if (!mounted) return;
      _showMessage(_voiceError(error));
    }
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    _timer = null;
    setState(() {
      _recording = false;
      _transcribing = true;
    });
    try {
      final text = await _transcription.stopAndTranscribe();
      if (!mounted) return;
      if (text.trim().isEmpty) {
        _showMessage(context.strings.companion('companion.voice.empty'));
        return;
      }
      _request.text = text.trim();
      _request.selection = TextSelection.collapsed(offset: _request.text.length);
    } on TranscriptionException catch (error) {
      if (mounted) _showMessage(_voiceError(error));
    } finally {
      if (mounted) setState(() => _transcribing = false);
    }
  }

  Future<void> _openHistory(AiController ai) async {
    final strings = context.strings;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
            ),
            child: ChangeNotifierProvider<AiController>.value(
              value: ai,
              child: Consumer<AiController>(
                builder: (context, controller, _) {
                  final conversations = controller.conversations;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 10, 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                strings.companion('companion.history.title'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                controller.newConversation();
                                Navigator.of(sheetContext).pop();
                              },
                              icon: const Icon(Icons.add_comment_outlined, size: 18),
                              label: Text(strings.companion('companion.history.new')),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: conversations.isEmpty
                            ? Padding(
                                padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 28),
                                child: Text(
                                  strings.companion('companion.history.empty'),
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: conversations.length,
                                itemBuilder: (context, index) {
                                  final conversation = conversations[index];
                                  final title = conversation.title.trim().isEmpty
                                      ? strings.companion('companion.history.untitled')
                                      : conversation.title;
                                  final active =
                                      controller.activeConversation?.id == conversation.id;
                                  return ListTile(
                                    selected: active,
                                    leading: Icon(
                                      active
                                          ? Icons.chat_bubble_rounded
                                          : Icons.chat_bubble_outline_rounded,
                                    ),
                                    title: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      strings
                                          .companion('companion.history.messages')
                                          .replaceFirst(
                                            '{count}',
                                            '${conversation.messages.length}',
                                          ),
                                    ),
                                    trailing: IconButton(
                                      tooltip: strings.companion('companion.history.delete'),
                                      onPressed: () => _confirmDelete(
                                        sheetContext,
                                        controller,
                                        conversation,
                                      ),
                                      icon: const Icon(Icons.delete_outline_rounded),
                                    ),
                                    onTap: () {
                                      unawaited(controller.loadConversation(conversation.id));
                                      Navigator.of(sheetContext).pop();
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AiController controller,
    Conversation conversation,
  ) async {
    final strings = context.strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.companion('companion.history.deleteTitle')),
        content: Text(strings.companion('companion.history.deleteBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.companion('companion.history.delete')),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.deleteConversation(conversation.id);
  }

  @override
  Widget build(BuildContext context) {
    final ai = context.watch<AiController>();
    final study = context.watch<StudyController>();
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final plan = ai.selected;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.misc('misc.companion.title')),
        actions: <Widget>[
          IconButton(
            tooltip: strings.companion('companion.history.title'),
            onPressed: () => _openHistory(ai),
            icon: const Icon(Icons.history_rounded),
          ),
          IconButton(
            tooltip: strings.companion('companion.history.new'),
            onPressed: () {
              ai.newConversation();
              _request.clear();
            },
            icon: const Icon(Icons.add_comment_outlined),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 18),
            child: NoorIcon(NoorGlyph.noor, size: 22, color: noor.goldInk),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          const Padding(
            padding: EdgeInsetsDirectional.fromSTEB(20, 8, 20, 6),
            child: DisclaimerBanner(),
          ),
          Expanded(
            child: NoorPage(
              scrollable: true,
              maxWidth: 760,
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const _IntroBubble(),
                  const SizedBox(height: 16),
                  SoftCard(
                    padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            const NoorAvatar(size: 30),
                            const SizedBox(width: 10),
                            Text(
                              strings.misc('misc.companion.askPlan'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_recording) ...<Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: theme.colorScheme.error,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${strings.companion('companion.voice.recording')} · ${_clock(_elapsed)}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _stopRecording,
                                icon: const Icon(Icons.stop_rounded, size: 18),
                                label: Text(strings.companion('companion.voice.stop')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (_transcribing) ...<Widget>[
                          Padding(
                            padding: const EdgeInsetsDirectional.only(bottom: 8),
                            child: Row(
                              children: <Widget>[
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  strings.companion('companion.voice.transcribing'),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                        TextField(
                          controller: _request,
                          maxLines: 3,
                          maxLength: 240,
                          decoration: InputDecoration(
                            hintText: strings.misc('misc.companion.hint'),
                            prefixIcon: const Icon(Icons.edit_note_rounded),
                            suffixIcon: !_transcription.supported
                                ? null
                                : Padding(
                                    padding: const EdgeInsetsDirectional.only(end: 4),
                                    child: IconButton(
                                      tooltip: _recording
                                          ? strings.companion('companion.voice.stop')
                                          : strings.companion('companion.voice.start'),
                                      onPressed: _transcribing ? null : _toggleRecording,
                                      icon: _transcribing
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            )
                                          : Icon(
                                              _recording
                                                  ? Icons.stop_circle_rounded
                                                  : Icons.mic_rounded,
                                              color: _recording ? theme.colorScheme.error : null,
                                            ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FilledButton.icon(
                          onPressed: ai.busy || _recording || _transcribing
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  final text = _request.text;
                                  ai.generatePlan(text);
                                  if (text.trim().isNotEmpty) _request.clear();
                                },
                          icon: const NoorIcon(NoorGlyph.noor, size: 18),
                          label: Text(
                            ai.busy
                                ? strings.misc('misc.companion.generating')
                                : strings.misc('misc.companion.generate'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Icon(Icons.cloud_off_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(ai.configurationSummary, style: theme.textTheme.bodySmall),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (ai.activeMessages.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    _ConversationTranscript(messages: ai.activeMessages),
                  ],
                  if (ai.notice != null) ...<Widget>[
                    const SizedBox(height: 12),
                    _NoticeBubble(text: ai.notice!, tint: noor.goldInk),
                  ],
                  if (ai.fallbackReason != null && ai.selected?.source != 'llm') ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      strings
                          .misc('misc.companion.fallback')
                          .replaceFirst('{reason}', ai.fallbackReason ?? ''),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (ai.busy) ...<Widget>[
                    const SizedBox(height: 14),
                    const _TypingBubble(),
                  ],
                  const SizedBox(height: 16),
                  AnimatedSize(
                    duration: noorReduceMotion(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: plan == null
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: NoorFadeRise(
                              key: ValueKey<String>(plan.id),
                              child: _PlanCard(plan: plan, study: study),
                            ),
                          ),
                  ),
                  const SizedBox(height: 16),
                  SectionHeader(
                    title: strings.misc('misc.companion.recentPlans'),
                    subtitle: strings.misc('misc.companion.cachedOffline'),
                  ),
                  const SizedBox(height: 12),
                  if (ai.plans.isEmpty)
                    SoftCard(
                      child: Row(
                        children: <Widget>[
                          NoorIcon(NoorGlyph.book, size: 26, color: noor.goldInk),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              strings.misc('misc.companion.noPlans'),
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...ai.plans.take(6).map(
                          (saved) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SoftCard(
                              padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
                              onTap: () => ai.selectPlan(saved),
                              child: Row(
                                children: <Widget>[
                                  NoorIcon(
                                    saved.source == 'llm' ? NoorGlyph.noor : NoorGlyph.dome,
                                    size: 22,
                                    color: saved.source == 'llm' ? noor.goldInk : noor.accent,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          saved.summary,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${saved.source} · ${saved.steps.length} '
                                          '${strings.misc('misc.companion.steps')}',
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                                ],
                              ),
                            ),
                          ),
                        ),
                  const SizedBox(height: 12),
                  Text(
                    strings.misc('misc.companion.datasetNote'),
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NoorAvatar extends StatelessWidget {
  const NoorAvatar({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            noor.gold.withValues(alpha: 0.30),
            noor.accent.withValues(alpha: 0.16),
          ],
        ),
        border: Border.all(color: noor.gold.withValues(alpha: 0.5)),
      ),
      child: Center(
        child: NoorIcon(
          NoorGlyph.noor,
          size: size * 0.58,
          color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
          filled: true,
        ),
      ),
    );
  }
}

class _IntroBubble extends StatelessWidget {
  const _IntroBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const NoorAvatar(size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: const BorderRadiusDirectional.only(
                topStart: Radius.circular(4),
                topEnd: Radius.circular(18),
                bottomStart: Radius.circular(18),
                bottomEnd: Radius.circular(18),
              ),
              border: Border.all(color: noor.gold.withValues(alpha: 0.18)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  strings.misc('misc.companion.introTitle'),
                  style: theme.textTheme.titleSmall?.copyWith(fontFamily: NoorFonts.heading),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.misc('misc.companion.introBody'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NoticeBubble extends StatelessWidget {
  const _NoticeBubble({required this.text, required this.tint});

  final String text;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(NoorRadii.medium),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: <Widget>[
          NoorIcon(NoorGlyph.noor, size: 15, color: tint),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

class _ConversationTranscript extends StatelessWidget {
  const _ConversationTranscript({required this.messages});

  final List<ChatMessage> messages;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var index = 0; index < messages.length; index++) ...<Widget>[
            _MessageBubble(message: messages[index]),
            if (index != messages.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final isUser = message.isUser;
    final tint = isUser ? noor.accent : noor.goldInk;
    return Align(
      alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.08),
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(14),
            topEnd: const Radius.circular(14),
            bottomStart: Radius.circular(isUser ? 14 : 4),
            bottomEnd: Radius.circular(isUser ? 4 : 14),
          ),
          border: Border.all(color: tint.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              strings.companion(isUser ? 'companion.role.you' : 'companion.role.noor'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: tint,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(message.text, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        const NoorAvatar(size: 30),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.6)),
          ),
          child: const _TypingDots(),
        ),
      ],
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noorReduceMotion(context)) {
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final noor = NoorTheme.of(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (index) {
            final t = (_controller.value + index / 3) % 1;
            final pulse = (1 - (t * 2 - 1).abs()).clamp(0.0, 1.0).toDouble();
            return Padding(
              padding: EdgeInsetsDirectional.only(end: index == 2 ? 0 : 6),
              child: Transform.scale(
                scale: 0.8 + pulse * 0.35,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: noor.accent.withValues(alpha: 0.35 + pulse * 0.55),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({required this.plan, required this.study});

  final AiPlan plan;
  final StudyController study;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final strings = context.strings;
    final sourceKey = 'misc.companion.source.${plan.source}';
    final sourceLabel = strings.misc(sourceKey);
    return SoftCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 18, 18),
      borderColor: noor.gold.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: noor.isDark ? 0.5 : 0.8),
                  borderRadius: BorderRadius.circular(NoorRadii.pill),
                ),
                child: Text(
                  sourceLabel == sourceKey ? plan.source.toUpperCase() : sourceLabel,
                  style: TextStyle(
                    fontFamily: NoorFonts.body,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                  ),
                ),
              ),
              const Spacer(),
              NoorBadge(
                label: '${plan.focusMinutes} ${strings.misc('misc.companion.minutes')}',
                glyph: NoorGlyph.lantern,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            plan.summary,
            style: theme.textTheme.titleMedium?.copyWith(
              fontFamily: NoorFonts.heading,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          ...List<Widget>.generate(plan.steps.length, (index) {
            final step = plan.steps[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: noor.accent.withValues(alpha: 0.14),
                      border: Border.all(color: noor.accent.withValues(alpha: 0.35)),
                    ),
                    child: Center(
                      child: Text(
                        '${index + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: noor.isDark ? NoorColors.mintSoft : NoorColors.emeraldDeep,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(step, style: theme.textTheme.bodyMedium)),
                ],
              ),
            );
          }),
          Divider(height: 26, color: noor.gold.withValues(alpha: 0.18)),
          Row(
            children: <Widget>[
              NoorIcon(NoorGlyph.noor, size: 15, color: noor.goldInk),
              const SizedBox(width: 6),
              Text(strings.misc('misc.companion.revisionTip'), style: theme.textTheme.titleSmall),
            ],
          ),
          const SizedBox(height: 6),
          Text(plan.revisionTip),
          if (plan.verses.isNotEmpty) ...<Widget>[
            const SizedBox(height: 18),
            Text(strings.misc('misc.companion.suggestedRanges'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            ...plan.verses.map((verse) {
              final surahNumber = verse.surahNumber;
              final surah = study.quran.surahs.where((s) => s.number == surahNumber).firstOrNull;
              final surahLabel = surah?.englishName ??
                  strings.misc('misc.companion.surahFallback').replaceFirst('{number}', '$surahNumber');
              return InkWell(
                borderRadius: BorderRadius.circular(NoorRadii.small),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ReaderScreen(
                      surahNumber: surahNumber,
                      initialVerse: verse.startVerse,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: <Widget>[
                      NoorIcon(NoorGlyph.rehal, size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '$surahLabel · ${verse.startVerse}–${verse.endVerse}',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(verse.reason, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
                    ],
                  ),
                ),
              );
            }),
          ],
          if (plan.quizRuleIds.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: plan.quizRuleIds
                  .map((id) => ActionChip(
                        label: Text(id.replaceAll('_', ' ')),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => const TajweedScreen()),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
