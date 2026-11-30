import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../local_storage/local_store.dart';
import '../models/enums.dart';
import '../models/followup.dart';
import '../models/user_profile.dart';
import 'firebase_bootstrap.dart';

class SyncResult {
  const SyncResult({this.pushed = 0, this.failed = 0, this.demo = false, this.offline = false, this.message});
  final int pushed;
  final int failed;
  final bool demo;
  final bool offline;
  final String? message;
}

/// Durable, idempotent sync queue.
///
/// * Every record has a client-generated UUID, so re-sending is harmless.
/// * The queue is keyed by `box/id`: repeated edits collapse to one entry and
///   the LATEST local copy is sent.
/// * Visits and alerts are create-only on the server (never overwritten), so a
///   retry can never duplicate or clobber server-side state.
/// * Follow-ups can be edited by ASHA and ANM; conflicts are resolved with
///   [Followup.resolve] inside a transaction.
class SyncService {
  SyncService(this.store);
  final KeyValueStore store;

  static const collections = {
    Boxes.visits: 'visits',
    Boxes.followups: 'followups',
    Boxes.alerts: 'alerts',
    Boxes.reports: 'activity_reports',
    Boxes.beneficiaries: 'beneficiaries',
  };
  static const _createOnly = {Boxes.visits, Boxes.alerts};

  final List<StreamSubscription<dynamic>> _subs = [];
  bool _running = false;

  Future<void> enqueue(String box, String id) async {
    final key = '$box/$id';
    final prev = store.get(Boxes.syncQueue, key);
    await store.put(Boxes.syncQueue, key, {
      'box': box,
      'id': id,
      'enqueued_at': DateTime.now().toIso8601String(),
      'attempts': prev?['attempts'] ?? 0,
    });
  }

  int get pendingCount => store.all(Boxes.syncQueue).length;

  Future<SyncResult> run({required bool online}) async {
    if (_running) return const SyncResult(message: 'busy');
    _running = true;
    try {
      final queue = store.all(Boxes.syncQueue);
      if (queue.isEmpty) return const SyncResult();
      if (!online) return SyncResult(offline: true, failed: 0, message: '${queue.length} pending');

      if (!FirebaseBootstrap.isReady) {
        // DEMO: no backend configured. Records stay on this device and are
        // marked "demoLocal" — never reported as synced to a server.
        for (final q in queue) {
          final box = q['box'] as String, id = q['id'] as String;
          final rec = store.get(box, id);
          if (rec != null) {
            rec['sync_status'] = SyncStatus.demoLocal.name;
            if (box == Boxes.alerts && rec['delivery_status'] == DeliveryStatus.pending.name) {
              rec['delivery_status'] = DeliveryStatus.demoSimulated.name;
            }
            await store.put(box, id, rec);
          }
          await store.delete(Boxes.syncQueue, '$box/$id');
        }
        return SyncResult(pushed: queue.length, demo: true);
      }

      final db = FirebaseFirestore.instance;
      var pushed = 0, failed = 0;
      // Oldest first.
      queue.sort((a, b) => (a['enqueued_at'] as String).compareTo(b['enqueued_at'] as String));
      for (final q in queue) {
        final box = q['box'] as String, id = q['id'] as String;
        final key = '$box/$id';
        final rec = store.get(box, id);
        if (rec == null) {
          await store.delete(Boxes.syncQueue, key);
          continue;
        }
        try {
          final ref = db.collection(collections[box]!).doc(id);
          if (box == Boxes.followups) {
            final resolved = await _pushFollowup(db, ref, Followup.fromJson(rec));
            final local = resolved.toJson()..['sync_status'] = SyncStatus.synced.name;
            await store.put(box, id, local);
          } else {
            final data = Map<String, dynamic>.from(rec)
              ..['sync_status'] = SyncStatus.synced.name
              ..['server_updated_at'] = FieldValue.serverTimestamp();
            if (_createOnly.contains(box)) {
              await db.runTransaction((tx) async {
                final snap = await tx.get(ref);
                if (!snap.exists) tx.set(ref, data);
              }).timeout(const Duration(seconds: 20));
            } else {
              await ref.set(data, SetOptions(merge: true)).timeout(const Duration(seconds: 20));
            }
            rec['sync_status'] = SyncStatus.synced.name;
            rec['synced_at'] = DateTime.now().toIso8601String();
            await store.put(box, id, rec);
          }
          await store.delete(Boxes.syncQueue, key);
          pushed++;
        } catch (e) {
          failed++;
          debugPrint('sync failed for $key: $e');
          rec['sync_status'] = SyncStatus.failed.name;
          await store.put(box, id, rec);
          q['attempts'] = ((q['attempts'] as num?) ?? 0) + 1;
          await store.put(Boxes.syncQueue, key, q);
        }
      }
      return SyncResult(pushed: pushed, failed: failed);
    } finally {
      _running = false;
    }
  }

