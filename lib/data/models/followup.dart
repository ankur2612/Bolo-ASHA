import 'beneficiary.dart' show parseDate;
import 'enums.dart';

class FollowupEvent {
  const FollowupEvent({
    required this.id,
    required this.at,
    required this.by,
    required this.byRole,
    this.status,
    this.note,
  });

  /// Unique id so that histories edited on two devices can be merged
  /// (set-union) without duplicates.
  final String id;
  final DateTime at;
  final String by;
  final String byRole;
  final FollowupStatus? status;
  final String? note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'at': at.toIso8601String(),
        'by': by,
        'by_role': byRole,
        'status': status?.name,
        'note': note,
      };

  factory FollowupEvent.fromJson(Map<String, dynamic> j) => FollowupEvent(
        id: j['id'] as String,
        at: parseDate(j['at']) ?? DateTime.now(),
        by: j['by'] as String? ?? '',
        byRole: j['by_role'] as String? ?? '',
        status: j['status'] == null ? null : FollowupStatus.fromName(j['status'] as String),
        note: j['note'] as String?,
      );
}

class Followup {
  const Followup({
    required this.id,
    required this.visitId,
    required this.beneficiaryId,
    required this.beneficiaryName,
    required this.ward,
    required this.ashaId,
    required this.villageId,
    required this.reason,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.scheduledDate,
    this.acknowledgedAt,
    this.acknowledgedBy,
    this.events = const [],
    this.version = 1,
    this.syncStatus = SyncStatus.pending,
    this.isDemo = false,
  });

  final String id;
  final String visitId;
  final String beneficiaryId;
  final String beneficiaryName;
  final int ward;
  final String ashaId;
  final String villageId;
  final String reason;
  final FollowupStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? scheduledDate;
  final DateTime? acknowledgedAt;
  final String? acknowledgedBy;
  final List<FollowupEvent> events;
  final int version;
  final SyncStatus syncStatus;
  final bool isDemo;

  bool get isOpen => status.isOpen;

  /// Follow-up scheduled in the past but not completed.
  bool get isOverdue =>
      isOpen &&
      scheduledDate != null &&
      scheduledDate!.isBefore(DateTime.now().subtract(const Duration(days: 1)));

  Followup copyWith({
    FollowupStatus? status,
    DateTime? scheduledDate,
    DateTime? acknowledgedAt,
    String? acknowledgedBy,
    List<FollowupEvent>? events,
    int? version,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
  }) =>
      Followup(
        id: id,
        visitId: visitId,
        beneficiaryId: beneficiaryId,
        beneficiaryName: beneficiaryName,
        ward: ward,
        ashaId: ashaId,
        villageId: villageId,
        reason: reason,
        status: status ?? this.status,
        createdAt: createdAt,
        updatedAt: updatedAt ?? DateTime.now(),
        scheduledDate: scheduledDate ?? this.scheduledDate,
        acknowledgedAt: acknowledgedAt ?? this.acknowledgedAt,
        acknowledgedBy: acknowledgedBy ?? this.acknowledgedBy,
        events: events ?? this.events,
        version: version ?? this.version,
        syncStatus: syncStatus ?? this.syncStatus,
        isDemo: isDemo,
      );

