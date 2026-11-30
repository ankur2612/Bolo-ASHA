import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/bolo_logo.dart';
import '../../core/widgets/common.dart';
import '../../data/models/enums.dart';
import '../voice_assistant/voice_controller.dart';
import '../voice_assistant/widgets/mic_button.dart';

/// First launch: "Aap kaunsi bhasha mein baat karengi?" — answer by voice or
/// by tapping a large tile.
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});
  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(voiceControllerProvider.notifier).startSession(askLanguage: true));
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(voiceControllerProvider);
    return Scaffold(
      body: SafeArea(
        child: PhoneFrame(
          child: ListView(padding: const EdgeInsets.all(AppSpace.lg), children: [
            const SizedBox(height: 12),
            const Center(child: BoloWordmark(size: 52)),
            const SizedBox(height: 8),
            Center(child: Text(S(AppLanguage.hi).t('tagline'), style: Theme.of(context).textTheme.bodySmall)),
            const SizedBox(height: 32),
            for (final l in AppLanguage.values)
              Text(S(l).t('languageQuestion'),
                  textAlign: TextAlign.center,
                  style: l == AppLanguage.hi
                      ? Theme.of(context).textTheme.titleLarge
                      : Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 28),
            for (final l in AppLanguage.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _LangTile(lang: l),
              ),
            const SizedBox(height: 12),
            Center(child: MicButton(size: 96, onTap: () => _toggleMic(v))),
            const SizedBox(height: 10),
            Center(child: Text(v.phase == VoicePhase.recording ? S(AppLanguage.hi).t('listening') : 'हिंदी / ಕನ್ನಡ / मराठी — बोलिए',
                style: Theme.of(context).textTheme.bodySmall)),
          ]),
        ),
      ),
    );
  }

  void _toggleMic(VoiceState v) {
    final c = ref.read(voiceControllerProvider.notifier);
    v.phase == VoicePhase.recording ? c.stopListening() : c.startListening();
  }
}

class _LangTile extends ConsumerWidget {
  const _LangTile({required this.lang});
  final AppLanguage lang;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => ref.read(voiceControllerProvider.notifier).chooseLanguage(lang),
          child: Container(
            height: 84,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border, width: 1.5),
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.sage,
                child: Text(lang.nativeName.characters.first,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.primary)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(lang.nativeName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  Text(lang.englishName, style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              const Icon(Icons.arrow_forward_rounded, color: AppColors.primary, size: 28),
            ]),
          ),
        ),
      );
}
