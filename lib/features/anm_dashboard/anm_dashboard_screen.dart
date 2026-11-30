import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/bolo_logo.dart';
import '../../core/widgets/common.dart';
import '../../data/models/beneficiary.dart';
import '../../data/models/enums.dart';
import '../../data/models/user_profile.dart';
import '../../data/models/visit.dart';
import '../../data/repositories/app_controller.dart';
import '../daily_planner/daily_planner.dart';
import '../followups/followup_widgets.dart';
import '../my_work/activity_summary.dart';
import '../my_work/my_work_screen.dart';

enum AnmSection {
  overview('Overview', Icons.space_dashboard_rounded),
  visits('All Visits', Icons.table_rows_rounded),
  highRisk('High-risk Cases', Icons.warning_amber_rounded),
  followups('Follow-ups', Icons.assignment_turned_in_rounded),
  workers('ASHA Workers', Icons.groups_rounded),
  reports('Activity Reports', Icons.description_rounded);

  const AnmSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

final _sectionProvider = StateProvider<AnmSection>((ref) => AnmSection.overview);
final _selectedBeneficiaryProvider = StateProvider<String?>((ref) => null);

class AnmDashboardScreen extends ConsumerWidget {
  const AnmDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(_sectionProvider);
    final selected = ref.watch(_selectedBeneficiaryProvider);
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final medium = MediaQuery.sizeOf(context).width >= 760;

    final content = Column(children: [
      const _Header(),
      Expanded(
        child: switch (section) {
          AnmSection.overview => const _Overview(),
          AnmSection.visits => const _VisitsTable(),
          AnmSection.highRisk => const _FollowupList(highRiskOnly: true),
          AnmSection.followups => const _FollowupList(highRiskOnly: false),
          AnmSection.workers => const _Workers(),
          AnmSection.reports => const _Reports(),
        },
      ),
    ]);

    return Scaffold(
      backgroundColor: AppColors.ivory,
      drawer: medium ? null : const Drawer(child: _Sidebar()),
      appBar: medium
          ? null
          : AppBar(title: const BoloWordmark(size: 30), backgroundColor: AppColors.surface),
      body: Row(children: [
        if (medium) const SizedBox(width: 248, child: _Sidebar()),
        Expanded(child: content),
        if (selected != null && wide)
          SizedBox(
            width: 440,
            child: Material(
              color: AppColors.surface,
              elevation: 6,
              child: _CaseDetails(beneficiaryId: selected),
            ),
          ),
      ]),
    );
  }
}

