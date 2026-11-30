import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../data/models/enums.dart';
import '../../../data/repositories/app_controller.dart';
import '../../visits/domain/clinical_rules.dart';
import '../voice_controller.dart';

/// Large icon-based card of the extracted fields. Every field has a speaker
/// button; required-but-missing fields get a red border; the field the
/// assistant is currently asking about is outlined in green; just-corrected
/// fields glow amber.
class VisitCard extends ConsumerWidget {
  const VisitCard({super.key, required this.onEdit});
  final void Function(String field) onEdit;

  static String _n(num? n) => n == null ? '' : (n == n.roundToDouble() ? '${n.toInt()}' : n.toStringAsFixed(1));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(voiceControllerProvider);
    final s = S(ref.watch(appControllerProvider.select((a) => a.language)));
    final b = v.beneficiary!;
    final type = v.type ?? VisitType.forCategory(b.category);
    final f = v.fields;
    final required = ClinicalRules.standard.requiredFields(type).toSet();
    final suspicious = ClinicalRules.standard.suspiciousFields(f, type).toSet();
    final c = ref.read(voiceControllerProvider.notifier);
    final editable = v.phase != VoicePhase.saved;

    Widget tile(String key, IconData icon, String? value, {bool wide = false}) {
      final missing = value == null || value.isEmpty;
      final asking = v.askField == key || (key == 'bp' && v.askField == 'bp_dia');
      final isRequired = required.contains(key);
      final highlighted = v.highlight.contains(key);
      final isSus = suspicious.contains(key) && !v.unusualConfirmed.contains(key);
      final borderColor = isSus
          ? AppColors.danger
          : asking
              ? AppColors.primary
              : missing && isRequired
                  ? AppColors.danger
                  : highlighted
                      ? AppColors.warning
                      : AppColors.border;
      return Material(
        color: highlighted ? AppColors.warningSoft : (missing && isRequired ? AppColors.dangerSoft : AppColors.surface),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: editable && key != 'medicines' && key != 'notes' && key != 'next_visit' ? () => onEdit(key == 'bp' && f.bpSystolic != null && f.bpDiastolic == null ? 'bp_dia' : key) : null,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: borderColor == AppColors.border ? 1 : 2.2),
            ),
            child: Row(children: [
              Icon(icon, color: missing && isRequired ? AppColors.danger : AppColors.primary, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(s.t('f_$key'), style: Theme.of(context).textTheme.labelSmall),
                  Text(
                    missing ? s.t('missing') : value,
                    maxLines: wide ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: missing ? 15 : 20,
                      fontWeight: FontWeight.w800,
                      color: missing ? (isRequired ? AppColors.danger : AppColors.textSecondary) : AppColors.text,
                    ),
                  ),
                ]),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Suniye',
                icon: const Icon(Icons.volume_up_rounded, color: AppColors.primary),
                onPressed: () => c.speak(c.fieldSpeech(key)),
              ),
            ]),
          ),
        ),
      );
    }

    final bp = f.bpSystolic == null ? null : '${f.bpSystolic}/${f.bpDiastolic ?? '?'}';
    final tiles = <Widget>[
      if (type == VisitType.pregnancy || f.pregnancyMonth != null)
        tile('pregnancy_month', Icons.pregnant_woman_rounded, f.pregnancyMonth == null ? null : s.t('rb_month', {'v': f.pregnancyMonth})),
      if (type != VisitType.vaccination) tile('bp', Icons.favorite_rounded, bp),
      tile('weight', Icons.monitor_weight_rounded, f.weightKg == null ? null : '${_n(f.weightKg)} kg'),
      tile('next_visit', Icons.event_rounded, f.nextVisitDate == null ? null : s.date(f.nextVisitDate!)),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CategoryAvatar(type, size: 52),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name(b), style: Theme.of(context).textTheme.titleLarge),
                Text('${s.t('ward')} ${b.ward} · ${s.localName(b.husbandNameLocal)}',
                    style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            Pill(s.visitType(type), color: categoryColor(type)),
          ]),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth > 360 ? (box.maxWidth - 10) / 2 : box.maxWidth;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final t in tiles) SizedBox(width: w, child: t),
              SizedBox(
                width: box.maxWidth,
                child: tile('medicines', Icons.medication_rounded,
                    f.medicines.isEmpty ? null : f.medicines.map(s.medicine).join(', '), wide: true),
              ),
              if (f.notes.isNotEmpty)
                SizedBox(width: box.maxWidth, child: tile('notes', Icons.sticky_note_2_rounded, f.notes, wide: true)),
            ]);
          }),
        ]),
      ),
    );
  }
}
