import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../theme/design_tokens.dart';
import 'audio_service.dart';

class ProfileSyncService extends ChangeNotifier {
  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  String supabaseUrl = '';
  String supabaseAnonKey = '';
  String signedInEmail = '';
  String _accessToken = '';
  String _userId = '';
  String statusMessage = '';
  bool isBusy = false;

  bool get isSignedIn => _accessToken.isNotEmpty && _userId.isNotEmpty;
  bool get isConfigured => supabaseUrl.startsWith('https://') && supabaseAnonKey.length >= 20;

  Future<void> loadCredentials() async {
    supabaseUrl = await _secure.read(key: 'supabase_url') ?? '';
    supabaseAnonKey = await _secure.read(key: 'supabase_anon_key') ?? '';
    signedInEmail = await _secure.read(key: 'supabase_email') ?? '';
    _accessToken = await _secure.read(key: 'supabase_access_token') ?? '';
    _userId = await _secure.read(key: 'supabase_user_id') ?? '';
    notifyListeners();
  }

  Future<void> saveConfig(String url, String key) async {
    supabaseUrl = url.trim();
    supabaseAnonKey = key.trim();
    await _secure.write(key: 'supabase_url', value: supabaseUrl);
    await _secure.write(key: 'supabase_anon_key', value: supabaseAnonKey);
    notifyListeners();
  }

  Map<String, dynamic> buildSnapshot(ThemeController theme, ProAudioService audio) {
    return {
      'schemaVersion': 1,
      'updatedAtISO': DateTime.now().toUtc().toIso8601String(),
      'devicePlatform': Platform.isWindows ? 'windows-11' : 'android-8plus',
      'themePresetRaw': theme.preset.label,
      'fontChoiceRaw': 'Inter',
      'liquidAquaEnabled': true,
      'eqEnabled': !audio.pureStudioAudio,
      'eq10BandGains': List<double>.filled(10, 0.0),
      'favoriteFileNames': audio.favorites.toList()..sort(),
      'playlists': <Map<String, dynamic>>[],
      'studioNotes': <Map<String, dynamic>>[],
    };
  }

  Future<void> applySnapshot(Map<String, dynamic> snap, ThemeController theme, ProAudioService audio) async {
    final presetRaw = snap['themePresetRaw'] as String?;
    if (presetRaw != null) {
      await theme.setPreset(ProThemePreset.fromRaw(presetRaw));
    }
    final favs = (snap['favoriteFileNames'] as List?)?.cast<String>() ?? [];
    for (final f in favs) {
      audio.favorites.add(f);
    }
    notifyListeners();
  }

  Future<String?> exportOfflineFile(ThemeController theme, ProAudioService audio) async {
    final snap = buildSnapshot(theme, audio);
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/ProStudyo_Profil.prostudyo');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(snap));
    statusMessage = 'Çevrimdışı profil kaydedildi: ${file.path}';
    notifyListeners();
    return file.path;
  }

