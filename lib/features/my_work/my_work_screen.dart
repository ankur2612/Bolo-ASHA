import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/repositories/app_controller.dart';
import '../voice_assistant/voice_controller.dart';
import 'activity_summary.dart';

/// "Meri Mehnat" — her recorded work, so it is never overlooked.
class MyWorkScreen extends ConsumerStatefulWidget {
  const MyWorkScreen({super.key, this.ashaId});

  /// When opened from the ANM dashboard, the ASHA whose work to show.
  final String? ashaId;

  @override
  ConsumerState<MyWorkScreen> createState() => _MyWorkScreenState();
}

class _MyWorkScreenState extends ConsumerState<MyWorkScreen> {
  DateTime _month = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final ashaId = widget.ashaId ?? app.user!.id;
    final asha = app.users.where((u) => u.id == ashaId).firstOrNull ?? app.user!;
    final sum = ActivitySummary.build(app.visits, ashaId, _month);
    final firstName = s.localName(asha.nameLocal.split(' ').first);
    final headline = s.t('monthSummary', {'name': firstName, 'n': sum.total});
    final report = app.reports.where((r) => r.id == '${ashaId}_${sum.month}').firstOrNull;
    final c = sum.counts;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('navWork')),
        actions: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
          ),
          Center(child: Text(DateFormat('MMM yyyy', app.language.code).format(_month), style: Theme.of(context).textTheme.titleSmall)),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: DateTime(_month.year, _month.month + 1).isAfter(DateTime.now())
                ? null
                : () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
          ),
        ],
      ),
      body: PhoneFrame(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
            child: Row(children: [
              const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFE2B0), size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Text(headline,
                    style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, height: 1.4)),
              ),
              IconButton(
                onPressed: () => ref.read(voiceControllerProvider.notifier).speak(headline),
                icon: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 28),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [
              StatTile(value: '${c[ActivityCodes.householdVisit]}', label: s.t('totalVisits'), icon: Icons.home_work_rounded),
              StatTile(value: '${c[ActivityCodes.ancFollowup]}', label: s.t('ancFollowups'), icon: Icons.pregnant_woman_rounded),
              StatTile(value: '${c[ActivityCodes.newbornVisit]}', label: s.t('newbornVisits'), icon: Icons.child_care_rounded),
              StatTile(value: '${c[ActivityCodes.vaccination]}', label: s.t('vaccinations'), icon: Icons.vaccines_rounded),
              StatTile(value: '${c[ActivityCodes.tbFollowup]}', label: s.t('tbFollowups'), icon: Icons.medication_rounded),
              StatTile(
                value: '${sum.pending}',
                label: s.t('pendingRecords'),
                icon: Icons.cloud_upload_outlined,
                color: sum.pending > 0 ? AppColors.warning : AppColors.success,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.t('totalVisits'), style: Theme.of(context).textTheme.titleMedium),
                Text(DateFormat('MMMM yyyy', app.language.code).format(_month), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 12),
                DailyBars(byDay: sum.byDay, month: _month),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          if (app.pendingSync > 0 && widget.ashaId == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: OutlinedButton.icon(
                onPressed: () => ref.read(appControllerProvider.notifier).syncNow(),
                icon: app.syncing
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.sync_rounded),
                label: Text('${s.t('syncNow')} (${app.pendingSync})'),
              ),
            ),
          FilledButton.icon(
            onPressed: () async {
              await ref.read(appControllerProvider.notifier).generateReport(_month, ashaId: ashaId);
            },
            icon: const Icon(Icons.description_rounded),
            label: Text(s.t('generateReport')),
          ),
          if (report != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.verified_rounded, color: AppColors.success),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.t('reportReady'), style: Theme.of(context).textTheme.titleMedium)),
                    SyncIcon(report.syncStatus),
                  ]),
                  const SizedBox(height: 8),
                  Text(s.t('reportNote'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  Table(
                    columnWidths: const {0: FlexColumnWidth(3), 1: FlexColumnWidth(1)},
                    children: [
                      for (final e in report.counts.entries)
                        TableRow(children: [
                          Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(e.key, style: const TextStyle(fontFamily: 'monospace', fontSize: 13))),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text('${e.value}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ]),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Generated ${DateFormat('d MMM yyyy, HH:mm').format(report.generatedAt)} · schema v1 · ${report.visitIds.length} visit IDs',
                      style: Theme.of(context).textTheme.labelSmall),
                  TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent('  ').convert(report.toJson())));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report JSON copied')));
                    },
                    icon: const Icon(Icons.copy_rounded),
                    label: const Text('Copy JSON'),
                  ),
                ]),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Single-series bar strip: visits per day of the month. One hue, thin bars
/// with 4px rounded tops on a shared baseline, 2px gaps, recessive axis, a
/// tooltip per bar, today in a darker step. Single series → no legend.
class DailyBars extends StatelessWidget {
  const DailyBars({super.key, required this.byDay, required this.month});
  final Map<int, int> byDay;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final maxV = byDay.values.fold<int>(1, (a, b) => a > b ? a : b);
    final now = DateTime.now();
    final isThisMonth = now.year == month.year && now.month == month.month;
    return Semantics(
      label: 'Visits per day: ${byDay.entries.map((e) => 'day ${e.key}: ${e.value}').join(', ')}',
      child: Column(children: [
        SizedBox(
          height: 96,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var d = 1; d <= days; d++)
              Expanded(
                child: Tooltip(
                  message: '${DateFormat('d MMM').format(DateTime(month.year, month.month, d))}: ${byDay[d] ?? 0}',
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    height: byDay[d] == null ? 2 : 4 + 92 * (byDay[d]! / maxV),
                    decoration: BoxDecoration(
                      color: byDay[d] == null
                          ? AppColors.border
                          : (isThisMonth && d == now.day ? AppColors.primary : AppColors.primary.withValues(alpha: 0.55)),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                ),
              ),
          ]),
        ),
        Container(height: 1, color: AppColors.border),
        const SizedBox(height: 4),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('1', style: Theme.of(context).textTheme.labelSmall),
          Text('${(days / 2).round()}', style: Theme.of(context).textTheme.labelSmall),
          Text('$days', style: Theme.of(context).textTheme.labelSmall),
        ]),
      ]),
    );
  }
}
