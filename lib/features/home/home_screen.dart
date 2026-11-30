import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bolo_logo.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/app_controller.dart';
import '../daily_planner/daily_planner.dart';
import '../voice_assistant/demo_scenarios.dart';
import '../voice_assistant/voice_controller.dart';
import '../voice_assistant/widgets/mic_button.dart';

final dailyPlanProvider = Provider<DailyPlan>((ref) {
  final app = ref.watch(appControllerProvider);
  return const DailyPlanner().build(
    beneficiaries: app.myBeneficiaries,
    followups: app.myFollowups,
    visits: app.myVisits,
  );
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final plan = ref.watch(dailyPlanProvider);
    final s = S(app.language);
    final user = app.user!;
    final firstName = s.localName(user.nameLocal.split(' ').first);
    final overdue = app.myFollowups.where((f) => f.isOverdue).toList();

    return Scaffold(
      body: SafeArea(
        child: PhoneFrame(
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
              sliver: SliverList.list(children: [
                // ---------------- header ----------------
                Row(children: [
                  const BoloLogo(size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.t('greeting', {'name': firstName}),
                          style: Theme.of(context).textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        '${s.t('village')}: ${s.localName(user.villageNameLocal)} · ${s.t('ward')}: ${user.primaryWard} · ${app.language.nativeName}',
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ]),
                  ),
                  IconButton(
                    tooltip: s.t('profile'),
                    onPressed: () => context.push('/profile'),
                    icon: const CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.sage,
                      child: Icon(Icons.person_rounded, color: AppColors.primary),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                ConnectivityBar(),
                const SizedBox(height: 14),
                // ---------------- daily assistant card ----------------
                _AssistantCard(plan: plan, firstName: firstName),
                const SizedBox(height: 8),
                // ---------------- the microphone ----------------
                Center(
                  child: MicButton(
                    onTap: () {
                      ref.read(voiceControllerProvider.notifier).startSession();
                      context.push('/voice?autostart=1');
                    },
                  ),
                ),
                Center(child: Text(s.t('micLabel'), style: Theme.of(context).textTheme.headlineSmall)),
                const SizedBox(height: 4),
                Center(child: Text(s.t('micHint'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary))),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _speakPlan(ref),
                      icon: const Icon(Icons.record_voice_over_rounded),
                      label: Text(s.t('planButton'), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppColors.warning, foregroundColor: AppColors.text),
                      onPressed: () => showDemoSheet(context, ref),
                      icon: const Icon(Icons.play_circle_fill_rounded),
                      label: Text(s.t('demoStart').toUpperCase(), overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ]),
                // ---------------- follow-up guardian reminders ----------------
                for (final f in overdue.take(2))
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Material(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        leading: const Icon(Icons.notification_important_rounded, color: AppColors.danger),
                        title: Text(s.t('unresolved', {
                          'name': app.beneficiary(f.beneficiaryId) != null ? s.name(app.beneficiary(f.beneficiaryId)!) : f.beneficiaryName
                        })),
                        subtitle: Text(s.followupStatus(f.status)),
                        onTap: () => context.push('/beneficiary/${f.beneficiaryId}'),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                SectionTitle(s.t('todayVisits'),
                    trailing: Text('${plan.completed}/${plan.planned}', style: Theme.of(context).textTheme.titleMedium)),
              ]),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              sliver: SliverList.separated(
                itemCount: plan.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => PlanCard(item: plan.items[i]),
              ),
            ),
            if (plan.upcoming.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.md, AppSpace.md, 0),
                sliver: SliverList.list(children: [
                  SectionTitle(s.t('upcoming')),
                  for (final it in plan.upcoming.take(4))
                    Padding(padding: const EdgeInsets.only(bottom: 8), child: PlanCard(item: it, muted: true)),
                ]),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ]),
        ),
      ),
    );
  }

  void _speakPlan(WidgetRef ref) {
    final v = ref.read(voiceControllerProvider.notifier);
    v.speak(v.planSpeech());
  }
}

