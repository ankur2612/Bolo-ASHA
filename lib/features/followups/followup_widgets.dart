import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/models/followup.dart';
import '../../data/repositories/app_controller.dart';

/// Follow-up Guardian card: lifecycle stepper + history + delivery status.
class FollowupCard extends ConsumerWidget {
  const FollowupCard({super.key, required this.followup, this.anmActions = false});
  final Followup followup;
  final bool anmActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final f = followup;
    final alert = app.alertFor(f.id);
    const steps = [
      FollowupStatus.newCase,
      FollowupStatus.awaitingReview,
      FollowupStatus.acknowledged,
      FollowupStatus.scheduled,
      FollowupStatus.completed,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.assignment_late_rounded, color: followupColor(f.status)),
            const SizedBox(width: 8),
            Expanded(child: Text(f.reason, style: Theme.of(context).textTheme.titleSmall)),
            SyncIcon(f.syncStatus),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            for (final (i, st) in steps.indexed) ...[
              Expanded(
                child: Column(children: [
                  CircleAvatar(
                    radius: 13,
                    backgroundColor: st.index <= f.status.index ? followupColor(f.status) : AppColors.border,
                    child: st.index <= f.status.index
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : Text('${i + 1}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ),
                  const SizedBox(height: 4),
                  Text(s.followupStatus(st),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: st == f.status ? FontWeight.w800 : FontWeight.w500,
                          color: st == f.status ? AppColors.text : AppColors.textSecondary)),
                ]),
              ),
            ],
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [
            if (f.scheduledDate != null)
              Pill('${s.t('nextDue')}: ${s.shortDate(f.scheduledDate!)}',
                  icon: Icons.event_rounded, color: f.isOverdue ? AppColors.danger : AppColors.primary),
            if (alert != null)
              Pill(s.delivery(alert.deliveryStatus),
                  icon: Icons.notifications_active_outlined,
                  color: alert.deliveryStatus == DeliveryStatus.delivered ? AppColors.success : AppColors.offlineGrey),
            if (f.isDemo) const DemoBadge(),
          ]),
          if (f.events.isNotEmpty) ...[
            const Divider(height: 22),
            for (final e in f.events.reversed.take(anmActions ? 20 : 4))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(DateFormat('d MMM HH:mm').format(e.at), style: Theme.of(context).textTheme.labelSmall),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [if (e.status != null) s.followupStatus(e.status!), if (e.note != null) e.note!, '(${e.byRole})']
                          .join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.text),
                    ),
                  ),
                ]),
              ),
          ],
          if (anmActions && f.isOpen) ...[
            const SizedBox(height: 8),
            AnmFollowupActions(followup: f),
          ],
        ]),
      ),
    );
  }
}

class AnmFollowupActions extends ConsumerWidget {
  const AnmFollowupActions({super.key, required this.followup});
  final Followup followup;

  Future<String?> _note(BuildContext context, String title) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, autofocus: true, maxLines: 3, decoration: const InputDecoration(hintText: 'Note (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Save')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctl = ref.read(appControllerProvider.notifier);
    final f = followup;
    return Wrap(spacing: 8, runSpacing: 8, children: [
      if (f.status.index < FollowupStatus.acknowledged.index)
        FilledButton.icon(
          onPressed: () async {
            final n = await _note(context, 'Acknowledge high-risk case');
            if (n != null) await ctl.acknowledgeFollowup(f.id, note: n.isEmpty ? 'Acknowledged by ANM' : n);
          },
          icon: const Icon(Icons.verified_rounded),
          label: const Text('Acknowledge'),
        ),
      OutlinedButton.icon(
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            initialDate: DateTime.now().add(const Duration(days: 1)),
            firstDate: DateTime.now().subtract(const Duration(days: 1)),
            lastDate: DateTime.now().add(const Duration(days: 120)),
          );
          if (d != null) await ctl.scheduleFollowup(f.id, d);
        },
        icon: const Icon(Icons.event_available_rounded),
        label: const Text('Schedule review'),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final n = await _note(context, 'Add follow-up note');
          if (n != null && n.isNotEmpty) await ctl.addFollowupNote(f.id, n);
        },
        icon: const Icon(Icons.note_add_rounded),
        label: const Text('Add note'),
      ),
      FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: AppColors.success),
        onPressed: () async {
          final n = await _note(context, 'Mark follow-up completed');
          if (n != null) await ctl.completeFollowup(f.id, note: n.isEmpty ? 'Follow-up completed' : n);
        },
        icon: const Icon(Icons.task_alt_rounded),
        label: const Text('Complete'),
      ),
    ]);
  }
}
