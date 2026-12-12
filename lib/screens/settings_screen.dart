import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const String _prefsKey = 'azkari_user_prefs_v2';
  static const String _tabPrefsKey = 'azkari_settings_tab_state_v1';

  bool _loading = true;

  String _themeMode = 'system';
  String _fontFamily = 'Cairo';
  bool _soundEnabled = false;
  bool _vibrationEnabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw);
        if (map is Map<String, dynamic>) {
          _themeMode = (map['themeMode'] as String?) ?? 'system';
        }
      } catch (_) {}
    }

    final tabRaw = prefs.getString(_tabPrefsKey);
    if (tabRaw != null && tabRaw.isNotEmpty) {
      try {
        final map = jsonDecode(tabRaw);
        if (map is Map<String, dynamic>) {
          _themeMode = (map['themeMode'] as String?) ?? _themeMode;
          _fontFamily = (map['fontFamily'] as String?) ?? _fontFamily;
        }
      } catch (_) {}
    }

    _soundEnabled = prefs.getBool('notifSoundEnabled') ?? false;
    _vibrationEnabled = prefs.getBool('notifVibrationEnabled') ?? false;

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _savePrefs() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> payload = {};

    final existingRaw = prefs.getString(_prefsKey);
    if (existingRaw != null && existingRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(existingRaw);
        if (decoded is Map<String, dynamic>) {
          payload = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {}
    }

    payload['themeMode'] = _themeMode;
    payload['soundEnabled'] = _soundEnabled;
    payload['vibrationEnabled'] = _vibrationEnabled;

    await prefs.setString(_prefsKey, jsonEncode(payload));
    await prefs.setBool('notifSoundEnabled', _soundEnabled);
    await prefs.setBool('notifVibrationEnabled', _vibrationEnabled);

    final tabRaw = prefs.getString(_tabPrefsKey);
    if (tabRaw != null && tabRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(tabRaw);
        if (decoded is Map<String, dynamic>) {
          decoded['themeMode'] = _themeMode;
          decoded['notifSoundEnabled'] = _soundEnabled;
          decoded['notifVibrationEnabled'] = _vibrationEnabled;
          await prefs.setString(_tabPrefsKey, jsonEncode(decoded));
        }
      } catch (_) {}
    }

    try {
      final current = await NotificationService.getSettingsConfig();
      await NotificationService.saveSettingsConfig(
        current.copyWith(
          soundEnabled: _soundEnabled,
          vibrationEnabled: _vibrationEnabled,
        ),
      );
    } catch (_) {}
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _themeMode = 'system';
      _soundEnabled = false;
      _vibrationEnabled = false;
    });
    await _savePrefs();
  }

  TextStyle _font(
    double size, {
    FontWeight weight = FontWeight.normal,
    Color? color,
  }) {
    return AppTheme.resolveFontStyle(
      _fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color primary =
        isDark ? AppColors.darkPrimary : AppColors.primaryEmerald;
    final Color gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final Color cardColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final Color textColor = isDark ? AppColors.darkText : AppColors.lightText;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'الإعدادات التفصيلية',
            style: _font(17, weight: FontWeight.bold, color: Colors.white),
          ),
          actions: [
            IconButton(
              tooltip: 'استعادة الإعدادات الافتراضية',
              icon: const Icon(Icons.restore),
              onPressed: _resetDefaults,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              color: cardColor,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_outlined, color: primary),
                        const SizedBox(width: 8),
                        Text(
                          'وضع التطبيق',
                          style: _font(
                            15.5,
                            weight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text('تلقائي مع النظام', style: _font(13)),
                          selected: _themeMode == 'system',
                          onSelected: (_) async {
                            setState(() => _themeMode = 'system');
                            await _savePrefs();
                          },
                        ),
                        ChoiceChip(
                          label: Text('أبيض (نهاري)', style: _font(13)),
                          selected: _themeMode == 'light',
                          onSelected: (_) async {
                            setState(() => _themeMode = 'light');
                            await _savePrefs();
                          },
                        ),
                        ChoiceChip(
                          label: Text('داكن', style: _font(13)),
                          selected: _themeMode == 'dark',
                          onSelected: (_) async {
                            setState(() => _themeMode = 'dark');
                            await _savePrefs();
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              color: cardColor,
              child: Column(
                children: [
                  SwitchListTile(
                    activeColor: gold,
                    title: Text(
                      'تفعيل صوت الإشعارات',
                      style: _font(14, weight: FontWeight.bold, color: textColor),
                    ),
                    value: _soundEnabled,
                    onChanged: (v) async {
                      setState(() => _soundEnabled = v);
                      await _savePrefs();
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeColor: primary,
                    title: Text(
                      'تفعيل الاهتزاز للإشعارات',
                      style: _font(14, weight: FontWeight.bold, color: textColor),
                    ),
                    value: _vibrationEnabled,
                    onChanged: (v) async {
                      setState(() => _vibrationEnabled = v);
                      await _savePrefs();
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