void openCase(BuildContext context, WidgetRef ref, String beneficiaryId) {
  if (MediaQuery.sizeOf(context).width >= 1100) {
    ref.read(_selectedBeneficiaryProvider.notifier).state = beneficiaryId;
  } else {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FractionallySizedBox(heightFactor: 0.92, child: _CaseDetails(beneficiaryId: beneficiaryId, inSheet: true)),
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = ref.watch(_sectionProvider);
    final app = ref.watch(appControllerProvider);
    final pendingReview = app.myFollowups.where((f) => f.status.index <= FollowupStatus.awaitingReview.index).length;
    return Container(
      color: AppColors.surface,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(padding: EdgeInsets.fromLTRB(20, 22, 12, 6), child: BoloWordmark(size: 34)),
          const Padding(
            padding: EdgeInsets.fromLTRB(22, 0, 12, 18),
            child: Text('ANM CONNECT', style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
          ),
          for (final s in AnmSection.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
              child: ListTile(
                selected: s == section,
                selectedTileColor: AppColors.sage,
                selectedColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: Icon(s.icon),
                title: Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                trailing: s == AnmSection.highRisk && pendingReview > 0
                    ? Pill('$pendingReview', color: AppColors.danger, filled: true)
                    : null,
                onTap: () {
                  ref.read(_sectionProvider.notifier).state = s;
                  if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) Navigator.pop(context);
                },
              ),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.user?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('ANM · ${app.user?.block ?? ''}', style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => context.push('/profile'),
                icon: const Icon(Icons.settings_rounded, size: 18),
                label: Text(app.demoMode ? 'Settings / switch role' : 'Settings'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
      child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 10, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('ANM Dashboard', style: Theme.of(context).textTheme.headlineMedium),
          Text('Community Health Monitoring — ${app.user?.block ?? 'Rampur Block'}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
        ]),
        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Pill(app.online ? 'Online' : 'Offline',
              icon: app.online ? Icons.wifi_rounded : Icons.wifi_off_rounded,
              color: app.online ? AppColors.success : AppColors.offlineGrey),
          if (app.demoMode) const DemoBadge(label: 'DEMO · local data') else const Pill('Live · Firestore', icon: Icons.cloud_done_rounded, color: AppColors.success),
          IconButton(
            tooltip: 'Sync now',
            onPressed: () => ref.read(appControllerProvider.notifier).syncNow(),
            icon: app.syncing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.sync_rounded),
          ),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ overview
class _Overview extends ConsumerWidget {
  const _Overview();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final visits = app.myVisits;
    final now = DateTime.now();
    final today = visits.where((v) => DailyPlanner.sameDay(v.visitedAt, now)).length;
    final highRisk = app.myFollowups.where((f) => f.isOpen).length;
    final pendingSync = visits.where((v) => v.syncStatus == SyncStatus.pending || v.syncStatus == SyncStatus.failed).length + app.pendingSync;
    final pendingReview = app.myFollowups.where((f) => f.status.index <= FollowupStatus.awaitingReview.index).toList();
    final month = visits.where((v) => v.visitedAt.month == now.month && v.visitedAt.year == now.year).length;

    final kpis = [
      ('Total visits (this month)', '$month', Icons.home_work_rounded, AppColors.primary),
      ('Completed today', '$today', Icons.task_alt_rounded, AppColors.success),
      ('Open high-risk cases', '$highRisk', Icons.warning_amber_rounded, AppColors.danger),
      ('Pending synchronisation', '$pendingSync', Icons.cloud_upload_outlined, AppColors.offlineGrey),
      ('Pending ANM review', '${pendingReview.length}', Icons.rate_review_rounded, AppColors.warning),
    ];
    return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
      LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth > 1000 ? 5 : c.maxWidth > 640 ? 3 : 2;
        final w = (c.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final k in kpis) SizedBox(width: w, child: StatTile(label: k.$1, value: k.$2, icon: k.$3, color: k.$4)),
        ]);
      }),
      const SizedBox(height: 20),
      Text('Needs your review', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      if (pendingReview.isEmpty) const Card(child: ListTile(leading: Icon(Icons.check_circle_rounded, color: AppColors.success), title: Text('No cases awaiting review'))),
      for (final f in pendingReview)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 32),
              title: Text('${f.beneficiaryName} · Ward ${f.ward}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${f.reason}\nRecorded ${DateFormat('d MMM, HH:mm').format(f.createdAt)} by ${_ashaName(app, f.ashaId)}'),
              isThreeLine: true,
              trailing: FilledButton(
                onPressed: () => ref.read(appControllerProvider.notifier).acknowledgeFollowup(f.id, note: 'Acknowledged by ANM'),
                child: const Text('Acknowledge'),
              ),
              onTap: () => openCase(context, ref, f.beneficiaryId),
            ),
          ),
        ),
      const SizedBox(height: 20),
      Text('Latest visits', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      for (final v in visits.take(6))
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CategoryAvatar(v.visitType, size: 40),
            title: Text('${v.beneficiaryName} · Ward ${v.ward}'),
            subtitle: Text('${DateFormat('d MMM, HH:mm').format(v.visitedAt)} · ${_fieldsSummary(v)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (v.isHighRisk) const Icon(Icons.warning_amber_rounded, color: AppColors.danger),
              const SizedBox(width: 6),
              SyncIcon(v.syncStatus),
            ]),
            onTap: () => openCase(context, ref, v.beneficiaryId),
          ),
        ),
    ]);
  }
}

String _ashaName(AppData app, String id) => app.users.where((u) => u.id == id).firstOrNull?.name ?? id;

String _fieldsSummary(Visit v) {
  final f = v.fields;
  return [
    if (f.pregnancyMonth != null) '${f.pregnancyMonth} mo',
    if (f.bpSystolic != null) 'BP ${f.bpSystolic}/${f.bpDiastolic ?? '?'}',
    if (f.weightKg != null) '${f.weightKg} kg',
    if (f.medicines.isNotEmpty) f.medicines.join(', '),
  ].join(' · ');
}

// ------------------------------------------------------------- visits table
class _VisitsTable extends ConsumerStatefulWidget {
  const _VisitsTable();
  @override
  ConsumerState<_VisitsTable> createState() => _VisitsTableState();
}

class _VisitsTableState extends ConsumerState<_VisitsTable> {
  String? _village;
  String? _asha;
  VisitType? _type;
  bool _highRiskOnly = false;
  int _days = 30; // 0 = today, -1 = all

