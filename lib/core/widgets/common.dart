import 'package:flutter/material.dart';

import '../../data/models/enums.dart';
import '../theme/app_theme.dart';

IconData categoryIcon(Object c) {
  final name = c is BeneficiaryCategory ? c.name : (c as VisitType).name;
  return switch (name) {
    'pregnancy' => Icons.pregnant_woman_rounded,
    'newborn' => Icons.child_care_rounded,
    'tb' => Icons.medication_rounded,
    'vaccination' => Icons.vaccines_rounded,
    _ => Icons.home_rounded,
  };
}

Color categoryColor(Object c) {
  final name = c is BeneficiaryCategory ? c.name : (c as VisitType).name;
  return switch (name) {
    'pregnancy' => const Color(0xFFB0487A),
    'newborn' => const Color(0xFF2F7FB8),
    'tb' => const Color(0xFF8A5A1E),
    'vaccination' => const Color(0xFF6B4BB0),
    _ => AppColors.primary,
  };
}

class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.size = 48});
  final Object category;
  final double size;
  @override
  Widget build(BuildContext context) {
    final c = categoryColor(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(categoryIcon(category), color: c, size: size * 0.56),
    );
  }
}

/// Sync state icon: grey cloud = waiting, green tick = on server,
/// phone = demo (this device only), red = failed (will retry).
class SyncIcon extends StatelessWidget {
  const SyncIcon(this.status, {super.key, this.size = 20});
  final SyncStatus status;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (icon, color, tip) = switch (status) {
      SyncStatus.pending => (Icons.cloud_upload_outlined, AppColors.offlineGrey, 'Saved on device — waiting to sync'),
      SyncStatus.synced => (Icons.cloud_done_rounded, AppColors.success, 'Synced to server'),
      SyncStatus.failed => (Icons.cloud_off_rounded, AppColors.danger, 'Sync failed — will retry'),
      SyncStatus.demoLocal => (Icons.phone_android_rounded, AppColors.primary, 'DEMO — stored on this device only'),
    };
    return Tooltip(message: tip, child: Icon(icon, color: color, size: size));
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color = AppColors.primary, this.icon, this.filled = false});
  final String text;
  final Color color;
  final IconData? icon;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 15, color: filled ? Colors.white : color), const SizedBox(width: 4)],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: filled ? Colors.white : color)),
          ),
        ]),
      );
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.label = 'DEMO'});
  final String label;
  @override
  Widget build(BuildContext context) =>
      Pill(label, color: AppColors.warning, icon: Icons.science_outlined, filled: true);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
        child: Row(children: [
          Expanded(child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
          ?trailing,
        ]),
      );
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.color = AppColors.primary, this.icon});
  final String value;
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (icon != null) Icon(icon, color: color, size: 22),
            if (icon != null) const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
          ]),
        ),
      );
}

Color followupColor(FollowupStatus s) => switch (s) {
      FollowupStatus.newCase || FollowupStatus.awaitingReview => AppColors.danger,
      FollowupStatus.acknowledged => AppColors.warning,
      FollowupStatus.scheduled => const Color(0xFF2F7FB8),
      FollowupStatus.completed => AppColors.success,
    };

/// Constrains phone-first screens on wide displays (web).
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: child),
      );
}
