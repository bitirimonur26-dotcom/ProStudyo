import 'dart:math';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/audio_service.dart';
import '../theme/design_tokens.dart';
import '../widgets/analog_vu_meter.dart';

class LoungeScreen extends StatefulWidget {
  final ThemeController themeController;
  final ProAudioService audioService;

  const LoungeScreen({super.key, required this.themeController, required this.audioService});

  @override
  State<LoungeScreen> createState() => _LoungeScreenState();
}

class _LoungeScreenState extends State<LoungeScreen> with SingleTickerProviderStateMixin {
  bool _fullScreen = false;
  bool _nightDim = false;
  late final AnimationController _vinylController;

  @override
  void initState() {
    super.initState();
    _vinylController = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
    widget.audioService.setVUMonitoring(true);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    widget.audioService.setVUMonitoring(false);
    _vinylController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.themeController, widget.audioService]),
      builder: (context, _) {
        final t = widget.themeController.tokens;
        final audio = widget.audioService;
        if (audio.isPlaying && !_vinylController.isAnimating) {
          _vinylController.repeat();
        } else if (!audio.isPlaying && _vinylController.isAnimating) {
          _vinylController.stop();
        }

        final isLandscape = MediaQuery.of(context).size.width > MediaQuery.of(context).size.height;
        final rem = audio.duration - audio.position;

        return Scaffold(
          backgroundColor: t.bg,
          body: Stack(
            children: [
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (!_fullScreen)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('LOUNGE MODU', style: TextStyle(color: t.studio, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
                            Row(
                              children: [
                                IconButton(
                                  icon: Icon(_nightDim ? Icons.nights_stay : Icons.wb_sunny_outlined, color: t.studio),
                                  onPressed: () => setState(() => _nightDim = !_nightDim),
                                ),
                                IconButton(
                                  icon: Icon(Icons.close, color: t.textPrimary),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                              ],
                            ),
                          ],
                        ),
                      Expanded(
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: isLandscape ? 820 : 520),
                            child: Container(
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: t.cyan.withOpacity(0.55), width: 1.5),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      RotationTransition(
                                        turns: _vinylController,
                                        child: Container(
                                          width: 68,
                                          height: 68,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.black,
                                            border: Border.all(color: t.accent, width: 3),
                                          ),
                                          child: Center(
                                            child: Container(
                                              width: 20,
                                              height: 20,
                                              decoration: BoxDecoration(shape: BoxShape.circle, color: t.accent),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              (audio.currentSong?.title ?? 'PARÇA SEÇİLMEDİ').toUpperCase(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(color: t.textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${audio.currentSong?.artist ?? 'ProStüdyo'} · Hi-Res · STUDIO',
                                              style: TextStyle(color: t.textSecondary, fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(_fullScreen ? Icons.close_fullscreen : Icons.open_in_full, color: t.cyan),
                                        onPressed: () => setState(() => _fullScreen = !_fullScreen),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  SizedBox(
                                    height: _fullScreen ? (isLandscape ? 170 : 185) : 130,
                                    child: Row(
                                      children: [
                                        Expanded(child: AnalogVUMeterWidget(channel: 'L', dbValue: audio.vuLeftDB, accent: t.studio, isDark: t.isDark)),
                                        const SizedBox(width: 12),
                                        Expanded(child: AnalogVUMeterWidget(channel: 'R', dbValue: audio.vuRightDB, accent: t.cyan, isDark: t.isDark)),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Slider(
                                    value: audio.position.inMilliseconds.toDouble().clamp(0, max(1, audio.duration.inMilliseconds).toDouble()),
                                    max: max(1, audio.duration.inMilliseconds).toDouble(),
                                    activeColor: t.accent,
                                    onChanged: (v) => audio.seek(Duration(milliseconds: v.toInt())),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(ProAudioService.formatDuration(audio.position), style: TextStyle(color: t.textSecondary, fontSize: 11)),
                                      Text('-${ProAudioService.formatDuration(rem.isNegative ? Duration.zero : rem)}', style: TextStyle(color: t.textSecondary, fontSize: 11)),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!_fullScreen) ...[
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ActionChip(
                              label: Text(audio.sleepMinutesRemaining == null ? 'Uyku' : 'Uyku ${audio.sleepMinutesRemaining}dk'),
                              onPressed: audio.cycleSleepTimer,
                            ),
                            const SizedBox(width: 8),
                            ActionChip(
                              label: const Text('Saf Ses'),
                              onPressed: audio.enablePureStudioAudio,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(icon: Icon(Icons.skip_previous, color: t.textPrimary, size: 32), onPressed: audio.previousTrack),
                            const SizedBox(width: 16),
                            FloatingActionButton(
                              backgroundColor: t.accent,
                              onPressed: audio.togglePlayPause,
                              child: Icon(audio.isPlaying ? Icons.pause : Icons.play_arrow, color: Colors.white, size: 30),
                            ),
                            const SizedBox(width: 16),
                            IconButton(icon: Icon(Icons.skip_next, color: t.textPrimary, size: 32), onPressed: audio.nextTrack),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_nightDim)
                IgnorePointer(
                  child: Container(color: Colors.black.withOpacity(0.45)),
                ),
            ],
          ),
        );
      },
    );
  }
}
