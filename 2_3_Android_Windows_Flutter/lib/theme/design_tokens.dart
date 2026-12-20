import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ProThemePreset {
  obsidian('Mat Obsidyen', true),
  cream('Sıcak Krem', false),
  minimal('Saf Minimal', false),
  midnight('Gece Mavisi', true);

  final String label;
  final bool isDark;
  const ProThemePreset(this.label, this.isDark);

  static ProThemePreset fromRaw(String raw) {
    return ProThemePreset.values.firstWhere(
      (e) => e.label == raw,
      orElse: () => ProThemePreset.obsidian,
    );
  }
}

class ProDesignTokens {
  final ProThemePreset preset;
  const ProDesignTokens(this.preset);

  bool get isDark => preset.isDark;

  Color get bg => switch (preset) {
        ProThemePreset.obsidian => const Color(0xFF0E1015),
        ProThemePreset.cream => const Color(0xFFF6F3EC),
        ProThemePreset.minimal => const Color(0xFFF3F4F7),
        ProThemePreset.midnight => const Color(0xFF0B1220),
      };

  Color get surface => switch (preset) {
        ProThemePreset.obsidian => const Color(0xFF181B23),
        ProThemePreset.cream => Colors.white,
        ProThemePreset.minimal => Colors.white,
        ProThemePreset.midnight => const Color(0xFF131D31),
      };

  Color get elevated => switch (preset) {
        ProThemePreset.obsidian => const Color(0xFF232734),
        ProThemePreset.cream => const Color(0xFFEDE7DB),
        ProThemePreset.minimal => const Color(0xFFEAEDF2),
        ProThemePreset.midnight => const Color(0xFF1C2A45),
      };

  Color get accent => switch (preset) {
        ProThemePreset.obsidian => const Color(0xFFF55C73),
        ProThemePreset.cream => const Color(0xFFE04F66),
        ProThemePreset.minimal => const Color(0xFFF55C73),
        ProThemePreset.midnight => const Color(0xFF38BDF8),
      };

  Color get studio => switch (preset) {
        ProThemePreset.obsidian => const Color(0xFFFAAE3D),
        ProThemePreset.cream => const Color(0xFFD98A16),
        ProThemePreset.minimal => const Color(0xFFF59E0B),
        ProThemePreset.midnight => const Color(0xFFFBBF24),
      };

  Color get cyan => isDark ? const Color(0xFF38CCEB) : const Color(0xFF0284C7);
  Color get textPrimary => isDark ? const Color(0xFFF8FAFC) : const Color(0xFF14161D);
  Color get textSecondary => isDark ? const Color(0xFF94A3B8) : const Color(0xFF646975);
  Color get border => isDark ? Colors.white.withOpacity(0.10) : Colors.black.withOpacity(0.08);
}

class ThemeController extends ChangeNotifier {
  ProThemePreset _preset = ProThemePreset.obsidian;
  ProThemePreset get preset => _preset;
  ProDesignTokens get tokens => ProDesignTokens(_preset);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('prostudyo_theme_preset');
    if (raw != null) {
      _preset = ProThemePreset.fromRaw(raw);
      notifyListeners();
    }
  }

  Future<void> setPreset(ProThemePreset next) async {
    _preset = next;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prostudyo_theme_preset', next.label);
  }
}
