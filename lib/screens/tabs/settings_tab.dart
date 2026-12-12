import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/open_catalog_sheet.dart';

class AppSettingsState {
  final String themeMode; // 'light' | 'dark' | 'system'
  final String fontFamily; // 'Cairo' | 'Amiri' | 'Tajawal'
  final double appFontScale; // الحجم لكل التطبيق
  final double largeTextScale; // حجم الخط الكبير
  final double smallTextScale; // حجم الخط الصغير
  final bool showOrnamentation; // إظهار الزخارف / بدونها

  final TimeOfDay morningAdhkarTime; // زمن ظهور أذكار الصباح
  final TimeOfDay eveningAdhkarTime; // زمن ظهور أذكار المساء

  // محفوظة للتوافق مع الشاشة الأب دون عرضها في SettingsTab
  final TimeOfDay wirdTime;
  final int repeatIntervalMinutes;
  final bool notifSoundEnabled;
  final bool notifVibrationEnabled;
  final bool adhanNotificationEnabled;

  const AppSettingsState({
    this.themeMode = 'dark',
    this.fontFamily = 'Amiri',
    this.appFontScale = 1.0,
    this.largeTextScale = 1.12,
    this.smallTextScale = 0.92,
    this.showOrnamentation = true,
    this.morningAdhkarTime = const TimeOfDay(hour: 6, minute: 0),
    this.eveningAdhkarTime = const TimeOfDay(hour: 16, minute: 30),
    this.wirdTime = const TimeOfDay(hour: 9, minute: 0),
    this.repeatIntervalMinutes = 15,
    this.notifSoundEnabled = true,
    this.notifVibrationEnabled = true,
    this.adhanNotificationEnabled = true,
  });

  AppSettingsState copyWith({
    String? themeMode,
    String? fontFamily,
    double? appFontScale,
    double? largeTextScale,
    double? smallTextScale,
    bool? showOrnamentation,
    TimeOfDay? morningAdhkarTime,
    TimeOfDay? eveningAdhkarTime,
    TimeOfDay? wirdTime,
    int? repeatIntervalMinutes,
    bool? notifSoundEnabled,
    bool? notifVibrationEnabled,
    bool? adhanNotificationEnabled,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      fontFamily: fontFamily ?? this.fontFamily,
      appFontScale: appFontScale ?? this.appFontScale,
      largeTextScale: largeTextScale ?? this.largeTextScale,
      smallTextScale: smallTextScale ?? this.smallTextScale,
      showOrnamentation: showOrnamentation ?? this.showOrnamentation,
      morningAdhkarTime: morningAdhkarTime ?? this.morningAdhkarTime,
      eveningAdhkarTime: eveningAdhkarTime ?? this.eveningAdhkarTime,
      wirdTime: wirdTime ?? this.wirdTime,
      repeatIntervalMinutes: repeatIntervalMinutes ?? this.repeatIntervalMinutes,
      notifSoundEnabled: notifSoundEnabled ?? this.notifSoundEnabled,
      notifVibrationEnabled: notifVibrationEnabled ?? this.notifVibrationEnabled,
      adhanNotificationEnabled:
          adhanNotificationEnabled ?? this.adhanNotificationEnabled,
    );
  }
}

class SettingsTab extends StatefulWidget {
  final AppSettingsState state;
  final ValueChanged<AppSettingsState> onStateChanged;
  final VoidCallback? onOpenDetailedSettings;

  const SettingsTab({
    super.key,
    required this.state,
    required this.onStateChanged,
    this.onOpenDetailedSettings,
  });

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  static const String _prefsKey = 'azkari_settings_tab_state_v1';

  static const List<String> _fonts = [
    'Amiri',
    'Cairo',
    'Tajawal',
    'Almarai',
  ];

  @override
  void initState() {
    super.initState();
    _loadPersisted();
  }

