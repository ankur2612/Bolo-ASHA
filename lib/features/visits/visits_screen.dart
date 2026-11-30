import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../../data/models/visit.dart';
import '../../data/repositories/app_controller.dart';

class VisitsScreen extends ConsumerStatefulWidget {
  const VisitsScreen({super.key});
  @override
  ConsumerState<VisitsScreen> createState() => _VisitsScreenState();
}

class _VisitsScreenState extends ConsumerState<VisitsScreen> {
  BeneficiaryCategory? _cat;
  String _q = '';
  int _visitsShown = 30; // simple pagination for long lists

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final list = app.myBeneficiaries
        .where((b) => _cat == null || b.category == _cat)
        .where((b) => _q.isEmpty || b.name.toLowerCase().contains(_q) || b.nameLocal.contains(_q))
        .toList()
      ..sort((a, b) {
        if (a.isHighRisk != b.isHighRisk) return a.isHighRisk ? -1 : 1;
        return (a.nextDueDate ?? DateTime(2100)).compareTo(b.nextDueDate ?? DateTime(2100));
      });
    final visits = app.myVisits;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.t('navVisits')),
          bottom: TabBar(tabs: [Tab(text: s.t('beneficiaries')), Tab(text: s.t('recentVisits'))]),
        ),
        body: PhoneFrame(
          child: TabBarView(children: [
            ListView(padding: const EdgeInsets.all(16), children: [
              TextField(
                decoration: InputDecoration(hintText: s.t('search'), prefixIcon: const Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  ChoiceChip(label: Text(s.t('all')), selected: _cat == null, onSelected: (_) => setState(() => _cat = null)),
                  for (final c in BeneficiaryCategory.values) ...[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      avatar: Icon(categoryIcon(c), size: 18, color: categoryColor(c)),
                      label: Text(s.category(c)),
                      selected: _cat == c,
                      onSelected: (_) => setState(() => _cat = c),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 12),
              for (final b in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      leading: CategoryAvatar(b.category),
                      title: Text(s.name(b), style: Theme.of(context).textTheme.titleMedium),
                      subtitle: Text('${s.t('ward')} ${b.ward} · ${s.t('nextDue')}: ${s.relativeDue(b.nextDueDate, DateTime.now())}'),
                      trailing: b.isHighRisk
                          ? const Icon(Icons.warning_amber_rounded, color: AppColors.danger)
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/beneficiary/${b.id}'),
                    ),
                  ),
                ),
            ]),
            ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: (visits.length < _visitsShown ? visits.length : _visitsShown) + 1,
              itemBuilder: (context, i) {
                final shown = visits.length < _visitsShown ? visits.length : _visitsShown;
                if (i == shown) {
                  return shown < visits.length
                      ? TextButton(onPressed: () => setState(() => _visitsShown += 30), child: const Text('…'))
                      : const SizedBox(height: 24);
                }
                return Padding(padding: const EdgeInsets.only(bottom: 8), child: VisitTile(visit: visits[i]));
              },
            ),
          ]),
        ),
      ),
    );
  }
}

class VisitTile extends ConsumerWidget {
  const VisitTile({super.key, required this.visit});
  final Visit visit;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final s = S(app.language);
    final b = app.beneficiary(visit.beneficiaryId);
    final f = visit.fields;
    final summary = [
      if (f.pregnancyMonth != null) s.t('rb_month', {'v': f.pregnancyMonth}),
      if (f.bpSystolic != null) 'BP ${f.bpSystolic}/${f.bpDiastolic ?? '?'}',
      if (f.weightKg != null) '${f.weightKg!.toStringAsFixed(f.weightKg! % 1 == 0 ? 0 : 1)} kg',
      if (f.medicines.isNotEmpty) f.medicines.map(s.medicine).join(', '),
    ].join(' · ');
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        leading: CategoryAvatar(visit.visitType, size: 42),
        title: Text(b != null ? s.name(b) : visit.beneficiaryName, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(
          '${DateFormat('d MMM, HH:mm', app.language.code).format(visit.visitedAt)}${summary.isEmpty ? '' : '\n$summary'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (visit.isHighRisk) const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
          const SizedBox(width: 4),
          SyncIcon(visit.syncStatus),
        ]),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (visit.transcript.isNotEmpty)
            Text('“${visit.transcript}”', style: const TextStyle(fontStyle: FontStyle.italic)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            Pill('✓ ${visit.confirmationMethod.name}', color: AppColors.success),
            Pill('STT: ${visit.transcriptionSource}', color: AppColors.textSecondary),
            Pill('AI: ${visit.extractionSource}', color: AppColors.textSecondary),
            if (visit.isDemo) const DemoBadge(),
            if (visit.synthetic) const Pill('synthetic', color: AppColors.textSecondary),
            for (final r in visit.riskReasons) Pill(r, color: AppColors.danger),
          ]),
        ],
      ),
    );
  }
}
