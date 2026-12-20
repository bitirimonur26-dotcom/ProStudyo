import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../services/profile_sync_service.dart';
import '../theme/design_tokens.dart';

class ProfileSyncScreen extends StatefulWidget {
  final ThemeController themeController;
  final ProAudioService audioService;
  final ProfileSyncService syncService;

  const ProfileSyncScreen({
    super.key,
    required this.themeController,
    required this.audioService,
    required this.syncService,
  });

  @override
  State<ProfileSyncScreen> createState() => _ProfileSyncScreenState();
}

class _ProfileSyncScreenState extends State<ProfileSyncScreen> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.syncService.supabaseUrl);
    _keyCtrl = TextEditingController(text: widget.syncService.supabaseAnonKey);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.themeController, widget.syncService]),
      builder: (context, _) {
        final t = widget.themeController.tokens;
        final sync = widget.syncService;
        return Scaffold(
          backgroundColor: t.bg,
          appBar: AppBar(
            backgroundColor: t.surface,
            foregroundColor: t.textPrimary,
            title: const Text('Ortak Profil & Senkronizasyon'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: t.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('1. Çevrimdışı Profil (.prostudyo)', style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                              onPressed: () => sync.exportOfflineFile(widget.themeController, widget.audioService),
                              child: const Text('Dışa Aktar'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => sync.importOfflineFile(widget.themeController, widget.audioService),
                              child: const Text('Profil Yükle'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                color: t.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('2. Canlı Bulut Profili (Supabase)', style: TextStyle(color: t.textPrimary, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      TextField(controller: _urlCtrl, decoration: const InputDecoration(labelText: 'https://PROJE.supabase.co'), onChanged: (_) => sync.saveConfig(_urlCtrl.text, _keyCtrl.text)),
                      TextField(controller: _keyCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Supabase Anon Key'), onChanged: (_) => sync.saveConfig(_urlCtrl.text, _keyCtrl.text)),
                      const SizedBox(height: 10),
                      if (sync.isSignedIn) ...[
                        Text('Bağlı: ${sync.signedInEmail}', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: t.cyan, foregroundColor: Colors.black),
                                onPressed: sync.isBusy ? null : () => sync.pushToSupabase(widget.themeController, widget.audioService),
                                child: const Text('Buluta Yükle'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: t.studio, foregroundColor: Colors.black),
                                onPressed: sync.isBusy ? null : () => sync.pullFromSupabase(widget.themeController, widget.audioService),
                                child: const Text('Buluttan Çek'),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        TextField(controller: _emailCtrl, decoration: const InputDecoration(labelText: 'E-posta')),
                        TextField(controller: _passCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Şifre')),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(backgroundColor: t.accent, foregroundColor: Colors.white),
                                onPressed: sync.isBusy ? null : () => sync.signInOrSignUp(_emailCtrl.text, _passCtrl.text, isSignUp: false),
                                child: const Text('Giriş Yap'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: sync.isBusy ? null : () => sync.signInOrSignUp(_emailCtrl.text, _passCtrl.text, isSignUp: true),
                                child: const Text('Kayıt Ol'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (sync.statusMessage.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(sync.statusMessage, style: TextStyle(color: t.cyan, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        );
      },
    );
  }
}