  Future<void> _syncToNotificationService(AppSettingsState st) async {
    try {
      final current = await NotificationService.getSettingsConfig();
      final updated = current.copyWith(
        fontFamily: st.fontFamily,
        appFontScale: st.appFontScale.clamp(0.85, 1.45),
        showOrnaments: st.showOrnamentation,
        soundEnabled: st.notifSoundEnabled,
        vibrationEnabled: st.notifVibrationEnabled,
        morningHour: st.morningAdhkarTime.hour,
        morningMinute: st.morningAdhkarTime.minute,
        eveningHour: st.eveningAdhkarTime.hour,
        eveningMinute: st.eveningAdhkarTime.minute,
      );
      await NotificationService.saveSettingsConfig(updated);
    } catch (_) {}
  }

  Future<void> _loadPersisted() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    final rawSound = prefs.getBool('notifSoundEnabled');
    final rawVibration = prefs.getBool('notifVibrationEnabled');
    if (raw == null || raw.isEmpty) {
      if (rawSound != null || rawVibration != null) {
        final fallbackLoaded = widget.state.copyWith(
          notifSoundEnabled: rawSound ?? widget.state.notifSoundEnabled,
          notifVibrationEnabled:
              rawVibration ?? widget.state.notifVibrationEnabled,
        );
        if (mounted) widget.onStateChanged(fallbackLoaded);
      }
      return;
    }

    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return;

