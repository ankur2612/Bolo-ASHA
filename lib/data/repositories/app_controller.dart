import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/services/tts_service.dart';
import '../../features/my_work/activity_summary.dart';
import '../../features/visits/domain/visit_recorder.dart';
import '../../features/voice_assistant/speech/speech_service.dart';
import '../firebase/firebase_bootstrap.dart';
import '../firebase/sync_service.dart';
import '../local_storage/local_store.dart';
import '../mock_data/seed_data.dart';
import '../models/beneficiary.dart';
import '../models/enums.dart';
import '../models/followup.dart';
import '../models/user_profile.dart';
import '../models/visit.dart';

final storeProvider = Provider<KeyValueStore>((ref) => throw UnimplementedError('override in main'));
final ttsProvider = Provider<TtsService>((ref) => TtsService());
final appControllerProvider = NotifierProvider<AppController, AppData>(AppController.new);

@immutable
class AppData {
  const AppData({
    this.loaded = false,
    this.user,
    this.language = AppLanguage.hi,
    this.languageChosen = false,
    this.beneficiaries = const [],
    this.visits = const [],
    this.followups = const [],
    this.alerts = const [],
    this.reports = const [],
    this.users = const [],
    this.networkOnline = true,
    this.simulateOffline = false,
    this.engine = SpeechEngine.auto,
    this.cloudExtraction = false,
    this.pendingSync = 0,
    this.syncing = false,
    this.lastSyncAt,
    this.lastSyncMessage,
  });

  final bool loaded;
  final UserProfile? user;
  final AppLanguage language;
  final bool languageChosen;
  final List<Beneficiary> beneficiaries;
  final List<Visit> visits;
  final List<Followup> followups;
  final List<Alert> alerts;
  final List<ActivityReport> reports;
  final List<UserProfile> users;
  final bool networkOnline;
  final bool simulateOffline;
  final SpeechEngine engine;
  final bool cloudExtraction;
  final int pendingSync;
  final bool syncing;
  final DateTime? lastSyncAt;
  final String? lastSyncMessage;

  bool get online => networkOnline && !simulateOffline;
  bool get demoMode => !FirebaseBootstrap.isReady;
  bool get isAnm => user?.role == UserRole.anm;

  /// Records the current user may see (mirrors Firestore security rules).
  bool _visible(String ashaId, String villageId) {
    final u = user;
    if (u == null) return false;
    if (u.role == UserRole.asha) return ashaId == u.id;
    return u.assignedAshaIds.contains(ashaId) || u.assignedVillageIds.contains(villageId);
  }

  List<Beneficiary> get myBeneficiaries =>
      beneficiaries.where((b) => _visible(b.ashaId, b.villageId)).toList();
  List<Visit> get myVisits => visits.where((v) => _visible(v.ashaId, v.villageId)).toList()
    ..sort((a, b) => b.visitedAt.compareTo(a.visitedAt));
  List<Followup> get myFollowups => followups.where((f) => _visible(f.ashaId, f.villageId)).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<Alert> get myAlerts => alerts.where((a) => _visible(a.ashaId, a.villageId)).toList();

  Beneficiary? beneficiary(String id) {
    for (final b in beneficiaries) {
      if (b.id == id) return b;
    }
    return null;
  }

  Alert? alertFor(String followupId) {
    for (final a in alerts) {
      if (a.followupId == followupId) return a;
    }
    return null;
  }

  AppData copyWith({
    bool? loaded,
    UserProfile? user,
    bool clearUser = false,
    AppLanguage? language,
    bool? languageChosen,
    List<Beneficiary>? beneficiaries,
    List<Visit>? visits,
    List<Followup>? followups,
    List<Alert>? alerts,
    List<ActivityReport>? reports,
    List<UserProfile>? users,
    bool? networkOnline,
    bool? simulateOffline,
    SpeechEngine? engine,
    bool? cloudExtraction,
    int? pendingSync,
    bool? syncing,
    DateTime? lastSyncAt,
    String? lastSyncMessage,
  }) =>
      AppData(
        loaded: loaded ?? this.loaded,
        user: clearUser ? null : (user ?? this.user),
        language: language ?? this.language,
        languageChosen: languageChosen ?? this.languageChosen,
        beneficiaries: beneficiaries ?? this.beneficiaries,
        visits: visits ?? this.visits,
        followups: followups ?? this.followups,
        alerts: alerts ?? this.alerts,
        reports: reports ?? this.reports,
        users: users ?? this.users,
        networkOnline: networkOnline ?? this.networkOnline,
        simulateOffline: simulateOffline ?? this.simulateOffline,
        engine: engine ?? this.engine,
        cloudExtraction: cloudExtraction ?? this.cloudExtraction,
        pendingSync: pendingSync ?? this.pendingSync,
        syncing: syncing ?? this.syncing,
        lastSyncAt: lastSyncAt ?? this.lastSyncAt,
        lastSyncMessage: lastSyncMessage ?? this.lastSyncMessage,
      );
}

