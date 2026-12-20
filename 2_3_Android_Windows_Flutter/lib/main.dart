import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/audio_service.dart';
import 'services/profile_sync_service.dart';
import 'theme/design_tokens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = ThemeController();
  await themeController.load();
  final audioService = ProAudioService();
  final syncService = ProfileSyncService();
  await syncService.loadCredentials();

  runApp(ProStudyoApp(
    themeController: themeController,
    audioService: audioService,
    syncService: syncService,
  ));
}

class ProStudyoApp extends StatelessWidget {
  final ThemeController themeController;
  final ProAudioService audioService;
  final ProfileSyncService syncService;

  const ProStudyoApp({
    super.key,
    required this.themeController,
    required this.audioService,
    required this.syncService,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        final t = themeController.tokens;
        return MaterialApp(
          title: 'ProStüdyo',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            brightness: t.isDark ? Brightness.dark : Brightness.light,
            scaffoldBackgroundColor: t.bg,
            colorScheme: ColorScheme.fromSeed(
              seedColor: t.accent,
              brightness: t.isDark ? Brightness.dark : Brightness.light,
            ),
            useMaterial3: true,
          ),
          home: HomeScreen(
            themeController: themeController,
            audioService: audioService,
            syncService: syncService,
          ),
        );
      },
    );
  }
}