      final loaded = widget.state.copyWith(
        themeMode: (map['themeMode'] as String?) ?? widget.state.themeMode,
        fontFamily: (map['fontFamily'] as String?) ?? widget.state.fontFamily,
        appFontScale: ((map['appFontScale'] as num?) ?? widget.state.appFontScale)
            .toDouble(),
        largeTextScale:
            ((map['largeTextScale'] as num?) ?? widget.state.largeTextScale)
                .toDouble(),
        smallTextScale:
            ((map['smallTextScale'] as num?) ?? widget.state.smallTextScale)
                .toDouble(),
        showOrnamentation: (map['showOrnamentation'] as bool?) ??
            widget.state.showOrnamentation,
        notifSoundEnabled: (map['notifSoundEnabled'] as bool?) ??
            rawSound ??
            widget.state.notifSoundEnabled,
        notifVibrationEnabled: (map['notifVibrationEnabled'] as bool?) ??
            rawVibration ??
            widget.state.notifVibrationEnabled,
        morningAdhkarTime: TimeOfDay(
          hour: (map['morningHour'] as int?) ??
              widget.state.morningAdhkarTime.hour,
          minute: (map['morningMinute'] as int?) ??
              widget.state.morningAdhkarTime.minute,
        ),
        eveningAdhkarTime: TimeOfDay(
          hour: (map['eveningHour'] as int?) ??
              widget.state.eveningAdhkarTime.hour,
          minute: (map['eveningMinute'] as int?) ??
              widget.state.eveningAdhkarTime.minute,
        ),
      );
      if (mounted) widget.onStateChanged(loaded);
      await _syncToNotificationService(loaded);
    } catch (_) {}
  }

  Future<void> _saveState(AppSettingsState next) async {
    widget.onStateChanged(next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifSoundEnabled', next.notifSoundEnabled);
    await prefs.setBool('notifVibrationEnabled', next.notifVibrationEnabled);
    await prefs.setString(
      _prefsKey,
      jsonEncode({
        'themeMode': next.themeMode,
        'fontFamily': next.fontFamily,
        'appFontScale': next.appFontScale,
        'largeTextScale': next.largeTextScale,
        'smallTextScale': next.smallTextScale,
        'showOrnamentation': next.showOrnamentation,
        'notifSoundEnabled': next.notifSoundEnabled,
        'notifVibrationEnabled': next.notifVibrationEnabled,
        'morningHour': next.morningAdhkarTime.hour,
        'morningMinute': next.morningAdhkarTime.minute,
        'eveningHour': next.eveningAdhkarTime.hour,
        'eveningMinute': next.eveningAdhkarTime.minute,
      }),
    );
    await _syncToNotificationService(next);
  }

  Future<void> _pickClock({
    required TimeOfDay initial,
    required ValueChanged<TimeOfDay> onSelected,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      onSelected(picked);
    }
  }

  String _fmt12(TimeOfDay t) {
    final period = t.hour >= 12 ? 'م' : 'ص';
    var h12 = t.hour % 12;
    if (h12 == 0) h12 = 12;
    return '${h12.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $period';
  }

  void _openDetailedPage() {
    if (widget.onOpenDetailedSettings != null) {
      widget.onOpenDetailedSettings!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _DetailedSettingsPage(
          state: widget.state,
          onStateChanged: (next) => _saveState(next),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    final largeSize = 16 * st.appFontScale * st.largeTextScale;
    final smallSize = 11.5 * st.appFontScale * st.smallTextScale;
    final bodySize = 14 * st.appFontScale;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        Card(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: st.showOrnamentation
                ? BorderSide(color: gold.withOpacity(0.55), width: 1.3)
                : BorderSide.none,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (st.showOrnamentation)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '❖ ✦ ❖',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: gold, fontSize: smallSize),
                    ),
                  ),
                Text(
                  'أذكار الصباح والمساء ووقتهما',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: largeSize,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _pickClock(
                          initial: st.morningAdhkarTime,
                          onSelected: (t) =>
                              _saveState(st.copyWith(morningAdhkarTime: t)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: gold.withOpacity(0.10),
                            border: Border.all(
                              color: gold.withOpacity(0.45),
                              width: st.showOrnamentation ? 1.4 : 0.8,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.wb_sunny_rounded, color: gold, size: 28),
                              const SizedBox(height: 6),
                              Text(
                                'أذكار الصباح',
                                style: TextStyle(
                                  fontFamily: st.fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: bodySize,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _fmt12(st.morningAdhkarTime),
                                style: TextStyle(
                                  fontFamily: st.fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: smallSize + 1,
                                  color: gold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _pickClock(
                          initial: st.eveningAdhkarTime,
                          onSelected: (t) =>
                              _saveState(st.copyWith(eveningAdhkarTime: t)),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: primary.withOpacity(0.10),
                            border: Border.all(
                              color: primary.withOpacity(0.45),
                              width: st.showOrnamentation ? 1.4 : 0.8,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.nights_stay_rounded,
                                  color: primary, size: 28),
                              const SizedBox(height: 6),
                              Text(
                                'أذكار المساء',
                                style: TextStyle(
                                  fontFamily: st.fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: bodySize,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _fmt12(st.eveningAdhkarTime),
                                style: TextStyle(
                                  fontFamily: st.fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: smallSize + 1,
                                  color: primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: st.showOrnamentation
                ? BorderSide(color: gold.withOpacity(0.45), width: 1.2)
                : BorderSide.none,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'المظهر والخطوط والأحجام لكل التطبيق',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: largeSize,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text('أبيض',
                          style: TextStyle(fontFamily: st.fontFamily)),
                      selected: st.themeMode == 'light',
                      onSelected: (_) =>
                          _saveState(st.copyWith(themeMode: 'light')),
                    ),
                    ChoiceChip(
                      label: Text('داكن',
                          style: TextStyle(fontFamily: st.fontFamily)),
                      selected: st.themeMode == 'dark',
                      onSelected: (_) =>
                          _saveState(st.copyWith(themeMode: 'dark')),
                    ),
                    ChoiceChip(
                      label: Text('تلقائي',
                          style: TextStyle(fontFamily: st.fontFamily)),
                      selected: st.themeMode == 'system',
                      onSelected: (_) =>
                          _saveState(st.copyWith(themeMode: 'system')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value:
                      _fonts.contains(st.fontFamily) ? st.fontFamily : 'Amiri',
                  decoration: InputDecoration(
                    labelText: 'خط التطبيق بالكامل',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  items: _fonts
                      .map(
                        (f) => DropdownMenuItem<String>(
                          value: f,
                          child: Text(
                            f,
                            style: AppTheme.resolveFontStyle(
                              f,
                              fontSize: bodySize,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) _saveState(st.copyWith(fontFamily: v));
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'حجم التطبيق العام: ${(st.appFontScale * 100).round()}%',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: bodySize,
                    color: textColor,
                  ),
                ),
                Slider(
                  activeColor: primary,
                  value: st.appFontScale.clamp(0.8, 1.45),
                  min: 0.8,
                  max: 1.45,
                  onChanged: (v) => _saveState(st.copyWith(appFontScale: v)),
                ),
                Text(
                  'حجم الخط الكبير: ${(st.largeTextScale * 100).round()}%',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: largeSize,
                    color: gold,
                  ),
                ),
                Slider(
                  activeColor: gold,
                  value: st.largeTextScale.clamp(0.9, 1.5),
                  min: 0.9,
                  max: 1.5,
                  onChanged: (v) => _saveState(st.copyWith(largeTextScale: v)),
                ),
                Text(
                  'حجم الخط الصغير: ${(st.smallTextScale * 100).round()}%',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontSize: smallSize,
                    color: subColor,
                  ),
                ),
                Slider(
                  activeColor: primary,
                  value: st.smallTextScale.clamp(0.75, 1.25),
                  min: 0.75,
                  max: 1.25,
                  onChanged: (v) => _saveState(st.copyWith(smallTextScale: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: gold,
                  title: Text(
                    st.showOrnamentation
                        ? 'إظهار الزخارف (مفعّل)'
                        : 'بدون زخارف',
                    style: TextStyle(
                      fontFamily: st.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: bodySize,
                      color: textColor,
                    ),
                  ),
                  value: st.showOrnamentation,
                  onChanged: (v) =>
                      _saveState(st.copyWith(showOrnamentation: v)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.tune_rounded, color: gold),
                title: Text(
                  'الإعدادات التفصيلية',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: bodySize,
                  ),
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: _openDetailedPage,
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.cloud_sync_rounded, color: gold),
                title: Text(
                  'إدارة المحتوى المفتوح (بدون إعادة بناء)',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: bodySize,
                  ),
                ),
                subtitle: Text(
                  'إضافة أقسام وقراء بالنت وتحديث عن بعد',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontSize: smallSize,
                    color: subColor,
                  ),
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => showOpenCatalogManagerSheet(
                  context,
                  fontFamily: st.fontFamily,
                  fontScale: st.appFontScale,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.share_rounded, color: primary),
                title: Text(
                  'شارك التطبيق',
                  style: TextStyle(
                    fontFamily: st.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: bodySize,
                  ),
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => Share.share(
                  'تطبيق أذكاري — للأذكار اليومية، المسبحة، القبلة، والإشعارات.',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailedSettingsPage extends StatefulWidget {
  final AppSettingsState state;
  final ValueChanged<AppSettingsState> onStateChanged;

  const _DetailedSettingsPage({
    required this.state,
    required this.onStateChanged,
  });

  @override
  State<_DetailedSettingsPage> createState() => _DetailedSettingsPageState();
}

class _DetailedSettingsPageState extends State<_DetailedSettingsPage> {
  late AppSettingsState _st;

  @override
  void initState() {
    super.initState();
    _st = widget.state;
  }

  void _change(AppSettingsState next) {
    setState(() => _st = next);
    widget.onStateChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('الإعدادات التفصيلية'),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            Card(
              color: cardColor,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'وضع التطبيق',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('داكن'),
                          selected: _st.themeMode == 'dark',
                          onSelected: (_) =>
                              _change(_st.copyWith(themeMode: 'dark')),
                        ),
                        ChoiceChip(
                          label: const Text('أبيض'),
                          selected: _st.themeMode == 'light',
                          onSelected: (_) =>
                              _change(_st.copyWith(themeMode: 'light')),
                        ),
                        ChoiceChip(
                          label: const Text('تابع للنظام'),
                          selected: _st.themeMode == 'system',
                          onSelected: (_) =>
                              _change(_st.copyWith(themeMode: 'system')),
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
                      'تفعيل الصوت',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    value: _st.notifSoundEnabled,
                    onChanged: (v) =>
                        _change(_st.copyWith(notifSoundEnabled: v)),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    activeColor: primary,
                    title: Text(
                      'تفعيل الاهتزاز',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    value: _st.notifVibrationEnabled,
                    onChanged: (v) =>
                        _change(_st.copyWith(notifVibrationEnabled: v)),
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