class AppController extends Notifier<AppData> {
  static const _uuid = Uuid();
  late final KeyValueStore _store;
  late final SyncService _sync;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _retryTimer;

  @override
  AppData build() {
    _store = ref.read(storeProvider);
    _sync = SyncService(_store);
    ref.onDispose(() {
      _connSub?.cancel();
      _retryTimer?.cancel();
      _sync.stopListening();
    });
    return const AppData();
  }

  // ---------------------------------------------------------------- startup
  Future<void> init({bool watchConnectivity = true}) async {
    final s = _store.get(Boxes.meta, 'settings') ?? {};
    if (!FirebaseBootstrap.isReady && _store.all(Boxes.beneficiaries).isEmpty) {
      await _seedLocal();
    }
    UserProfile? user;
    if (FirebaseBootstrap.isReady) {
      final fu = FirebaseAuth.instance.currentUser;
      if (fu != null) user = await _loadProfile(fu.uid);
    } else {
      final role = UserRole.fromName(s['role'] as String?);
      user = role == UserRole.anm ? SeedData.anmProfile : SeedData.ashaProfile;
    }
    state = state.copyWith(
      loaded: true,
      user: user,
      language: AppLanguage.fromCode(s['language'] as String?),
      languageChosen: s['language_chosen'] as bool? ?? false,
      engine: SpeechEngine.fromName(s['engine'] as String?),
      cloudExtraction: s['cloud_extraction'] as bool? ?? false,
      simulateOffline: s['simulate_offline'] as bool? ?? false,
    );
    _reload();
    await _applyJudgeLink();
    if (watchConnectivity) {
      try {
        final c = Connectivity();
        _setNetwork(await c.checkConnectivity());
        _connSub = c.onConnectivityChanged.listen(_setNetwork);
      } catch (_) {}
      _retryTimer = Timer.periodic(const Duration(minutes: 2), (_) => syncNow(silent: true));
    }
    if (user != null) await _afterSignIn(user);
  }

  /// DEMO-only judge links on web, e.g. `/?lang=hi&role=anm`. Ignored when a
  /// real backend is configured (roles then come from Firebase Auth claims).
  Future<void> _applyJudgeLink() async {
    if (!kIsWeb || !state.demoMode) return;
    final q = Uri.base.queryParameters;
    final lang = q['lang'];
    if (lang != null && AppLanguage.values.any((l) => l.code == lang)) {
      await setLanguage(AppLanguage.fromCode(lang));
    }
    final role = q['role'];
    if (role == 'anm' || role == 'asha') await switchDemoRole(UserRole.fromName(role));
  }

  void _setNetwork(List<ConnectivityResult> r) {
    final online = r.any((x) => x != ConnectivityResult.none);
    final wasOnline = state.online;
    state = state.copyWith(networkOnline: online);
    if (!wasOnline && state.online) syncNow(silent: true);
  }

  Future<void> _seedLocal() async {
    final seed = SeedData.build();
    await _store.putAll(Boxes.users, {for (final u in seed.users) u.id: u.toJson()});
    await _store.putAll(Boxes.beneficiaries, {for (final b in seed.beneficiaries) b.id: b.toJson()});
    await _store.putAll(Boxes.visits, {for (final v in seed.visits) v.id: v.toJson()});
    await _store.putAll(Boxes.followups, {for (final f in seed.followups) f.id: f.toJson()});
    await _store.putAll(Boxes.alerts, {for (final a in seed.alerts) a.id: a.toJson()});
  }

