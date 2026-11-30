import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/app_controller.dart';
import '../visits/domain/clinical_rules.dart';
import 'demo_scenarios.dart';
import 'voice_controller.dart';
import 'widgets/mic_button.dart';
import 'widgets/visit_card.dart';

class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key, this.scenarioId, this.autostart = false, this.autoplay = false});
  final String? scenarioId;
  final bool autostart;
  final bool autoplay;

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  final _typed = TextEditingController();
  bool _showTyping = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(voiceControllerProvider);
    final sc = demoScenarios.where((d) => d.id == widget.scenarioId).firstOrNull;
    if (sc != null && current.scenario?.id != sc.id) {
      // Deep link (e.g. /voice?scenario=high_risk): start the scenario here.
      WidgetsBinding.instance.addPostFrameCallback((_) => _c.startSession(scenario: sc));
    }
    if (widget.autoplay && sc != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _c.autoplay());
    }
    if (widget.autostart) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(voiceControllerProvider.notifier).startListening());
    }
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  VoiceController get _c => ref.read(voiceControllerProvider.notifier);

  Future<void> _close() async {
    final v = ref.read(voiceControllerProvider);
    if (v.phase != VoicePhase.saved && v.hasDraft) await _c.cancelVisit();
    if (mounted) context.pop();
  }

  void _toggleMic(VoiceState v) => v.phase == VoicePhase.recording ? _c.stopListening() : _c.startListening();

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(voiceControllerProvider);
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final demoEngine = v.isDemoEngine;
    final showTyping = _showTyping || (demoEngine && v.scenario == null);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close_rounded, size: 28), onPressed: _close, tooltip: s.t('cancel')),
          title: Text(v.phase == VoicePhase.saved ? s.t('savedTitle') : s.t('newVisit')),
          actions: [
            _EngineChip(engineId: v.engineId),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: PhoneFrame(
            child: Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
                  if (v.scenario != null) _DemoScript(),
                  if (v.engineNote != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Pill(v.engineNote!, icon: Icons.swap_horiz_rounded, color: AppColors.warning),
                    ),
                  _AssistantBubble(text: v.prompt, onSpeak: _c.repeatPrompt),
                  if (v.phase == VoicePhase.saved) ...[const SizedBox(height: 12), _SavedPanel()],
                  if (v.phase == VoicePhase.recording && v.partial.isNotEmpty || v.transcripts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _TranscriptCard(
                      text: v.phase == VoicePhase.recording && v.partial.isNotEmpty ? v.partial : v.transcripts.last,
                      source: v.transcriptionSource,
                      noisy: v.noisy,
                    ),
                  ],
                  if (v.ask == AskKind.disambiguation) ...[
                    const SizedBox(height: 12),
                    for (final b in v.candidates)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(12),
                            leading: CategoryAvatar(b.category),
                            title: Text(s.name(b), style: Theme.of(context).textTheme.titleMedium),
                            subtitle: Text('${s.t('ward')} ${b.ward} · ${s.localName(b.husbandNameLocal)} · ${s.category(b.category)}'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _c.chooseBeneficiary(b),
                          ),
                        ),
                      ),
                  ],
                  if (v.ask == AskKind.language) ...[
                    const SizedBox(height: 12),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      for (final l in AppLanguage.values)
                        FilledButton.tonal(onPressed: () => _c.chooseLanguage(l), child: Text(l.nativeName)),
                    ]),
                  ],
                  if (v.beneficiary != null) ...[
                    const SizedBox(height: 14),
                    _HighRiskPreview(),
                    VisitCard(onEdit: (field) => _editField(field, s)),
                  ],
                ]),
              ),
              _BottomControls(
                onMic: () => _toggleMic(v),
                onToggleTyping: () => setState(() => _showTyping = !_showTyping),
                showTyping: showTyping,
                typed: _typed,
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _editField(String field, S s) async {
    final ctrl = TextEditingController();
    final isBp = field == 'bp' || field == 'bp_dia';
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('f_${field == 'bp_dia' ? 'bp' : field}')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.text,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
          decoration: InputDecoration(hintText: isBp ? '120/80' : s.t('enterValue')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(s.t('save'))),
        ],
      ),
    );
    if (value != null && value.trim().isNotEmpty) _c.setFieldManually(field, value);
  }
}