  @override
  Widget build(BuildContext context) {
    final app = ref.watch(appControllerProvider);
    final now = DateTime.now();
    final visits = app.myVisits.where((v) {
      if (_village != null && v.villageId != _village) return false;
      if (_asha != null && v.ashaId != _asha) return false;
      if (_type != null && v.visitType != _type) return false;
      if (_highRiskOnly && !v.isHighRisk) return false;
      if (_days == 0 && !DailyPlanner.sameDay(v.visitedAt, now)) return false;
      if (_days > 0 && v.visitedAt.isBefore(now.subtract(Duration(days: _days)))) return false;
      return true;
    }).toList();
    final villages = {for (final v in app.myVisits) v.villageId}.toList();
    final ashas = app.users.where((u) => u.role == UserRole.asha).toList();

    return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _dropdown<String?>('Village', _village, [null, ...villages], (v) => v ?? 'All villages', (v) => setState(() => _village = v)),
        _dropdown<int>('Date', _days, const [0, 7, 30, -1],
            (d) => switch (d) { 0 => 'Today', 7 => 'Last 7 days', 30 => 'Last 30 days', _ => 'All time' }, (v) => setState(() => _days = v ?? 30)),
        _dropdown<VisitType?>('Category', _type, [null, ...VisitType.values], (t) => t?.name ?? 'All categories', (v) => setState(() => _type = v)),
        _dropdown<String?>('ASHA', _asha, [null, ...ashas.map((a) => a.id)], (id) => id == null ? 'All ASHA workers' : _ashaName(app, id),
            (v) => setState(() => _asha = v)),
        FilterChip(
          selected: _highRiskOnly,
          onSelected: (v) => setState(() => _highRiskOnly = v),
          avatar: const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 18),
          label: const Text('High-risk only'),
        ),
        Text('${visits.length} visits', style: Theme.of(context).textTheme.bodySmall),
      ]),
      const SizedBox(height: 12),
      Card(
        clipBehavior: Clip.antiAlias,
        child: PaginatedDataTable(
          key: ValueKey('${visits.length}-$_village-$_asha-$_type-$_highRiskOnly-$_days'),
          rowsPerPage: visits.isEmpty ? 1 : (visits.length < 15 ? visits.length : 15),
          showCheckboxColumn: false,
          columnSpacing: 22,
          headingRowColor: const WidgetStatePropertyAll(AppColors.sage),
          columns: const [
            DataColumn(label: Text('Beneficiary')),
            DataColumn(label: Text("Husband's name")),
            DataColumn(label: Text('Ward'), numeric: true),
            DataColumn(label: Text('Category')),
            DataColumn(label: Text('Preg. month'), numeric: true),
            DataColumn(label: Text('BP')),
            DataColumn(label: Text('Weight'), numeric: true),
            DataColumn(label: Text('Medicines')),
            DataColumn(label: Text('Visit date')),
            DataColumn(label: Text('Sync')),
            DataColumn(label: Text('Risk')),
          ],
          source: _VisitSource(visits, (v) => openCase(context, ref, v.beneficiaryId)),
        ),
      ),
    ]);
  }

  Widget _dropdown<T>(String label, T value, List<T> items, String Function(T) text, ValueChanged<T?> onChanged) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: value,
            hint: Text(label),
            items: [for (final i in items) DropdownMenuItem(value: i, child: Text(text(i)))],
            onChanged: onChanged,
          ),
        ),
      );
}

class _VisitSource extends DataTableSource {
  _VisitSource(this.visits, this.onTap);
  final List<Visit> visits;
  final void Function(Visit) onTap;