  Future<UserProfile?> _loadProfile(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      if (!doc.exists) return null;
      final p = UserProfile.fromJson(SyncService.sanitize({...doc.data()!, 'id': uid}));
      await _store.put(Boxes.users, uid, p.toJson());
      return p;
    } catch (_) {
      final cached = _store.get(Boxes.users, uid);
      return cached == null ? null : UserProfile.fromJson(cached);
    }
  }

  Future<void> _afterSignIn(UserProfile user) async {
    if (!FirebaseBootstrap.isReady) return;
    unawaited(FirebaseBootstrap.registerMessaging(user.id));
    if (state.online) {
      await _sync.pull(user);
      _reload();
    }
    _sync.listen(user, _reload);
    unawaited(syncNow(silent: true));
  }

  void _reload() {
    state = state.copyWith(
      beneficiaries: _store.all(Boxes.beneficiaries).map(Beneficiary.fromJson).toList()
        ..sort((a, b) => a.id.compareTo(b.id)),
      visits: _store.all(Boxes.visits).map(Visit.fromJson).toList(),
      followups: _store.all(Boxes.followups).map(Followup.fromJson).toList(),
      alerts: _store.all(Boxes.alerts).map(Alert.fromJson).toList(),
      reports: _store.all(Boxes.reports).map(ActivityReport.fromJson).toList(),
      users: _store.all(Boxes.users).map(UserProfile.fromJson).toList(),
      pendingSync: _sync.pendingCount,
    );
  }

  Future<void> _saveSettings() => _store.put(Boxes.meta, 'settings', {
        'language': state.language.code,
        'language_chosen': state.languageChosen,
        'role': state.user?.role.name,
        'engine': state.engine.name,
        'cloud_extraction': state.cloudExtraction,
        'simulate_offline': state.simulateOffline,
      });

  // --------------------------------------------------------------- settings
  Future<void> setLanguage(AppLanguage l) async {
    state = state.copyWith(language: l, languageChosen: true);
    await _saveSettings();
  }

  Future<void> setEngine(SpeechEngine e) async {
    state = state.copyWith(engine: e);
    await _saveSettings();
  }

  Future<void> setCloudExtraction(bool v) async {
    state = state.copyWith(cloudExtraction: v);
    await _saveSettings();
  }

  Future<void> setSimulateOffline(bool v) async {
    state = state.copyWith(simulateOffline: v);
    await _saveSettings();
    if (!v) await syncNow(silent: true);
  }

  /// DEMO only: switch between the ASHA app and the ANM dashboard.
  Future<void> switchDemoRole(UserRole role) async {
    if (FirebaseBootstrap.isReady) return;
    state = state.copyWith(user: role == UserRole.anm ? SeedData.anmProfile : SeedData.ashaProfile);
    await _saveSettings();
  }

  Future<String?> signIn(String email, String password) async {
    if (!FirebaseBootstrap.isReady) return 'Firebase not configured';
    try {
      final cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email.trim(), password: password);
      final p = await _loadProfile(cred.user!.uid);
      if (p == null) return 'No profile for this account';
      state = state.copyWith(user: p);
      await _afterSignIn(p);
      return null;
    } on FirebaseAuthException catch (e) {
      return e.message ?? e.code;
    }
  }

  Future<void> signOut() async {
    _sync.stopListening();
    if (FirebaseBootstrap.isReady) await FirebaseAuth.instance.signOut();
    state = state.copyWith(clearUser: true);
  }

  Future<void> resetDemoData() async {
    for (final b in Boxes.all) {
      if (b != Boxes.meta) await _store.clear(b);
    }
    await _seedLocal();
    _reload();
  }

  // ----------------------------------------------------------------- visits
  /// Persist a visit the ASHA has EXPLICITLY confirmed.
  Future<RecordOutcome> saveConfirmedVisit({
    required Beneficiary beneficiary,
    required VisitType type,
    required HealthFields fields,
    required String transcript,
    required ConfirmationMethod method,
    String extractionSource = 'local_rules',
    String transcriptionSource = 'demo',
    List<String> unusualConfirmed = const [],
    String? language,
  }) async {
    final user = state.user!;
    final out = const VisitRecorder().record(
      beneficiary: beneficiary,
      type: type,
      fields: fields,
      transcript: transcript,
      language: language ?? state.language.code,
      method: method,
      ashaId: user.role == UserRole.asha ? user.id : beneficiary.ashaId,
      demoMode: state.demoMode,
      extractionSource: extractionSource,
      transcriptionSource: transcriptionSource,
      unusualConfirmed: unusualConfirmed,
    );
    // Write locally FIRST (never lose a confirmed record), then queue.
    await _store.put(Boxes.visits, out.visit.id, out.visit.toJson());
    await _store.put(Boxes.beneficiaries, out.beneficiary.id, out.beneficiary.toJson());
    await _sync.enqueue(Boxes.visits, out.visit.id);
    await _sync.enqueue(Boxes.beneficiaries, out.beneficiary.id);
    if (out.followup != null) {
      await _store.put(Boxes.followups, out.followup!.id, out.followup!.toJson());
      await _sync.enqueue(Boxes.followups, out.followup!.id);
    }
    if (out.alert != null) {
      await _store.put(Boxes.alerts, out.alert!.id, out.alert!.toJson());
      await _sync.enqueue(Boxes.alerts, out.alert!.id);
    }
    _reload();
    unawaited(FirebaseBootstrap.logEvent('visit_recorded', {'method': method.name}));
    unawaited(syncNow(silent: true));
    return out;
  }

  /// "Mark visit complete" button / voice: a visit with no measurements.
  Future<RecordOutcome> markVisitDone(Beneficiary b, {ConfirmationMethod method = ConfirmationMethod.tap}) =>
      saveConfirmedVisit(
        beneficiary: b,
        type: VisitType.forCategory(b.category),
        fields: const HealthFields(notes: 'Visit marked complete'),
        transcript: '',
        method: method,
        extractionSource: 'manual',
        transcriptionSource: 'none',
      );

  // -------------------------------------------------------------- followups
  Future<void> _updateFollowup(String id, Followup Function(Followup) f) async {
    final raw = _store.get(Boxes.followups, id);
    if (raw == null) return;
    final cur = Followup.fromJson(raw);
    final next = f(cur).copyWith(version: cur.version + 1, syncStatus: SyncStatus.pending);
    await _store.put(Boxes.followups, id, next.toJson());
    await _sync.enqueue(Boxes.followups, id);
    if (next.status == FollowupStatus.completed) {
      // Clear the beneficiary's high-risk flag only when no other open case remains.
      final others = state.followups.where((x) => x.beneficiaryId == cur.beneficiaryId && x.id != id && x.isOpen);
      final b = state.beneficiary(cur.beneficiaryId);
      if (b != null && others.isEmpty) {
        final nb = b.copyWith(riskStatus: RiskStatus.normal, updatedAt: DateTime.now());
        await _store.put(Boxes.beneficiaries, b.id, nb.toJson());
        await _sync.enqueue(Boxes.beneficiaries, b.id);
      }
    }
    _reload();
    unawaited(syncNow(silent: true));
  }

  FollowupEvent _event(FollowupStatus? s, String? note) => FollowupEvent(
        id: _uuid.v4(),
        at: DateTime.now(),
        by: state.user?.id ?? 'unknown',
        byRole: state.user?.role.name ?? 'unknown',
        status: s,
        note: note,
      );

  Future<void> acknowledgeFollowup(String id, {String? note}) => _updateFollowup(
      id,
      (f) => f.copyWith(
            status: f.status.index < FollowupStatus.acknowledged.index ? FollowupStatus.acknowledged : f.status,
            acknowledgedAt: DateTime.now(),
            acknowledgedBy: state.user?.id,
            events: [...f.events, _event(FollowupStatus.acknowledged, note)],
          ));

  Future<void> addFollowupNote(String id, String note) =>
      _updateFollowup(id, (f) => f.copyWith(events: [...f.events, _event(null, note)]));

  Future<void> scheduleFollowup(String id, DateTime date, {String? note}) => _updateFollowup(
      id,
      (f) => f.copyWith(
            status: FollowupStatus.scheduled,
            scheduledDate: date,
            acknowledgedAt: f.acknowledgedAt ?? DateTime.now(),
            acknowledgedBy: f.acknowledgedBy ?? state.user?.id,
            events: [...f.events, _event(FollowupStatus.scheduled, note ?? 'Review scheduled')],
          ));

  Future<void> completeFollowup(String id, {String? note}) => _updateFollowup(
      id,
      (f) => f.copyWith(
            status: FollowupStatus.completed,
            events: [...f.events, _event(FollowupStatus.completed, note)],
          ));

  // ---------------------------------------------------------------- reports
  Future<ActivityReport> generateReport(DateTime month, {String? ashaId}) async {
    final id = ashaId ?? state.user!.id;
    final r = ActivitySummary.build(state.visits, id, month).toReport(id);
    await _store.put(Boxes.reports, r.id, r.toJson());
    await _sync.enqueue(Boxes.reports, r.id);
    _reload();
    unawaited(syncNow(silent: true));
    return r;
  }

  // ------------------------------------------------------------------- sync
  Future<SyncResult> syncNow({bool silent = false}) async {
    if (state.syncing) return const SyncResult(message: 'busy');
    state = state.copyWith(syncing: true);
    try {
      final r = await _sync.run(online: state.online);
      final u = state.user;
      if (state.online && u != null && FirebaseBootstrap.isReady && !silent) await _sync.pull(u);
      _reload();
      state = state.copyWith(
        lastSyncAt: r.offline ? state.lastSyncAt : DateTime.now(),
        lastSyncMessage: r.demo ? 'demo' : (r.offline ? 'offline' : (r.failed > 0 ? 'failed' : 'ok')),
      );
      return r;
    } finally {
      state = state.copyWith(syncing: false);
    }
  }
}
