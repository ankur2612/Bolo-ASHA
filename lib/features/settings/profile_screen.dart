import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bolo_logo.dart';
import '../../core/widgets/common.dart';
import '../../data/firebase/firebase_bootstrap.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/app_controller.dart';
import '../voice_assistant/speech/speech_service.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appControllerProvider);
    final ctl = ref.read(appControllerProvider.notifier);
    final s = S(app.language);
    final u = app.user!;
    return Scaffold(
      appBar: AppBar(title: Text(s.t('profile'))),
      body: PhoneFrame(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(radius: 28, backgroundColor: AppColors.sage, child: Icon(Icons.person_rounded, color: AppColors.primary, size: 32)),
              title: Text(s.localName(u.nameLocal), style: Theme.of(context).textTheme.titleLarge),
              subtitle: Text('${u.role.name.toUpperCase()} · ${u.villageName} · ${u.block}\nID: ${u.id}'),
            ),
          ),
          SectionTitle(s.t('changeLanguage')),
          Wrap(spacing: 10, runSpacing: 10, children: [
            for (final l in AppLanguage.values)
              ChoiceChip(
                label: Text(l.nativeName, style: const TextStyle(fontSize: 18)),
                selected: app.language == l,
                onSelected: (_) => ctl.setLanguage(l),
              ),
          ]),
          SectionTitle(s.t('speechEngine')),
          Card(
            child: RadioGroup<SpeechEngine>(
              groupValue: app.engine,
              onChanged: (e) => e == null ? null : ctl.setEngine(e),
              child: Column(children: [
                _engine(SpeechEngine.auto, 'Auto', 'Wispr Flow when online, on-device when offline'),
                _engine(SpeechEngine.wisprFlow, 'Wispr Flow', FirebaseBootstrap.isReady ? 'Cloud · needs internet' : 'Needs Firebase backend (not configured)'),
                _engine(SpeechEngine.whisper, 'Whisper (via Cloud Function)', FirebaseBootstrap.isReady ? 'Cloud · needs internet' : 'Needs Firebase backend (not configured)'),
                _engine(SpeechEngine.device, 'On-device recogniser', 'Android / browser speech · offline with language pack'),
                _engine(SpeechEngine.demo, 'DEMO (typed / scripted)', 'No microphone needed'),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: SwitchListTile(
              value: app.cloudExtraction,
              onChanged: FirebaseBootstrap.isReady ? ctl.setCloudExtraction : null,
              title: Text(s.t('cloudAi')),
              subtitle: const Text('Transcript text is sent to the secure extractVisit function. Off = fully on-device rules.'),
            ),
          ),
          SectionTitle('Demo & judges'),
          Card(
            color: AppColors.warningSoft,
            child: Column(children: [
              ListTile(
                leading: const DemoBadge(),
                title: Text(app.demoMode ? 'Local DEMO mode (no Firebase configured)' : 'Connected: ${AppConfig.firebaseProjectId}'),
                subtitle: Text(s.t('syntheticNotice')),
              ),
              SwitchListTile(
                value: app.simulateOffline,
                onChanged: ctl.setSimulateOffline,
                title: Text(s.t('simulateOffline')),
                secondary: const Icon(Icons.wifi_off_rounded),
              ),
              if (app.demoMode)
                ListTile(
                  leading: const Icon(Icons.dashboard_customize_rounded, color: AppColors.primary),
                  title: Text(app.isAnm ? 'Switch back to ASHA app' : s.t('anmDemo')),
                  subtitle: const Text('Same device, same data — shows the ANM view of records just captured'),
                  trailing: const Icon(Icons.swap_horiz_rounded),
                  onTap: () async {
                    await ctl.switchDemoRole(app.isAnm ? UserRole.asha : UserRole.anm);
                    if (context.mounted) context.go(app.isAnm ? '/' : '/anm');
                  },
                ),
              if (app.demoMode)
                ListTile(
                  leading: const Icon(Icons.restart_alt_rounded, color: AppColors.danger),
                  title: Text(s.t('resetDemo')),
                  onTap: () async {
                    await ctl.resetDemoData();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Synthetic demo data restored')));
                    }
                  },
                ),
            ]),
          ),
          if (!app.demoMode) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: ctl.signOut, icon: const Icon(Icons.logout_rounded), label: const Text('Sign out')),
          ],
          const SizedBox(height: 24),
          const Center(child: BoloWordmark(size: 32)),
          Center(child: Text(s.t('tagline'), style: Theme.of(context).textTheme.bodySmall)),
        ]),
      ),
    );
  }

  Widget _engine(SpeechEngine e, String title, String sub) => RadioListTile<SpeechEngine>(
        value: e,
        title: Text(title),
        subtitle: Text(sub),
      );
}
