import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

/// Durable on-device key/value storage. Every record is stored as JSON
/// under its client-generated id, so writes are idempotent.
abstract class KeyValueStore {
  Future<void> init();
  List<Map<String, dynamic>> all(String box);
  Map<String, dynamic>? get(String box, String id);
  Future<void> put(String box, String id, Map<String, dynamic> value);
  Future<void> putAll(String box, Map<String, Map<String, dynamic>> values);
  Future<void> delete(String box, String id);
  Future<void> clear(String box);
}

class Boxes {
  Boxes._();
  static const users = 'users';
  static const beneficiaries = 'beneficiaries';
  static const visits = 'visits';
  static const followups = 'followups';
  static const alerts = 'alerts';
  static const reports = 'activity_reports';
  static const syncQueue = 'sync_queue';
  static const meta = 'meta';
  static const all = [users, beneficiaries, visits, followups, alerts, reports, syncQueue, meta];
}

class HiveStore implements KeyValueStore {
  final Map<String, Box<String>> _boxes = {};

  @override
  Future<void> init() async {
    await Hive.initFlutter('bolo_asha');
    for (final b in Boxes.all) {
      _boxes[b] = await Hive.openBox<String>(b);
    }
  }

  Box<String> _b(String name) => _boxes[name]!;

  @override
  List<Map<String, dynamic>> all(String box) => _b(box)
      .values
      .map((s) => Map<String, dynamic>.from(jsonDecode(s) as Map))
      .toList();

  @override
  Map<String, dynamic>? get(String box, String id) {
    final s = _b(box).get(id);
    return s == null ? null : Map<String, dynamic>.from(jsonDecode(s) as Map);
  }

  @override
  Future<void> put(String box, String id, Map<String, dynamic> value) =>
      _b(box).put(id, jsonEncode(value));

  @override
  Future<void> putAll(String box, Map<String, Map<String, dynamic>> values) =>
      _b(box).putAll(values.map((k, v) => MapEntry(k, jsonEncode(v))));

  @override
  Future<void> delete(String box, String id) => _b(box).delete(id);

  @override
  Future<void> clear(String box) => _b(box).clear();
}

/// In-memory store for tests.
class MemoryStore implements KeyValueStore {
  final Map<String, Map<String, String>> _data = {for (final b in Boxes.all) b: {}};

  @override
  Future<void> init() async {}

  @override
  List<Map<String, dynamic>> all(String box) => _data[box]!
      .values
      .map((s) => Map<String, dynamic>.from(jsonDecode(s) as Map))
      .toList();

  @override
  Map<String, dynamic>? get(String box, String id) {
    final s = _data[box]![id];
    return s == null ? null : Map<String, dynamic>.from(jsonDecode(s) as Map);
  }

  @override
  Future<void> put(String box, String id, Map<String, dynamic> value) async =>
      _data[box]![id] = jsonEncode(value);

  @override
  Future<void> putAll(String box, Map<String, Map<String, dynamic>> values) async =>
      values.forEach((k, v) => _data[box]![k] = jsonEncode(v));

  @override
  Future<void> delete(String box, String id) async => _data[box]!.remove(id);

  @override
  Future<void> clear(String box) async => _data[box]!.clear();
}