  @override
  DataRow? getRow(int i) {
    if (i >= visits.length) return null;
    final v = visits[i];
    final f = v.fields;
    final high = f.bpSystolic != null && v.isHighRisk;
    return DataRow.byIndex(
      index: i,
      color: v.isHighRisk ? const WidgetStatePropertyAll(AppColors.dangerSoft) : null,
      onSelectChanged: (_) => onTap(v),
      cells: [
        DataCell(Text(v.beneficiaryName, style: const TextStyle(fontWeight: FontWeight.w700))),
        DataCell(Text(v.husbandName)),
        DataCell(Text('${v.ward}')),
        DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(categoryIcon(v.visitType), size: 18, color: categoryColor(v.visitType)),
          const SizedBox(width: 6),
          Text(v.visitType.name),
        ])),
        DataCell(Text(f.pregnancyMonth?.toString() ?? '—')),
        DataCell(Text(f.bpSystolic == null ? '—' : '${f.bpSystolic}/${f.bpDiastolic ?? '?'}',
            style: TextStyle(color: high ? AppColors.danger : null, fontWeight: high ? FontWeight.w800 : null))),
        DataCell(Text(f.weightKg == null ? '—' : '${f.weightKg}')),
        DataCell(ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(f.medicines.isEmpty ? '—' : f.medicines.join(', '), overflow: TextOverflow.ellipsis),
        )),
        DataCell(Text(DateFormat('d MMM yy, HH:mm').format(v.visitedAt))),
        DataCell(Row(mainAxisSize: MainAxisSize.min, children: [SyncIcon(v.syncStatus, size: 18), const SizedBox(width: 4), Text(v.syncStatus.name)])),
        DataCell(v.isHighRisk ? const Pill('HIGH', color: AppColors.danger, filled: true) : const Pill('normal', color: AppColors.success)),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => visits.length;
  @override
  int get selectedRowCount => 0;
}

// ------------------------------------------------------------- follow-ups
class _FollowupList extends ConsumerWidget {
  const _FollowupList({required this.highRiskOnly});
  final bool highRiskOnly;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final list = app.myFollowups.where((f) => !highRiskOnly || f.isOpen).toList()
      ..sort((a, b) {
        if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
        return a.status.index.compareTo(b.status.index);
      });
    return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
      if (highRiskOnly)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Flags are generated by configurable rules (BP ≥ 140 systolic or ≥ 90 diastolic). They prompt review — they are not a diagnosis.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      if (list.isEmpty) const Card(child: ListTile(title: Text('No follow-ups'))),
      for (final f in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InkWell(
              onTap: () => openCase(context, ref, f.beneficiaryId),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                child: Text('${f.beneficiaryName} · Ward ${f.ward} · ASHA ${_ashaName(app, f.ashaId)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, decoration: TextDecoration.underline)),
              ),
            ),
            FollowupCard(followup: f, anmActions: true),
          ]),
        ),
    ]);
  }
}

// ------------------------------------------------------------- workers
class _Workers extends ConsumerWidget {
  const _Workers();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final ashas = app.users.where((u) => u.role == UserRole.asha && app.user!.assignedAshaIds.contains(u.id)).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
      for (final a in ashas) _WorkerCard(asha: a),
    ]);
  }
}

class _WorkerCard extends ConsumerWidget {
  const _WorkerCard({required this.asha});
  final UserProfile asha;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final sum = ActivitySummary.build(app.visits, asha.id, DateTime.now());
    final open = app.followups.where((f) => f.ashaId == asha.id && f.isOpen).length;
    final last = app.visits.where((v) => v.ashaId == asha.id).fold<DateTime?>(null, (p, v) => p == null || v.visitedAt.isAfter(p) ? v.visitedAt : p);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(spacing: 24, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 240,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(backgroundColor: AppColors.sage, child: Icon(Icons.person_rounded, color: AppColors.primary)),
              title: Text(asha.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${asha.villageName} · wards ${asha.wards.join(', ')}'),
            ),
          ),
          _kv('Visits this month', '${sum.total}'),
          _kv('ANC', '${sum.counts[ActivityCodes.ancFollowup]}'),
          _kv('Newborn', '${sum.counts[ActivityCodes.newbornVisit]}'),
          _kv('TB', '${sum.counts[ActivityCodes.tbFollowup]}'),
          _kv('Open high-risk', '$open'),
          _kv('Pending sync', '${sum.pending}'),
          _kv('Last visit', last == null ? '—' : DateFormat('d MMM HH:mm').format(last)),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MyWorkScreen(ashaId: asha.id))),
            icon: const Icon(Icons.description_rounded),
            label: const Text('Monthly activity'),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.primary)),
        Text(k, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ]);
}

