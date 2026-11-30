import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../voice_controller.dart';

/// The single most important control: one large circular microphone.
/// Idle → tap to record; Recording → pulsing, tap to stop; Processing →
/// spinner. The pulse follows the live input level when the engine reports it.
class MicButton extends ConsumerStatefulWidget {
  const MicButton({super.key, this.size = 148, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  ConsumerState<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends ConsumerState<MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  StreamSubscription<double>? _levelSub;
  double _level = 0;

  @override
  void dispose() {
    _pulse.dispose();
    _levelSub?.cancel();
    super.dispose();
  }

  void _syncAnimation(VoicePhase phase, String engineId) {
    if (phase == VoicePhase.recording) {
      if (!_pulse.isAnimating) _pulse.repeat();
      if (_levelSub == null) {
        final e = ref.read(speechEnginesProvider);
        final stream = switch (engineId) {
          'wispr_flow' => e.wispr.levels,
          'whisper' => e.whisper.levels,
          'device' => e.device.levels,
          _ => const Stream<double>.empty(),
        };
        _levelSub = stream.listen((l) => setState(() => _level = l));
      }
    } else {
      if (_pulse.isAnimating) _pulse.stop();
      _levelSub?.cancel();
      _levelSub = null;
      _level = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = ref.watch(voiceControllerProvider);
    _syncAnimation(v.phase, v.engineId);
    final recording = v.phase == VoicePhase.recording;
    final processing = v.phase == VoicePhase.processing;
    final size = widget.size;
    return Semantics(
      button: true,
      label: recording ? 'Stop recording' : 'Start recording',
      child: GestureDetector(
        onTap: processing ? null : widget.onTap,
        child: SizedBox(
          width: size * 1.45,
          height: size * 1.45,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final t = _pulse.value;
              return Stack(alignment: Alignment.center, children: [
                if (recording) ...[
                  _ring(size * (1.0 + 0.42 * t + 0.12 * _level), 0.28 * (1 - t)),
                  _ring(size * (1.0 + 0.42 * ((t + 0.5) % 1) + 0.12 * _level), 0.28 * (1 - (t + 0.5) % 1)),
                ] else
                  _ring(size * 1.16, 0.10),
                child!,
              ]);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: recording ? AppColors.danger : AppColors.primary,
                boxShadow: [
                  BoxShadow(
                    color: (recording ? AppColors.danger : AppColors.primary).withValues(alpha: 0.30),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: processing
                  ? Padding(
                      padding: EdgeInsets.all(size * 0.3),
                      child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 4),
                    )
                  : Icon(recording ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: size * 0.46),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ring(double d, double alpha) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.primary.withValues(alpha: alpha.clamp(0.0, 1.0)),
        ),
      );
}

/// mm:ss timer shown while recording.
class RecordingTimer extends StatefulWidget {
  const RecordingTimer({super.key, required this.startedAt});
  final DateTime startedAt;
  @override
  State<RecordingTimer> createState() => _RecordingTimerState();
}

class _RecordingTimerState extends State<RecordingTimer> {
  late final Timer _t = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = DateTime.now().difference(widget.startedAt);
    final mm = d.inMinutes.toString().padLeft(2, '0');
    final ss = (d.inSeconds % 60).toString().padLeft(2, '0');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 10, height: 10, decoration: const BoxDecoration(color: AppColors.danger, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text('$mm:$ss',
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
      Text('  / 01:30', style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}