  /// Explicit, deterministic conflict resolution between a local and a
  /// remote copy of the same follow-up:
  ///  * event histories are merged as a set-union by event id;
  ///  * the furthest-advanced lifecycle status wins (status never regresses);
  ///  * scheduled date / acknowledgement come from the newest writer;
  ///  * version = max + 1 so both sides converge.
  static Followup resolve(Followup local, Followup remote) {
    final byId = <String, FollowupEvent>{
      for (final e in remote.events) e.id: e,
      for (final e in local.events) e.id: e,
    };
    final events = byId.values.toList()..sort((a, b) => a.at.compareTo(b.at));
    final newer = local.updatedAt.isAfter(remote.updatedAt) ? local : remote;
    final status = local.status.index >= remote.status.index ? local.status : remote.status;
    return Followup(
      id: local.id,
      visitId: local.visitId,
      beneficiaryId: local.beneficiaryId,
      beneficiaryName: local.beneficiaryName,
      ward: local.ward,
      ashaId: local.ashaId,
      villageId: local.villageId,
      reason: local.reason,
      status: status,
      createdAt: local.createdAt.isBefore(remote.createdAt) ? local.createdAt : remote.createdAt,
      updatedAt: DateTime.now(),
      scheduledDate: newer.scheduledDate ?? local.scheduledDate ?? remote.scheduledDate,
      acknowledgedAt: remote.acknowledgedAt ?? local.acknowledgedAt,
      acknowledgedBy: remote.acknowledgedBy ?? local.acknowledgedBy,
      events: events,
      version: (local.version > remote.version ? local.version : remote.version) + 1,
      syncStatus: SyncStatus.pending,
      isDemo: local.isDemo,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'visit_id': visitId,
        'beneficiary_id': beneficiaryId,
        'beneficiary_name': beneficiaryName,
        'ward': ward,
        'asha_id': ashaId,
        'village_id': villageId,
        'reason': reason,
        'status': status.name,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'scheduled_date': scheduledDate?.toIso8601String(),
        'acknowledged_at': acknowledgedAt?.toIso8601String(),
        'acknowledged_by': acknowledgedBy,
        'events': events.map((e) => e.toJson()).toList(),
        'version': version,
        'sync_status': syncStatus.name,
        'is_demo': isDemo,
      };

  factory Followup.fromJson(Map<String, dynamic> j) => Followup(
        id: j['id'] as String,
        visitId: j['visit_id'] as String? ?? '',
        beneficiaryId: j['beneficiary_id'] as String? ?? '',
        beneficiaryName: j['beneficiary_name'] as String? ?? '',
        ward: (j['ward'] as num?)?.toInt() ?? 0,
        ashaId: j['asha_id'] as String? ?? '',
        villageId: j['village_id'] as String? ?? '',
        reason: j['reason'] as String? ?? '',
        status: FollowupStatus.fromName(j['status'] as String?),
        createdAt: parseDate(j['created_at']) ?? DateTime.now(),
        updatedAt: parseDate(j['updated_at']) ?? DateTime.now(),
        scheduledDate: parseDate(j['scheduled_date']),
        acknowledgedAt: parseDate(j['acknowledged_at']),
        acknowledgedBy: j['acknowledged_by'] as String?,
        events: ((j['events'] as List?) ?? const [])
            .map((e) => FollowupEvent.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        version: (j['version'] as num?)?.toInt() ?? 1,
        syncStatus: SyncStatus.fromName(j['sync_status'] as String?),
        isDemo: j['is_demo'] as bool? ?? false,
      );
}

class Alert {
  const Alert({
    required this.id,
    required this.followupId,
    required this.visitId,
    required this.beneficiaryId,
    required this.ashaId,
    required this.villageId,
    required this.type,
    required this.message,
    required this.createdAt,
    this.deliveryStatus = DeliveryStatus.pending,
    this.attempts = 0,
    this.lastAttemptAt,
    this.syncStatus = SyncStatus.pending,
  });

  final String id;
  final String followupId;
  final String visitId;
  final String beneficiaryId;
  final String ashaId;
  final String villageId;
  final String type;
  final String message;
  final DateTime createdAt;
  final DeliveryStatus deliveryStatus;
  final int attempts;
  final DateTime? lastAttemptAt;
  final SyncStatus syncStatus;

  Alert copyWith({
    DeliveryStatus? deliveryStatus,
    int? attempts,
    DateTime? lastAttemptAt,
    SyncStatus? syncStatus,
  }) =>
      Alert(
        id: id,
        followupId: followupId,
        visitId: visitId,
        beneficiaryId: beneficiaryId,
        ashaId: ashaId,
        villageId: villageId,
        type: type,
        message: message,
        createdAt: createdAt,
        deliveryStatus: deliveryStatus ?? this.deliveryStatus,
        attempts: attempts ?? this.attempts,
        lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'followup_id': followupId,
        'visit_id': visitId,
        'beneficiary_id': beneficiaryId,
        'asha_id': ashaId,
        'village_id': villageId,
        'type': type,
        'message': message,
        'created_at': createdAt.toIso8601String(),
        'delivery_status': deliveryStatus.name,
        'attempts': attempts,
        'last_attempt_at': lastAttemptAt?.toIso8601String(),
        'sync_status': syncStatus.name,
      };

  factory Alert.fromJson(Map<String, dynamic> j) => Alert(
        id: j['id'] as String,
        followupId: j['followup_id'] as String? ?? '',
        visitId: j['visit_id'] as String? ?? '',
        beneficiaryId: j['beneficiary_id'] as String? ?? '',
        ashaId: j['asha_id'] as String? ?? '',
        villageId: j['village_id'] as String? ?? '',
        type: j['type'] as String? ?? 'high_bp',
        message: j['message'] as String? ?? '',
        createdAt: parseDate(j['created_at']) ?? DateTime.now(),
        deliveryStatus: DeliveryStatus.fromName(j['delivery_status'] as String?),
        attempts: (j['attempts'] as num?)?.toInt() ?? 0,
        lastAttemptAt: parseDate(j['last_attempt_at']),
        syncStatus: SyncStatus.fromName(j['sync_status'] as String?),
      );
}
