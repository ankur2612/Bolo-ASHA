import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/app_controller.dart';
import '../daily_planner/daily_planner.dart';
import '../followups/followup_widgets.dart';
import '../visits/visits_screen.dart';
import '../voice_assistant/voice_controller.dart';

class BeneficiaryDetailScreen extends ConsumerWidget {
  const BeneficiaryDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final b = app.beneficiary(id);
    if (b == null) return const Scaffold(body: Center(child: Text('Not found')));
    final visits = app.myVisits.where((v) => v.beneficiaryId == id).toList();
    final fus = app.myFollowups.where((f) => f.beneficiaryId == id).toList();
    final doneToday = visits.any((v) => DailyPlanner.sameDay(v.visitedAt, DateTime.now()));
    final isAnm = app.isAnm;

    return Scaffold(
      appBar: AppBar(title: Text(s.name(b))),
      body: PhoneFrame(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  CategoryAvatar(b.category, size: 60),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.name(b), style: Theme.of(context).textTheme.headlineSmall),
                      Text(b.name, style: Theme.of(context).textTheme.bodySmall),
                    ]),
                  ),
                  if (b.isHighRisk) const Pill('HIGH RISK', color: AppColors.danger, filled: true),
                ]),
                const Divider(height: 26),
                _row(context, Icons.family_restroom_rounded, s.t('husband'), '${s.localName(b.husbandNameLocal)} (${b.husbandName})'),
                _row(context, Icons.home_rounded, s.t('ward'), '${b.ward} · ${b.id}'),
                _row(context, categoryIcon(b.category), s.category(b.category), [
                  if (b.pregnancyMonth != null) s.t('rb_month', {'v': b.pregnancyMonth}),
                  if (b.tbTreatmentDay != null) 'Day ${b.tbTreatmentDay}',
                  if (b.vaccineDue != null) b.vaccineDue!,
                ].join(' · ')),
                if (b.lastBpSystolic != null) _row(context, Icons.favorite_rounded, 'BP', '${b.lastBpSystolic}/${b.lastBpDiastolic}'),
                if (b.lastWeightKg != null) _row(context, Icons.monitor_weight_rounded, s.t('f_weight'), '${b.lastWeightKg} kg'),
                _row(context, Icons.event_rounded, s.t('nextDue'), s.relativeDue(b.nextDueDate, DateTime.now())),
                if (b.history.isNotEmpty) _row(context, Icons.history_edu_rounded, 'History', b.history),
                if (b.synthetic)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(s.t('syntheticNotice'), style: Theme.of(context).textTheme.labelSmall),
                  ),
              ]),
            ),
          ),
          if (!isAnm) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    ref.read(voiceControllerProvider.notifier).startSession(beneficiary: b);
                    context.push('/voice?autostart=1');
                  },
                  icon: const Icon(Icons.mic_rounded),
                  label: Text(s.t('micLabel'), overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: doneToday
                      ? null
                      : () async {
                          await ref.read(appControllerProvider.notifier).markVisitDone(b);
                          ref.read(voiceControllerProvider.notifier).speak(s.t('visitDone'));
                        },
                  icon: Icon(doneToday ? Icons.check_circle_rounded : Icons.task_alt_rounded),
                  label: Text(doneToday ? s.t('done') : s.t('markDone')),
                ),
              ),
            ]),
          ],
          if (fus.isNotEmpty) ...[
            SectionTitle(s.t('followups')),
            for (final f in fus)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: FollowupCard(followup: f, anmActions: isAnm)),
          ],
          SectionTitle(s.t('visitHistory')),
          if (visits.isEmpty) Text(s.t('noVisits')),
          for (final v in visits.take(30)) Padding(padding: const EdgeInsets.only(bottom: 8), child: VisitTile(visit: v)),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 22, color: AppColors.primary),
          const SizedBox(width: 10),
          SizedBox(width: 110, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