  Future<Followup> _pushFollowup(
      FirebaseFirestore db, DocumentReference<Map<String, dynamic>> ref, Followup local) async {
    return db.runTransaction<Followup>((tx) async {
      final snap = await tx.get(ref);
      var out = local;
      if (snap.exists) {
        final remote = Followup.fromJson(sanitize(snap.data()!));
        out = Followup.resolve(local, remote);
      }
      tx.set(ref, {
        ...out.toJson(),
        'sync_status': SyncStatus.synced.name,
        'server_updated_at': FieldValue.serverTimestamp(),
      });
      return out;
    }).timeout(const Duration(seconds: 20));
  }

  /// Pulls the records this user is allowed to see (security rules enforce
  /// the same scoping server-side) and merges them into the local store.
  Future<void> pull(UserProfile user) async {
    if (!FirebaseBootstrap.isReady) return;
    final db = FirebaseFirestore.instance;
    final villages = user.role == UserRole.anm ? user.assignedVillageIds : [user.villageId];
    if (villages.isEmpty) return;
    Query<Map<String, dynamic>> scoped(String col) => user.role == UserRole.asha
        ? db.collection(col).where('asha_id', isEqualTo: user.id)
        : db.collection(col).where('village_id', whereIn: villages);
    try {
      final results = await Future.wait([
        scoped('beneficiaries').get(),
        scoped('visits').orderBy('visited_at', descending: true).limit(500).get(),
        scoped('followups').get(),
        scoped('alerts').get(),
      ]).timeout(const Duration(seconds: 25));
      await _merge(Boxes.beneficiaries, results[0].docs);
      await _merge(Boxes.visits, results[1].docs);
      await _merge(Boxes.followups, results[2].docs);
      await _merge(Boxes.alerts, results[3].docs);
      if (user.role == UserRole.anm) {
        final ashas = await db
            .collection('users')
            .where('village_id', whereIn: villages)
            .get()
            .timeout(const Duration(seconds: 15));
        for (final d in ashas.docs) {
          await store.put(Boxes.users, d.id, sanitize({...d.data(), 'id': d.id}));
        }
      }
    } catch (e) {
      debugPrint('pull failed: $e');
    }
  }

  /// Live listeners so the ANM dashboard and the ASHA's follow-up statuses
  /// update in real time.
  void listen(UserProfile user, VoidCallback onChange) {
    stopListening();
    if (!FirebaseBootstrap.isReady) return;
    final db = FirebaseFirestore.instance;
    final villages = user.role == UserRole.anm ? user.assignedVillageIds : [user.villageId];
    if (villages.isEmpty) return;
    Query<Map<String, dynamic>> scoped(String col) => user.role == UserRole.asha
        ? db.collection(col).where('asha_id', isEqualTo: user.id)
        : db.collection(col).where('village_id', whereIn: villages);
    void sub(String box, Query<Map<String, dynamic>> q) {
      _subs.add(q.snapshots().listen((s) async {
        await _merge(box, s.docs);
        onChange();
      }, onError: (Object e) => debugPrint('listener $box: $e')));
    }

    sub(Boxes.followups, scoped('followups'));
    sub(Boxes.alerts, scoped('alerts'));
    if (user.role == UserRole.anm) {
      sub(Boxes.visits, scoped('visits').orderBy('visited_at', descending: true).limit(500));
    }
  }

  void stopListening() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  Future<void> _merge(String box, List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final queued = store.all(Boxes.syncQueue).map((q) => '${q['box']}/${q['id']}').toSet();
    for (final d in docs) {
      final remote = sanitize({...d.data(), 'id': d.id});
      final hasLocalChange = queued.contains('$box/${d.id}');
      if (hasLocalChange) {
        if (box == Boxes.followups) {
          final local = store.get(box, d.id);
          if (local != null) {
            final merged = Followup.resolve(Followup.fromJson(local), Followup.fromJson(remote));
            await store.put(box, d.id, merged.toJson());
          }
        }
        continue; // local unsynced change wins until pushed
      }
      remote['sync_status'] = SyncStatus.synced.name;
      await store.put(box, d.id, remote);
    }
  }

  /// Converts Firestore types (Timestamp, etc.) to JSON-safe values.
  static Map<String, dynamic> sanitize(Map<String, dynamic> m) =>
      m.map((k, v) => MapEntry(k, _clean(v)));

  static dynamic _clean(dynamic v) {
    if (v is Timestamp) return v.toDate().toIso8601String();
    if (v is FieldValue) return null;
    if (v is Map) return v.map((k, x) => MapEntry('$k', _clean(x)));
    if (v is List) return v.map(_clean).toList();
    if (v is GeoPoint || v is DocumentReference) return v.toString();
    return v;
  }
}