  Future<void> importOfflineFile(ThemeController theme, ProAudioService audio) async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    if (picked == null || picked.files.single.path == null) return;
    try {
      final raw = await File(picked.files.single.path!).readAsString();
      final map = jsonDecode(raw) as Map<String, dynamic>;
      await applySnapshot(map, theme, audio);
      statusMessage = 'Çevrimdışı .prostudyo profili yüklendi (${map['devicePlatform']}).';
    } catch (e) {
      statusMessage = 'Geçersiz .prostudyo dosyası: $e';
    }
    notifyListeners();
  }

  Future<void> signInOrSignUp(String email, String password, {required bool isSignUp}) async {
    if (!isConfigured) {
      statusMessage = 'Önce geçerli HTTPS Supabase URL ve Anon Key gir.';
      notifyListeners();
      return;
    }
    isBusy = true;
    notifyListeners();
    try {
      final base = supabaseUrl.endsWith('/') ? supabaseUrl.substring(0, supabaseUrl.length - 1) : supabaseUrl;
      final endpoint = isSignUp ? '$base/auth/v1/signup' : '$base/auth/v1/token?grant_type=password';
      final resp = await http.post(
        Uri.parse(endpoint),
        headers: {'Content-Type': 'application/json', 'apikey': supabaseAnonKey},
        body: jsonEncode({'email': email.trim(), 'password': password}),
      );
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final obj = jsonDecode(resp.body) as Map<String, dynamic>;
        final token = obj['access_token'] as String? ?? '';
        final uid = (obj['user'] as Map<String, dynamic>?)?['id'] as String? ?? '';
        if (token.isNotEmpty && uid.isNotEmpty) {
          _accessToken = token;
          _userId = uid;
          signedInEmail = email.trim();
          await _secure.write(key: 'supabase_access_token', value: token);
          await _secure.write(key: 'supabase_user_id', value: uid);
          await _secure.write(key: 'supabase_email', value: signedInEmail);
          statusMessage = 'Supabase oturumu açıldı: $signedInEmail';
        } else {
          statusMessage = 'Kayıt alındı. E-posta onayından sonra giriş yap.';
        }
      } else {
        statusMessage = 'Giriş/Kayıt hatası (HTTP ${resp.statusCode}).';
      }
    } catch (e) {
      statusMessage = 'Bağlantı hatası: $e';
    }
    isBusy = false;
    notifyListeners();
  }

  Future<void> pushToSupabase(ThemeController theme, ProAudioService audio) async {
    if (!isConfigured || !isSignedIn) return;
    isBusy = true;
    notifyListeners();
    try {
      final base = supabaseUrl.endsWith('/') ? supabaseUrl.substring(0, supabaseUrl.length - 1) : supabaseUrl;
      final snap = buildSnapshot(theme, audio);
      final resp = await http.post(
        Uri.parse('$base/rest/v1/prostudyo_profiles?on_conflict=user_id'),
        headers: {
          'Content-Type': 'application/json',
          'apikey': supabaseAnonKey,
          'Authorization': 'Bearer $_accessToken',
          'Prefer': 'resolution=merge-duplicates,return=minimal',
        },
        body: jsonEncode({'user_id': _userId, 'profile_json': snap, 'updated_at': snap['updatedAtISO']}),
      );
      statusMessage = (resp.statusCode >= 200 && resp.statusCode < 300)
          ? 'Profil buluta kaydedildi (Apple / Android / Windows hazır).'
          : 'Bulut yükleme hatası (HTTP ${resp.statusCode}).';
    } catch (e) {
      statusMessage = 'Ağ hatası: $e';
    }
    isBusy = false;
    notifyListeners();
  }

  Future<void> pullFromSupabase(ThemeController theme, ProAudioService audio) async {
    if (!isConfigured || !isSignedIn) return;
    isBusy = true;
    notifyListeners();
    try {
      final base = supabaseUrl.endsWith('/') ? supabaseUrl.substring(0, supabaseUrl.length - 1) : supabaseUrl;
      final resp = await http.get(
        Uri.parse('$base/rest/v1/prostudyo_profiles?user_id=eq.$_userId&select=profile_json'),
        headers: {'apikey': supabaseAnonKey, 'Authorization': 'Bearer $_accessToken'},
      );
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final list = jsonDecode(resp.body) as List;
        if (list.isNotEmpty) {
          final snap = list.first['profile_json'] as Map<String, dynamic>;
          await applySnapshot(snap, theme, audio);
          statusMessage = 'Bulut profili çekildi (${snap['devicePlatform']}).';
        } else {
          statusMessage = 'Bulutta kayıtlı profil bulunamadı.';
        }
      } else {
        statusMessage = 'Bulut okuma hatası (HTTP ${resp.statusCode}).';
      }
    } catch (e) {
      statusMessage = 'Ağ hatası: $e';
    }
    isBusy = false;
    notifyListeners();
  }
}