class _EngineChip extends ConsumerWidget {
  const _EngineChip({required this.engineId});
  final String engineId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (label, color) = switch (engineId) {
      'wispr_flow' => ('Wispr Flow', AppColors.primary),
      'whisper' => ('Whisper', AppColors.primary),
      'device' => ('On-device', AppColors.primary),
      _ => ('DEMO', AppColors.warning),
    };
    return Pill(label, icon: Icons.graphic_eq_rounded, color: color, filled: engineId == 'demo');
  }
}

class _AssistantBubble extends StatelessWidget {
  const _AssistantBubble({required this.text, required this.onSpeak});
  final String text;
  final VoidCallback onSpeak;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        decoration: BoxDecoration(
          color: AppColors.sage,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(22),
          ),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: CircleAvatar(radius: 16, backgroundColor: AppColors.primary, child: Icon(Icons.support_agent_rounded, size: 18, color: Colors.white)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: Text(text, key: ValueKey(text), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, height: 1.4)),
            ),
          ),
          IconButton(onPressed: onSpeak, icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary), tooltip: 'Phir suniye'),
        ]),
      );
}

class _TranscriptCard extends StatelessWidget {
  const _TranscriptCard({required this.text, required this.source, required this.noisy});
  final String text;
  final String source;
  final bool noisy;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: noisy ? AppColors.warning : AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.format_quote_rounded, color: AppColors.textSecondary, size: 18),
            const SizedBox(width: 4),
            Expanded(child: Text('Transcript · $source', style: Theme.of(context).textTheme.labelSmall)),
            if (source == 'demo' || source == 'typed') const DemoBadge(),
            if (noisy) ...[const SizedBox(width: 6), const Pill('noisy', color: AppColors.warning, icon: Icons.hearing_disabled_rounded)],
          ]),
          const SizedBox(height: 6),
          Text(text, style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic, height: 1.4)),
        ]),
      );
}

class _DemoScript extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(voiceControllerProvider);
    final next = ref.read(speechEnginesProvider).demo.peekNext;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.warningSoft, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        const DemoBadge(),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            next == null ? 'Scripted scenario complete' : 'Tap the mic — DEMO voice will say:\n“$next”',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.text),
          ),
        ),
        if (next != null)
          TextButton.icon(
            onPressed: () => ref.read(voiceControllerProvider.notifier).autoplay(),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Auto-play'),
          ),
      ]),
    );
  }
}

class _HighRiskPreview extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(voiceControllerProvider);
    final s = S(ref.watch(appControllerProvider.select((a) => a.language)));
    final reasons = ClinicalRules.standard.riskReasons(v.fields, v.type ?? VisitType.general);
    if (reasons.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger, width: 1.5),
      ),
      child: Row(children: [
        const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.t('highRiskBanner'), style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w800, fontSize: 17)),
            Text('${reasons.join('; ')}\n${s.t('notDiagnosis')}', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
      ]),
    );
  }
}

