import 'beneficiary.dart' show parseDate;
import 'enums.dart';

class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.nameLocal,
    required this.role,
    required this.villageId,
    required this.villageName,
    required this.villageNameLocal,
    this.wards = const [],
    this.assignedAshaIds = const [],
    this.assignedVillageIds = const [],
    this.block = 'Rampur Block',
  });

  final String id;
  final String name;
  final String nameLocal;
  final UserRole role;
  final String villageId;
  final String villageName;
  final String villageNameLocal;
  final List<int> wards;
  final List<String> assignedAshaIds;
  final List<String> assignedVillageIds;
  final String block;

  int get primaryWard => wards.isEmpty ? 0 : wards.first;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'name_local': nameLocal,
        'role': role.name,
        'village_id': villageId,
        'village_name': villageName,
        'village_name_local': villageNameLocal,
        'wards': wards,
        'assigned_asha_ids': assignedAshaIds,
        'assigned_village_ids': assignedVillageIds,
        'block': block,
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        nameLocal: j['name_local'] as String? ?? '',
        role: UserRole.fromName(j['role'] as String?),
        villageId: j['village_id'] as String? ?? '',
        villageName: j['village_name'] as String? ?? '',
        villageNameLocal: j['village_name_local'] as String? ?? '',
        wards: ((j['wards'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
        assignedAshaIds:
            ((j['assigned_asha_ids'] as List?) ?? const []).map((e) => '$e').toList(),
        assignedVillageIds:
            ((j['assigned_village_ids'] as List?) ?? const []).map((e) => '$e').toList(),
        block: j['block'] as String? ?? 'Rampur Block',
      );
}

/// Monthly activity report — structured so it can later be mapped to
/// official incentive-eligibility rules. It deliberately contains no
/// payment amounts.
class ActivityReport {
  const ActivityReport({
    required this.id,
    required this.ashaId,
    required this.month,
    required this.generatedAt,
    required this.counts,
    required this.visitIds,
    this.pendingSync = 0,
    this.syncStatus = SyncStatus.pending,
  });

  /// e.g. `asha_001_2026-11` — deterministic so regeneration overwrites.
  final String id;
  final String ashaId;

  /// yyyy-MM
  final String month;
  final DateTime generatedAt;

  /// activity code -> count, e.g. {"household_visit": 126, "anc_followup": 40}
  final Map<String, int> counts;
  final List<String> visitIds;
  final int pendingSync;
  final SyncStatus syncStatus;

  Map<String, dynamic> toJson() => {
        'id': id,
        'asha_id': ashaId,
        'month': month,
        'generated_at': generatedAt.toIso8601String(),
        'counts': counts,
        'visit_ids': visitIds,
        'pending_sync': pendingSync,
        'schema_version': 1,
        'incentive_mapping': 'not_applied',
        'sync_status': syncStatus.name,
      };

  ActivityReport copyWith({SyncStatus? syncStatus}) => ActivityReport(
        id: id,
        ashaId: ashaId,
        month: month,
        generatedAt: generatedAt,
        counts: counts,
        visitIds: visitIds,
        pendingSync: pendingSync,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  factory ActivityReport.fromJson(Map<String, dynamic> j) => ActivityReport(
        id: j['id'] as String,
        ashaId: j['asha_id'] as String? ?? '',
        month: j['month'] as String? ?? '',
        generatedAt: parseDate(j['generated_at']) ?? DateTime.now(),
        counts: Map<String, dynamic>.from(j['counts'] as Map? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        visitIds: ((j['visit_ids'] as List?) ?? const []).map((e) => '$e').toList(),
        pendingSync: (j['pending_sync'] as num?)?.toInt() ?? 0,
        syncStatus: SyncStatus.fromName(j['sync_status'] as String?),
      );
}