class _AssistantCard extends ConsumerWidget {
  const _AssistantCard({required this.plan, required this.firstName});
  final DailyPlan plan;
  final String firstName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S(ref.watch(appControllerProvider.select((a) => a.language)));
    final summary = '${s.t('greeting', {'name': firstName}).replaceAll('!', '।')} ${s.t('assistantSummary', {'n': plan.remaining})}';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Text(summary,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600, height: 1.4)),
          ),
          IconButton(
            tooltip: 'Suniye',
            onPressed: () => ref.read(voiceControllerProvider.notifier).speak(summary),
            icon: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 28),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          _stat(plan.planned, s.t('planned'), Colors.white),
          _stat(plan.highPriority, s.t('highPriority'), const Color(0xFFFFC9C9)),
          _stat(plan.completed, s.t('completed'), const Color(0xFFBFF0D2)),
          _stat(plan.remaining, s.t('remaining'), const Color(0xFFFFE2B0)),
        ]),
      ]),
    );
  }

  Widget _stat(int n, String label, Color c) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text('$n', style: TextStyle(color: c, fontSize: 24, fontWeight: FontWeight.w800)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

/// Compact beneficiary card: name, ward, category icon, due status, priority.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key, required this.item, this.muted = false});
  final PlanItem item;
  final bool muted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = S(ref.watch(appControllerProvider.select((a) => a.language)));
    final b = item.beneficiary;
    final priorityColor = item.done
        ? AppColors.success
        : item.priority == 1
            ? AppColors.danger
            : item.priority <= 3
                ? AppColors.warning
                : AppColors.sage;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/beneficiary/${b.id}'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Container(width: 6, height: 52, decoration: BoxDecoration(color: priorityColor, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 10),
            CategoryAvatar(b.category),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name(b),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        decoration: item.done ? TextDecoration.lineThrough : null,
                        color: muted ? AppColors.textSecondary : null),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('${s.t('ward')} ${b.ward} · ${s.t('r_${item.reasons.first.name}')}',
                    style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            const SizedBox(width: 8),
            if (item.done)
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 30)
            else
              Pill(s.relativeDue(b.nextVaccinationDate != null && b.nextDueDate == null ? b.nextVaccinationDate : b.nextDueDate, DateTime.now()),
                  color: priorityColor == AppColors.sage ? AppColors.primary : priorityColor),
          ]),
        ),
      ),
    );
  }
}

class ConnectivityBar extends ConsumerWidget {
  const ConnectivityBar({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final online = app.online;
    return Row(children: [
      Pill(online ? s.t('online') : s.t('offline'),
          icon: online ? Icons.wifi_rounded : Icons.wifi_off_rounded,
          color: online ? AppColors.success : AppColors.offlineGrey),
      const SizedBox(width: 8),
      Flexible(
        child: app.pendingSync > 0
            ? Pill(s.t('pendingSync', {'n': app.pendingSync}), icon: Icons.cloud_upload_outlined, color: AppColors.offlineGrey)
            : app.demoMode
                ? Pill(s.t('savedOnDevice'), icon: Icons.phone_android_rounded)
                : Pill(s.t('allSynced'), icon: Icons.cloud_done_rounded, color: AppColors.success),
      ),
      if (app.demoMode) ...[const SizedBox(width: 8), const DemoBadge()],
    ]);
  }
}

Future<void> showDemoSheet(BuildContext context, WidgetRef ref) {
  final s = S(ref.read(appControllerProvider).language);
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
        Row(children: [
          Expanded(child: Text(s.t('demoStart'), style: Theme.of(ctx).textTheme.titleLarge)),
          const DemoBadge(),
        ]),
        const SizedBox(height: 6),
        Text('Scripted DEMO transcripts · works fully offline · no external services',
            style: Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height: 12),
        for (final (i, sc) in demoScenarios.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                leading: CircleAvatar(
                  backgroundColor: i == 2 || i == 4 ? AppColors.dangerSoft : AppColors.sage,
                  child: Text('${i + 1}',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: i == 2 || i == 4 ? AppColors.danger : AppColors.primary)),
                ),
                title: Text(s.t(sc.titleKey), style: Theme.of(ctx).textTheme.titleMedium),
                subtitle: Text('“${sc.utterances.first}”\n${sc.expectation}', style: Theme.of(ctx).textTheme.bodySmall),
                isThreeLine: true,
                trailing: const Icon(Icons.play_arrow_rounded, color: AppColors.primary, size: 32),
                onTap: () {
                  Navigator.pop(ctx);
                  ref.read(voiceControllerProvider.notifier).startSession(scenario: sc);
                  context.push('/voice?scenario=${sc.id}');
                },
              ),
            ),
          ),
      ]),
    ),
  );
}
