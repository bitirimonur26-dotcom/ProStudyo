import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../services/profile_sync_service.dart';
import '../theme/design_tokens.dart';
import 'lounge_screen.dart';
import 'profile_sync_screen.dart';

class HomeScreen extends StatelessWidget {
  final ThemeController themeController;
  final ProAudioService audioService;
  final ProfileSyncService syncService;

  const HomeScreen({
    super.key,
    required this.themeController,
    required this.audioService,
    required this.syncService,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([themeController, audioService]),
      builder: (context, _) {
        final t = themeController.tokens;
        return Scaffold(
          backgroundColor: t.bg,
          appBar: AppBar(
            backgroundColor: t.surface,
            foregroundColor: t.textPrimary,
            title: const Text('ProStüdyo', style: TextStyle(fontWeight: FontWeight.w900)),
            actions: [
              PopupMenuButton<ProThemePreset>(
                icon: Icon(Icons.palette_outlined, color: t.studio),
                onSelected: themeController.setPreset,
                itemBuilder: (_) => ProThemePreset.values
                    .map((p) => PopupMenuItem(value: p, child: Text(p.label)))
                    .toList(),
              ),
              IconButton(
                icon: Icon(Icons.sync, color: t.cyan),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProfileSyncScreen(
                      themeController: themeController,
                      audioService: audioService,
                      syncService: syncService,
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(Icons.add_circle_outline, color: t.accent),
                onPressed: audioService.pickAndImportAudio,
              ),
            ],
          ),
          body: audioService.songs.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.library_music, size: 54, color: t.cyan),
                      const SizedBox(height: 12),
                      Text('Müzik dosyalarını ekle ve dinlemeye başla', style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                        onPressed: audioService.pickAndImportAudio,
                        icon: const Icon(Icons.folder_open),
                        label: const Text('Şarkı Ekle'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: audioService.songs.length,
                  itemBuilder: (_, i) {
                    final s = audioService.songs[i];
                    final isCurrent = audioService.currentSong?.path == s.path;
                    return Card(
                      color: t.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(color: isCurrent ? t.accent : t.border),
                      ),
                      child: ListTile(
                        title: Text(s.title, style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold)),
                        subtitle: Text(s.artist, style: TextStyle(color: t.textSecondary)),
                        trailing: IconButton(
                          icon: Icon(
                            audioService.favorites.contains(s.fileName) ? Icons.favorite : Icons.favorite_border,
                            color: t.accent,
                          ),
                          onPressed: () => audioService.toggleFavorite(s.fileName),
                        ),
                        onTap: () => audioService.playTrack(s),
                      ),
                    );
                  },
                ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: t.surface, border: Border(top: BorderSide(color: t.border))),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    audioService.currentSong?.title ?? 'Hazır · Saf Stüdyo Sesi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: Icon(audioService.isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled, color: t.accent, size: 34),
                  onPressed: audioService.togglePlayPause,
                ),
                const SizedBox(width: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: t.cyan, foregroundColor: Colors.black),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LoungeScreen(themeController: themeController, audioService: audioService),
                    ),
                  ),
                  icon: const Icon(Icons.speed, size: 18),
                  label: const Text('Lounge VU'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