class _Reports extends ConsumerWidget {
  const _Reports();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final reports = app.reports.where((r) => app.user!.assignedAshaIds.contains(r.ashaId)).toList()
      ..sort((a, b) => b.generatedAt.compareTo(a.generatedAt));
    return ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 24), children: [
      Text('Monthly activity reports are structured (activity code → count) for future mapping to official incentive rules. No payments are calculated.',
          style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 12),
      Wrap(spacing: 10, children: [
        for (final id in app.user!.assignedAshaIds)
          FilledButton.tonalIcon(
            onPressed: () => ref.read(appControllerProvider.notifier).generateReport(DateTime.now(), ashaId: id),
            icon: const Icon(Icons.add_chart_rounded),
            label: Text('Generate for ${_ashaName(app, id)}'),
          ),
      ]),
      const SizedBox(height: 12),
      if (reports.isEmpty) const Card(child: ListTile(title: Text('No reports generated yet'))),
      for (final r in reports)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ExpansionTile(
            shape: const Border(),
            leading: SyncIcon(r.syncStatus),
            title: Text('${_ashaName(app, r.ashaId)} · ${r.month}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${r.counts[ActivityCodes.householdVisit] ?? 0} household visits · generated ${DateFormat('d MMM HH:mm').format(r.generatedAt)}'),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final e in r.counts.entries)
                Row(children: [Expanded(child: Text(e.key, style: const TextStyle(fontFamily: 'monospace'))), Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w700))]),
            ],
          ),
        ),
    ]);
  }
}

// ------------------------------------------------------------- case panel
class _CaseDetails extends ConsumerWidget {
  const _CaseDetails({required this.beneficiaryId, this.inSheet = false});
  final String beneficiaryId;
  final bool inSheet;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final Beneficiary? b = app.beneficiary(beneficiaryId);
    if (b == null) return const Center(child: Text('Beneficiary not found'));
    final visits = app.myVisits.where((v) => v.beneficiaryId == b.id).toList();
    final fus = app.myFollowups.where((f) => f.beneficiaryId == b.id).toList();
    return ListView(padding: const EdgeInsets.all(20), children: [
      Row(children: [
        CategoryAvatar(b.category, size: 52),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.name, style: Theme.of(context).textTheme.titleLarge),
            Text('${b.nameLocal} · ${b.id}', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ),
        if (!inSheet)
          IconButton(onPressed: () => ref.read(_selectedBeneficiaryProvider.notifier).state = null, icon: const Icon(Icons.close_rounded)),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        Pill('Ward ${b.ward}'),
        Pill(b.category.name, color: categoryColor(b.category)),
        Pill("Husband: ${b.husbandName}", color: AppColors.textSecondary),
        if (b.pregnancyMonth != null) Pill('Month ${b.pregnancyMonth}'),
        if (b.isHighRisk) const Pill('HIGH RISK', color: AppColors.danger, filled: true),
        if (b.synthetic) const Pill('synthetic demo record', color: AppColors.textSecondary),
      ]),
      if (b.history.isNotEmpty) ...[const SizedBox(height: 10), Text(b.history)],
      const SizedBox(height: 16),
      Text('Follow-up history', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      if (fus.isEmpty) const Text('No follow-ups'),
      for (final f in fus) Padding(padding: const EdgeInsets.only(bottom: 10), child: FollowupCard(followup: f, anmActions: true)),
      const SizedBox(height: 8),
      Text('Visit history (${visits.length})', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 8),
      for (final v in visits.take(25))
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(DateFormat('d MMM yyyy, HH:mm').format(v.visitedAt), style: const TextStyle(fontWeight: FontWeight.w800)),
                const Spacer(),
                if (v.isHighRisk) const Icon(Icons.warning_amber_rounded, color: AppColors.danger, size: 20),
                SyncIcon(v.syncStatus, size: 18),
              ]),
              const SizedBox(height: 4),
              Text(_fieldsSummary(v).isEmpty ? 'No measurements' : _fieldsSummary(v)),
              if (v.transcript.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text('Original transcript', style: Theme.of(context).textTheme.labelSmall),
                Text('“${v.transcript}”', style: const TextStyle(fontStyle: FontStyle.italic)),
              ],
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill('confirmed (${v.confirmationMethod.name}) ${DateFormat('HH:mm').format(v.confirmedAt)}', color: AppColors.success),
                Pill('sync: ${v.syncStatus.name}${v.syncedAt != null ? ' ${DateFormat('d MMM HH:mm').format(v.syncedAt!)}' : ''}', color: AppColors.textSecondary),
                Pill('STT: ${v.transcriptionSource}', color: AppColors.textSecondary),
                Pill('extract: ${v.extractionSource}', color: AppColors.textSecondary),
                for (final u in v.unusualValuesConfirmed) Pill('unusual $u re-confirmed', color: AppColors.warning),
                for (final r in v.riskReasons) Pill(r, color: AppColors.danger),
                if (v.isDemo) const DemoBadge(),
              ]),
            ]),
          ),
        ),
    ]);
  }
}