class _SavedPanel extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(voiceControllerProvider);
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final visit = app.visits.where((x) => x.id == v.savedVisit?.id).firstOrNull ?? v.savedVisit!;
    final fu = v.savedFollowup == null ? null : app.followups.where((f) => f.id == v.savedFollowup!.id).firstOrNull;
    final alert = fu == null ? null : app.alertFor(fu.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 36),
            const SizedBox(width: 10),
            Expanded(child: Text(s.t('saved'), style: Theme.of(context).textTheme.titleLarge)),
            SyncIcon(visit.syncStatus, size: 28),
          ]),
          const SizedBox(height: 6),
          Text(switch (visit.syncStatus) {
            SyncStatus.pending => s.t('savedOffline'),
            SyncStatus.demoLocal => s.t('savedOnDevice'),
            SyncStatus.synced => s.t('allSynced'),
            SyncStatus.failed => s.t('ds_failed'),
          }, style: Theme.of(context).textTheme.bodySmall),
          if (fu != null) ...[
            const Divider(height: 24),
            Row(children: [
              const Icon(Icons.assignment_late_rounded, color: AppColors.danger),
              const SizedBox(width: 8),
              Expanded(child: Text(s.followupStatus(fu.status), style: const TextStyle(fontWeight: FontWeight.w700))),
              Pill(s.followupStatus(fu.status), color: followupColor(fu.status)),
            ]),
            if (alert != null) ...[
              const SizedBox(height: 8),
              Pill(s.delivery(alert.deliveryStatus),
                  icon: Icons.notifications_active_outlined,
                  color: alert.deliveryStatus == DeliveryStatus.delivered ? AppColors.success : AppColors.offlineGrey),
            ],
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton(onPressed: () => context.pop(), child: Text(s.t('backHome'))),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => ref.read(voiceControllerProvider.notifier).startSession(),
                icon: const Icon(Icons.mic_rounded),
                label: Text(s.t('newVisit')),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _BottomControls extends ConsumerWidget {
  const _BottomControls({required this.onMic, required this.onToggleTyping, required this.showTyping, required this.typed});
  final VoidCallback onMic;
  final VoidCallback onToggleTyping;
  final bool showTyping;
  final TextEditingController typed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(voiceControllerProvider);
    final s = S(ref.watch(appControllerProvider.select((a) => a.language)));
    final c = ref.read(voiceControllerProvider.notifier);
    if (v.phase == VoicePhase.saved) return const SizedBox.shrink();
    final recording = v.phase == VoicePhase.recording;
    final yesNo = (v.ask == AskKind.confirm || v.ask == AskKind.suspicious) && !recording && v.phase != VoicePhase.processing;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (yesNo) ...[
          Row(children: [
            Expanded(
              child: SizedBox(
                height: 64,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                  onPressed: () => v.ask == AskKind.confirm ? c.confirm(ConfirmationMethod.tap) : c.answerSuspicious(true),
                  icon: const Icon(Icons.check_rounded, size: 28),
                  label: Text(s.t('yesButton'), style: const TextStyle(fontSize: 19)),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 64,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                  onPressed: () => v.ask == AskKind.confirm ? c.reject() : c.answerSuspicious(false),
                  icon: const Icon(Icons.edit_rounded, size: 26),
                  label: Text(s.t('noButton'), style: const TextStyle(fontSize: 19)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 6),
        ],
        Row(children: [
          SizedBox(
            width: 96,
            child: recording
                ? TextButton.icon(
                    onPressed: c.cancelRecording,
                    icon: const Icon(Icons.close_rounded),
                    label: Text(s.t('cancel'), overflow: TextOverflow.ellipsis),
                  )
                : v.ask == AskKind.field
                    ? TextButton(onPressed: c.skipField, child: Text(s.t('skip')))
                    : const SizedBox.shrink(),
          ),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              MicButton(size: yesNo ? 64 : 88, onTap: onMic),
              if (recording && v.recordingStartedAt != null)
                RecordingTimer(startedAt: v.recordingStartedAt!)
              else
                Text(
                  v.phase == VoicePhase.processing ? s.t('processing') : (yesNo ? s.t('say') : s.t('micHint')),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
            ]),
          ),
          SizedBox(
            width: 96,
            child: TextButton.icon(
              onPressed: onToggleTyping,
              icon: const Icon(Icons.keyboard_alt_outlined),
              label: Text(s.t('typeInstead'), maxLines: 2, style: const TextStyle(fontSize: 12)),
            ),
          ),
        ]),
        if (showTyping)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              controller: typed,
              textInputAction: TextInputAction.send,
              onSubmitted: (t) {
                c.submitTyped(t);
                typed.clear();
              },
              decoration: InputDecoration(
                hintText: 'e.g. Rekha Devi, nau mahine, BP 150 by 100',
                prefixIcon: const Icon(Icons.edit_note_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send_rounded, color: AppColors.primary),
                  onPressed: () {
                    c.submitTyped(typed.text);
                    typed.clear();
                  },
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
