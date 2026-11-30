// Exports the app's SYNTHETIC demo data to functions/seed/seed.json so the
// Firebase seed script loads exactly the same records the offline demo uses.
//
//   dart run tool/export_seed.dart
import 'dart:convert';
import 'dart:io';

import 'package:bolo_asha/data/mock_data/seed_data.dart';

void main() {
  final seed = SeedData.build();
  final out = {
    'notice': 'SYNTHETIC DEMONSTRATION DATA — not real patients.',
    'generated_at': DateTime.now().toIso8601String(),
    'villages': [
      {'id': SeedData.villageId, 'name': 'Rampur', 'name_local': 'रामपुर', 'block': 'Rampur Block', 'synthetic': true},
    ],
    'users': seed.users.map((u) => u.toJson()).toList(),
    'beneficiaries': seed.beneficiaries.map((b) => b.toJson()).toList(),
    'visits': seed.visits.map((v) => v.toJson()..['sync_status'] = 'synced').toList(),
    'followups': seed.followups.map((f) => f.toJson()..['sync_status'] = 'synced').toList(),
    'alerts': seed.alerts.map((a) => a.toJson()..['sync_status'] = 'synced').toList(),
  };
  final file = File('functions/seed/seed.json')..createSync(recursive: true);
  file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(out));
  stdout.writeln('Wrote ${file.path}: ${seed.beneficiaries.length} beneficiaries, ${seed.visits.length} visits');
}
