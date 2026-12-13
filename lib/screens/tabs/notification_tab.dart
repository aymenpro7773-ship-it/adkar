import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/adhkar/wird_items.dart';
import '../../services/adhan_service.dart';
import '../../services/azkari_hub_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';

class NotificationConfigState {
  final bool notifEnabled;
  final int intervalMinutes; // من 5 دقائق ومضاعفاتها
  final int shapeIndex; // 0..4 (دائري، أسطواني، مربع مزخرف، دائرة تفاعلية، نازل بخيط)
  final String placement; // أعلى الشاشة | وسط الشاشة | أسفل الشاشة
  final String sideAlignment; // يمين | وسط | يسار
  final String colorName; // ذهبي | زمردي | فيروزي | كحلي
  final String iconShapeName; // هلال | نجمة | مسبحة | جرس | مسجد
  final String alertFontFamily; // Amiri | Cairo | Tajawal | Almarai | Readex Pro | Noto Naskh Arabic
  final double notifSizeScale; // 0.55 .. 1.0
  final bool notifDecoration; // زخرفة الإشعار
  final int borderLineStyle; // 0 مفرد | 1 خط مزدوج | 2 خط بارز
  final bool progressiveHighlightEnabled; // التلوين التدريجي الجمالي للنص
  final int highlightColorValue; // 0 تلقائي أو لون محدد
  final int highlightSpeedMs; // 100 .. 450 مللي ثانية لكل كلمة
  final int templateColorValue;
  final int textColorValue;
  final int iconColorValue;

  // إشعار الورد (يتنقص بكل نقرة مع خيار "لاحقاً")
  final bool wirdAlertEnabled;
  final TimeOfDay wirdStartTime;
  final TimeOfDay wirdEndTime;
  final int wirdDisplaySeconds;
  final int wirdTargetCount;
  final int wirdRemainingCount;
  final int wirdSnoozeMinutes;
  final String selectedWirdText;
  final List<String> customWirds;
  final List<String> wirdOrder;

  const NotificationConfigState({
    this.notifEnabled = true,
    this.intervalMinutes = 15,
    this.shapeIndex = 0,
    this.placement = 'أعلى الشاشة',
    this.sideAlignment = 'وسط',
    this.colorName = 'ذهبي',
    this.iconShapeName = 'هلال',
    this.alertFontFamily = 'Cairo',
    this.notifSizeScale = 0.80,
    this.notifDecoration = true,
    this.borderLineStyle = 1,
    this.progressiveHighlightEnabled = true,
    this.highlightColorValue = 0xFFE11D48,
    this.highlightSpeedMs = 220,
    this.templateColorValue = 0xFFFFFFFF,
    this.textColorValue = 0xFF0A192F,
    this.iconColorValue = 0xFF14B8A6,
    this.wirdAlertEnabled = true,
    this.wirdStartTime = const TimeOfDay(hour: 20, minute: 0),
    this.wirdEndTime = const TimeOfDay(hour: 23, minute: 0),
    this.wirdDisplaySeconds = 12,
    this.wirdTargetCount = 100,
    this.wirdRemainingCount = 100,
    this.wirdSnoozeMinutes = 60,
    this.selectedWirdText =
        'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
    this.customWirds = const [],
    this.wirdOrder = const [],
  });

  NotificationConfigState copyWith({
    bool? notifEnabled,
    int? intervalMinutes,
    int? shapeIndex,
    String? placement,
    String? sideAlignment,
    String? colorName,
    String? iconShapeName,
    String? alertFontFamily,
    double? notifSizeScale,
    bool? notifDecoration,
    int? borderLineStyle,
    bool? progressiveHighlightEnabled,
    int? highlightColorValue,
    int? highlightSpeedMs,
    int? templateColorValue,
    int? textColorValue,
    int? iconColorValue,
    bool? wirdAlertEnabled,
    TimeOfDay? wirdStartTime,
    TimeOfDay? wirdEndTime,
    int? wirdDisplaySeconds,
    int? wirdTargetCount,
    int? wirdRemainingCount,
    int? wirdSnoozeMinutes,
    String? selectedWirdText,
    List<String>? customWirds,
    List<String>? wirdOrder,
  }) {
    final nextTarget =
        (wirdTargetCount ?? this.wirdTargetCount).clamp(1, 10000);
    final nextRem =
        (wirdRemainingCount ?? this.wirdRemainingCount).clamp(0, nextTarget);

    return NotificationConfigState(
      notifEnabled: notifEnabled ?? this.notifEnabled,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      shapeIndex: shapeIndex ?? this.shapeIndex,
      placement: placement ?? this.placement,
      sideAlignment: sideAlignment ?? this.sideAlignment,
      colorName: colorName ?? this.colorName,
      iconShapeName: iconShapeName ?? this.iconShapeName,
      alertFontFamily: alertFontFamily ?? this.alertFontFamily,
      notifSizeScale: (notifSizeScale ?? this.notifSizeScale).clamp(0.55, 1.0),
      notifDecoration: notifDecoration ?? this.notifDecoration,
      borderLineStyle: (borderLineStyle ?? this.borderLineStyle).clamp(0, 2),
      progressiveHighlightEnabled:
          progressiveHighlightEnabled ?? this.progressiveHighlightEnabled,
      highlightColorValue: highlightColorValue ?? this.highlightColorValue,
      highlightSpeedMs:
          (highlightSpeedMs ?? this.highlightSpeedMs).clamp(100, 450),
      templateColorValue: templateColorValue ?? this.templateColorValue,
      textColorValue: textColorValue ?? this.textColorValue,
      iconColorValue: iconColorValue ?? this.iconColorValue,
      wirdAlertEnabled: wirdAlertEnabled ?? this.wirdAlertEnabled,
      wirdStartTime: wirdStartTime ?? this.wirdStartTime,
      wirdEndTime: wirdEndTime ?? this.wirdEndTime,
      wirdDisplaySeconds: wirdDisplaySeconds ?? this.wirdDisplaySeconds,
      wirdTargetCount: nextTarget,
      wirdRemainingCount: nextRem,
      wirdSnoozeMinutes: wirdSnoozeMinutes ?? this.wirdSnoozeMinutes,
      selectedWirdText: selectedWirdText ?? this.selectedWirdText,
      customWirds: customWirds ?? this.customWirds,
      wirdOrder: wirdOrder ?? this.wirdOrder,
    );
  }
}

class NotificationTab extends StatefulWidget {
  final String fontFamily;
  final double appFontScale;
  final NotificationConfigState config;
  final ValueChanged<NotificationConfigState> onConfigChanged;
  final void Function({
    required String title,
    required String body,
    required bool isWird,
    required int durationSeconds,
  }) onTriggerPrimarySimulation;
  final VoidCallback onRequestOverlayPermission;

  const NotificationTab({
    super.key,
    required this.fontFamily,
    required this.appFontScale,
    required this.config,
    required this.onConfigChanged,
    required this.onTriggerPrimarySimulation,
    required this.onRequestOverlayPermission,
  });

  @override
  State<NotificationTab> createState() => _NotificationTabState();
}

class _NotificationTabState extends State<NotificationTab> {
  static const String _storageKey = 'azkari_notif_tab_state_v1';

  static const List<int> _minuteMultiples = [
    5,
    10,
    15,
    20,
    25,
    30,
    35,
    40,
    45,
    50,
    55,
    60,
    90,
    120,
    180,
  ];

  static const List<int> _wirdCountOptions = [
    1,
    3,
    7,
    10,
    33,
    50,
    70,
    100,
    200,
    500,
    1000,
  ];

  static const List<String> _fiveShapes = [
    '1. كبسولة عائمة أنيقة',
    '2. بطاقة ناعمة مدمجة',
    '3. مربع مزخرف بإطار',
    '4. دائرة أنيقة تفاعلية',
    '5. نازل بخيط متأرجح',
  ];

  static const List<String> _borderLineStyles = [
    'خط مفرد ناعم',
    'خط مزدوج مزخرف',
    'خط بارز متوهج',
  ];

  static const List<String> _colorOptions = [
    'ذهبي',
    'زمردي',
    'فيروزي',
    'كحلي',
  ];

  static const List<String> _iconShapeOptions = [
    'هلال',
    'نجمة',
    'مسبحة',
    'جرس',
    'مسجد',
  ];

  static const List<String> _placementOptions = [
    'أعلى الشاشة',
    'وسط الشاشة',
    'أسفل الشاشة',
  ];

  static const List<String> _sideOptions = [
    'يمين',
    'وسط',
    'يسار',
  ];

  static const List<String> _alertFontOptions = [
    'Cairo',
    'Amiri',
    'Tajawal',
    'Almarai',
    'Readex Pro',
    'Noto Naskh Arabic',
  ];

  static const List<int> _templateSwatches = [
    0xFFFFFFFF,
    0xFFFDF8EE,
    0xFFECFDF5,
    0xFF0F172A,
    0xFF1E293B,
  ];

  static const List<int> _textSwatches = [
    0xFF0A192F,
    0xFF064E3B,
    0xFF78350F,
    0xFFFFFFFF,
    0xFFFDE68A,
  ];

  static const List<int> _iconSwatches = [
    0xFF14B8A6,
    0xFFF59E0B,
    0xFF10B981,
    0xFF3B82F6,
    0xFFE11D48,
  ];

  // 0 يعني تلقائي متناوب من المجموعة
  static const List<int> _highlightSwatches = [
    0,
    0xFFE11D48,
    0xFF0D9488,
    0xFFD97706,
    0xFF2563EB,
    0xFF7C3AED,
    0xFF059669,
  ];

  static const List<int> _snoozeOptions = [30, 60];

  static const List<String> _adhanAudioCandidates = [
    AdhanAudioRegistry.adhanPlayerSourcePath,
    'audio/adhan.mp3',
    'audio/adhan_makkah.mp3',
    'audio/adhan_madinah.mp3',
  ];

  final AudioPlayer _adhanAudioPlayer = AudioPlayer();
  StreamSubscription<WirdCountdownState>? _wirdSub;
  Timer? _previewHighlightTimer;
  int _previewWordCount = 0;

  bool _adhanEnabled = true;
  bool _adhanAudioEnabled = true;
  bool _playingAdhanAudio = false;
  String _activeAdhanSourceLabel = AdhanAudioRegistry.adhanAssetPath;
  Set<String> _disabledPrayers = <String>{};
  Map<String, TimeOfDay> _prayers = Map<String, TimeOfDay>.from(
      AzkariHubService.defaultPrayerTimesForToday());

  @override
  void initState() {
    super.initState();
    _loadSavedStateSilently();
    _startPreviewHighlightLoop();
    _adhanAudioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingAdhanAudio = false);
    });
    _wirdSub = NotificationService.wirdStateStream.listen((wirdState) {
      if (!mounted) return;
      final synced = widget.config.copyWith(
        wirdTargetCount: wirdState.targetCount,
        wirdRemainingCount: wirdState.remainingCount,
        selectedWirdText: wirdState.text.trim().isNotEmpty
            ? wirdState.text.trim()
            : widget.config.selectedWirdText,
      );
      widget.onConfigChanged(synced);
    });
  }

  void _startPreviewHighlightLoop() {
    _previewHighlightTimer?.cancel();
    _previewWordCount = 0;
    if (!widget.config.progressiveHighlightEnabled) {
      if (mounted) setState(() => _previewWordCount = 0);
      return;
    }
    final words = RegExp(r'\S+').allMatches(widget.config.selectedWirdText).toList();
    final totalWords = words.length.clamp(1, 120);
    final ms = widget.config.highlightSpeedMs.clamp(100, 450);

    int step = 0;
    _previewHighlightTimer = Timer.periodic(Duration(milliseconds: ms), (timer) {
      if (!mounted || !widget.config.progressiveHighlightEnabled) {
        timer.cancel();
        return;
      }
      step++;
      if (step <= totalWords) {
        setState(() => _previewWordCount = step);
      } else if (step <= totalWords + 3) {
        // تثبيت لحظي عند اكتمال التلوين
      } else {
        timer.cancel();
        setState(() => _previewWordCount = 0);
      }
    });
  }

  @override
  void didUpdateWidget(covariant NotificationTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.progressiveHighlightEnabled !=
            widget.config.progressiveHighlightEnabled ||
        oldWidget.config.selectedWirdText != widget.config.selectedWirdText ||
        oldWidget.config.highlightSpeedMs != widget.config.highlightSpeedMs ||
        oldWidget.config.highlightColorValue !=
            widget.config.highlightColorValue) {
      _startPreviewHighlightLoop();
    }
  }

  @override
  void dispose() {
    _previewHighlightTimer?.cancel();
    _wirdSub?.cancel();
    _adhanAudioPlayer.stop();
    _adhanAudioPlayer.dispose();
    super.dispose();
  }

  TextStyle _resolveAlertTextStyle(
    String fontName, {
    required double fontSize,
    required Color color,
  }) {
    if (fontName == 'Readex Pro' || fontName == 'Noto Naskh Arabic') {
      try {
        return GoogleFonts.getFont(
          fontName,
          fontSize: fontSize,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: color,
        );
      } catch (_) {}
    }
    return AppTheme.resolveFontStyle(
      fontName,
      fontSize: fontSize,
      height: 1.4,
      fontWeight: FontWeight.w700,
      color: color,
    );
  }

  String _speedLabel(int ms) {
    if (ms <= 150) return 'سريع جداً';
    if (ms <= 220) return 'سريع';
    if (ms <= 310) return 'متوسط';
    return 'بطيء هادئ';
  }

  OverlayAnchorPosition _mapPlacementToAnchor(String placement) {
    if (placement == 'أعلى الشاشة') return OverlayAnchorPosition.top;
    if (placement == 'أسفل الشاشة') return OverlayAnchorPosition.bottom;
    return OverlayAnchorPosition.center;
  }

  OverlaySideAlignment _mapSideAlignment(String side) {
    if (side == 'يمين') return OverlaySideAlignment.right;
    if (side == 'يسار') return OverlaySideAlignment.left;
    return OverlaySideAlignment.center;
  }

  Future<void> _pushToNotificationService(
    NotificationConfigState state,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('highlightColorValue', state.highlightColorValue);
      await prefs.setInt('highlightSpeedMs', state.highlightSpeedMs);
      await prefs.setInt('borderLineStyle', state.borderLineStyle);
      if (state.wirdOrder.isNotEmpty) {
        await prefs.setString(
          'wird_custom_order_v1',
          jsonEncode(state.wirdOrder),
        );
      }
      final currentCfg = await NotificationService.getSettingsConfig();
      final updatedCfg = currentCfg.copyWith(
        generalNotifications: true,
        periodicNotifications: state.notifEnabled,
        intervalMinutes: state.intervalMinutes.clamp(5, 240),
        stylePreset:
            NotificationStylePreset.values[state.shapeIndex.clamp(0, 4)],
        anchorPosition: _mapPlacementToAnchor(state.placement),
        sideAlignment: _mapSideAlignment(state.sideAlignment),
        colorName: state.colorName,
        iconShapeName: state.iconShapeName,
        alertFontFamily: state.alertFontFamily,
        cardScaleFactor: state.notifSizeScale.clamp(0.55, 1.0),
        showOrnaments: state.notifDecoration,
        progressiveHighlightEnabled: state.progressiveHighlightEnabled,
        customSurfaceStartColor: state.templateColorValue,
        customTextColor: state.textColorValue,
        customIconColor: state.iconColorValue,
        wirdNotifications: state.wirdAlertEnabled,
        wirdHour: state.wirdStartTime.hour,
        wirdMinute: state.wirdStartTime.minute,
        wirdTargetCount: state.wirdTargetCount.clamp(1, 10000),
        wirdSnoozeMinutes: state.wirdSnoozeMinutes,
      );
      await NotificationService.saveSettingsConfig(updatedCfg);
    } catch (_) {}
  }

  Future<void> _loadSavedStateSilently() async {
    final prayersMap = await AzkariHubService.loadPrayerTimes();
    final masterAdhan = await AdhanNotificationController.isMasterEnabled();
    final audioAdhan = await AdhanNotificationController.isAdhanAudioEnabled();
    final disabled = await AdhanNotificationController.getDisabledPrayers();

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    NotificationConfigState loaded = widget.config.copyWith(
      notifSizeScale: widget.config.notifSizeScale.clamp(0.55, 1.0),
    );

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final customList = (decoded['customWirds'] is List)
              ? (decoded['customWirds'] as List)
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList()
              : loaded.customWirds;
          final orderList = (decoded['wirdOrder'] is List)
              ? (decoded['wirdOrder'] as List)
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList()
              : loaded.wirdOrder;

          final savedTarget =
              ((decoded['wirdTargetCount'] as int?) ?? loaded.wirdTargetCount)
                  .clamp(1, 10000);
          final savedRem =
              ((decoded['wirdRemainingCount'] as int?) ?? savedTarget)
                  .clamp(0, savedTarget);

          loaded = loaded.copyWith(
            notifEnabled:
                (decoded['notifEnabled'] as bool?) ?? loaded.notifEnabled,
            intervalMinutes:
                (decoded['intervalMinutes'] as int?) ?? loaded.intervalMinutes,
            shapeIndex: ((decoded['shapeIndex'] as int?) ?? loaded.shapeIndex)
                .clamp(0, 4),
            placement: (decoded['placement'] as String?) ?? loaded.placement,
            sideAlignment:
                (decoded['sideAlignment'] as String?) ?? loaded.sideAlignment,
            colorName: (decoded['colorName'] as String?) ?? loaded.colorName,
            iconShapeName:
                (decoded['iconShapeName'] as String?) ?? loaded.iconShapeName,
            alertFontFamily: (decoded['alertFontFamily'] as String?) ??
                loaded.alertFontFamily,
            notifSizeScale:
                (((decoded['notifSizeScale'] as num?) ?? loaded.notifSizeScale)
                        .toDouble())
                    .clamp(0.55, 1.0),
            notifDecoration:
                (decoded['notifDecoration'] as bool?) ?? loaded.notifDecoration,
            borderLineStyle:
                (decoded['borderLineStyle'] as int?) ?? loaded.borderLineStyle,
            progressiveHighlightEnabled:
                (decoded['progressiveHighlightEnabled'] as bool?) ??
                    loaded.progressiveHighlightEnabled,
            highlightColorValue: (decoded['highlightColorValue'] as int?) ??
                loaded.highlightColorValue,
            highlightSpeedMs:
                (decoded['highlightSpeedMs'] as int?) ?? loaded.highlightSpeedMs,
            templateColorValue:
                (decoded['templateColorValue'] as int?) ??
                    loaded.templateColorValue,
            textColorValue:
                (decoded['textColorValue'] as int?) ?? loaded.textColorValue,
            iconColorValue:
                (decoded['iconColorValue'] as int?) ?? loaded.iconColorValue,
            wirdAlertEnabled: (decoded['wirdAlertEnabled'] as bool?) ??
                loaded.wirdAlertEnabled,
            wirdStartTime: TimeOfDay(
              hour: (decoded['wirdStartHour'] as int?) ??
                  loaded.wirdStartTime.hour,
              minute: (decoded['wirdStartMinute'] as int?) ??
                  loaded.wirdStartTime.minute,
            ),
            wirdEndTime: TimeOfDay(
              hour: (decoded['wirdEndHour'] as int?) ?? loaded.wirdEndTime.hour,
              minute: (decoded['wirdEndMinute'] as int?) ??
                  loaded.wirdEndTime.minute,
            ),
            wirdDisplaySeconds: (decoded['wirdDisplaySeconds'] as int?) ??
                loaded.wirdDisplaySeconds,
            wirdTargetCount: savedTarget,
            wirdRemainingCount: savedRem,
            wirdSnoozeMinutes: (decoded['wirdSnoozeMinutes'] as int?) ??
                loaded.wirdSnoozeMinutes,
            selectedWirdText: (decoded['selectedWirdText'] as String?) ??
                loaded.selectedWirdText,
            customWirds: customList,
            wirdOrder: orderList,
          );
        }
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _prayers = prayersMap;
      _adhanEnabled = masterAdhan;
      _adhanAudioEnabled = audioAdhan;
      _disabledPrayers = disabled;
    });
    widget.onConfigChanged(loaded);
    await _pushToNotificationService(loaded);
  }

  Future<void> _updateConfig(
    NotificationConfigState next, {
    bool syncToService = true,
  }) async {
    final normalized = next.copyWith(
      notifSizeScale: next.notifSizeScale.clamp(0.55, 1.0),
    );
    widget.onConfigChanged(normalized);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('highlightColorValue', normalized.highlightColorValue);
    await prefs.setInt('highlightSpeedMs', normalized.highlightSpeedMs);
    await prefs.setInt('borderLineStyle', normalized.borderLineStyle);
    await prefs.setString(
      _storageKey,
      jsonEncode({
        'notifEnabled': normalized.notifEnabled,
        'intervalMinutes': normalized.intervalMinutes,
        'shapeIndex': normalized.shapeIndex,
        'placement': normalized.placement,
        'sideAlignment': normalized.sideAlignment,
        'colorName': normalized.colorName,
        'iconShapeName': normalized.iconShapeName,
        'alertFontFamily': normalized.alertFontFamily,
        'notifSizeScale': normalized.notifSizeScale,
        'notifDecoration': normalized.notifDecoration,
        'borderLineStyle': normalized.borderLineStyle,
        'progressiveHighlightEnabled': normalized.progressiveHighlightEnabled,
        'highlightColorValue': normalized.highlightColorValue,
        'highlightSpeedMs': normalized.highlightSpeedMs,
        'templateColorValue': normalized.templateColorValue,
        'textColorValue': normalized.textColorValue,
        'iconColorValue': normalized.iconColorValue,
        'wirdAlertEnabled': normalized.wirdAlertEnabled,
        'wirdStartHour': normalized.wirdStartTime.hour,
        'wirdStartMinute': normalized.wirdStartTime.minute,
        'wirdEndHour': normalized.wirdEndTime.hour,
        'wirdEndMinute': normalized.wirdEndTime.minute,
        'wirdDisplaySeconds': normalized.wirdDisplaySeconds,
        'wirdTargetCount': normalized.wirdTargetCount,
        'wirdRemainingCount': normalized.wirdRemainingCount,
        'wirdSnoozeMinutes': normalized.wirdSnoozeMinutes,
        'selectedWirdText': normalized.selectedWirdText,
        'customWirds': normalized.customWirds,
        'wirdOrder': normalized.wirdOrder,
      }),
    );

    if (syncToService) {
      await _pushToNotificationService(normalized);
    }
  }

  Future<void> _onWirdTapDecrement(NotificationConfigState cfg) async {
    final int currentRem = cfg.wirdRemainingCount > 0
        ? cfg.wirdRemainingCount
        : cfg.wirdTargetCount;
    final int nextRem = currentRem > 0 ? currentRem - 1 : 0;

    final nextCfg = cfg.copyWith(wirdRemainingCount: nextRem);
    await _updateConfig(nextCfg, syncToService: false);

    try {
      await NotificationService.decrementWirdOnTap(
        openAlertCard: false,
        updateActiveAlert: true,
      );
    } catch (_) {}
  }

  Future<void> _onResetWirdCount(NotificationConfigState cfg) async {
    final nextCfg = cfg.copyWith(wirdRemainingCount: cfg.wirdTargetCount);
    await _updateConfig(nextCfg, syncToService: false);
    try {
      await NotificationService.resetWirdCountdown();
    } catch (_) {}
  }

  Future<void> _onChangeWirdTarget(
    NotificationConfigState cfg,
    int newTarget,
  ) async {
    final clampedTarget = newTarget.clamp(1, 10000);
    final nextCfg = cfg.copyWith(
      wirdTargetCount: clampedTarget,
      wirdRemainingCount: clampedTarget,
    );
    await _updateConfig(nextCfg, syncToService: true);
  }

  Future<void> _onTapDismissRegularNotification() async {
    try {
      NotificationService.dismissCurrentAlert();
      await NotificationService.hideOverlayCard();
    } catch (_) {}
  }

  Future<void> _pickTime({
    required TimeOfDay initial,
    required ValueChanged<TimeOfDay> onPicked,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      onPicked(picked);
    }
  }

  Future<void> _openAddCustomWirdDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('إضافة ورد جديد من عندك'),
          content: TextField(
            controller: ctrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'اكتب نص الورد أو الذكر',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ واختيار'),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final clean = ctrl.text.trim();
    if (clean.isEmpty) return;

    final updatedList = List<String>.from(widget.config.customWirds);
    if (!updatedList.contains(clean)) {
      updatedList.add(clean);
    }

    await _updateConfig(
      widget.config.copyWith(
        customWirds: updatedList,
        selectedWirdText: clean,
      ),
    );
  }

  (String prayerName, TimeOfDay time, String remaining) _nextPrayerInfo() {
    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;

    const order = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];
    for (final name in order) {
      final t = _prayers[name];
      if (t == null) continue;
      final mins = t.hour * 60 + t.minute;
      if (mins > nowMinutes) {
        final diff = mins - nowMinutes;
        final h = diff ~/ 60;
        final m = diff % 60;
        return (name, t, 'متبقي ${h}س و${m}د');
      }
    }

    final fajr = _prayers['الفجر'] ?? const TimeOfDay(hour: 5, minute: 0);
    final fajrMins = fajr.hour * 60 + fajr.minute;
    final diffTomorrow = (24 * 60 - nowMinutes) + fajrMins;
    final h = diffTomorrow ~/ 60;
    final m = diffTomorrow % 60;
    return ('الفجر', fajr, 'متبقي ${h}س و${m}د');
  }

  String _formatClock12(TimeOfDay t) {
    final suffix = t.hour >= 12 ? 'م' : 'ص';
    var h12 = t.hour % 12;
    if (h12 == 0) h12 = 12;
    return '${h12.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $suffix';
  }

  Future<void> _toggleAdhanAudioFromAssets({bool simulateAlert = false}) async {
    if (_playingAdhanAudio && !simulateAlert) {
      await _adhanAudioPlayer.stop();
      await AdhanNotificationController.stopAdhanAudio();
      if (mounted) setState(() => _playingAdhanAudio = false);
      return;
    }

    final nextPrayer = _nextPrayerInfo();
    if (simulateAlert) {
      await AdhanNotificationController.triggerAdhanAlert(
        prayerName: nextPrayer.$1,
        scheduledTimeLabel: _formatClock12(nextPrayer.$2),
      );
    }

    if (!_adhanAudioEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إيقاف صوت الأذان من الإعدادات')),
      );
      return;
    }

    for (final assetPath in _adhanAudioCandidates) {
      try {
        await _adhanAudioPlayer.stop();
        await _adhanAudioPlayer.play(AssetSource(assetPath));
        if (!mounted) return;
        setState(() {
          _playingAdhanAudio = true;
          _activeAdhanSourceLabel = 'assets/$assetPath';
        });
        return;
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() => _playingAdhanAudio = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'لم يُعثر على ملف صوت الأذان داخل مجلد أوديو (assets/audio/)',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const navyBg = Color(0xFF0E1626);
    const navyCard = Color(0xFF162136);
    const navyField = Color(0xFF1D2B45);
    const textPrimary = Color(0xFFF3F6FB);
    const textSecondary = Color(0xFF9FB0C9);

    final cfg = widget.config;
    final clampedScale = cfg.notifSizeScale.clamp(0.55, 1.0);
    final dynamicScale = clampedScale / 0.72;
    final effectiveFontScale = widget.appFontScale;

    final accent = cfg.colorName == 'زمردي'
        ? const Color(0xFF10B981)
        : cfg.colorName == 'فيروزي'
            ? const Color(0xFF14B8A6)
            : cfg.colorName == 'كحلي'
                ? const Color(0xFF3B82F6)
                : const Color(0xFFF5B014);

    final safeInterval = _minuteMultiples.contains(cfg.intervalMinutes)
        ? cfg.intervalMinutes
        : 15;

    final allWirds = <String>[
      ...initialWirdItems.map((item) => item.text),
      ...cfg.customWirds,
      if (!initialWirdItems.any((item) => item.text == cfg.selectedWirdText) &&
          !cfg.customWirds.contains(cfg.selectedWirdText))
        cfg.selectedWirdText,
    ];
    if (cfg.wirdOrder.isNotEmpty) {
      allWirds.sort((a, b) {
        final idxA = cfg.wirdOrder.indexOf(a);
        final idxB = cfg.wirdOrder.indexOf(b);
        if (idxA == -1 && idxB == -1) return 0;
        if (idxA == -1) return 1;
        if (idxB == -1) return -1;
        return idxA.compareTo(idxB);
      });
    }
    final safeWird = allWirds.contains(cfg.selectedWirdText)
        ? cfg.selectedWirdText
        : allWirds.first;

    final nextPrayer = _nextPrayerInfo();
    final Color templateColor = Color(cfg.templateColorValue);
    final Color inkColor = Color(cfg.textColorValue);
    final Color iconColor = Color(cfg.iconColorValue);
    final Color activeHighlightColor = cfg.highlightColorValue == 0
        ? const Color(0xFFE11D48)
        : Color(cfg.highlightColorValue);

    final wordMatches = RegExp(r'\S+').allMatches(safeWird).toList();
    final int highlightEnd = (_previewWordCount <= 0 || wordMatches.isEmpty)
        ? 0
        : wordMatches[(_previewWordCount - 1).clamp(0, wordMatches.length - 1)]
            .end
            .clamp(0, safeWird.length);
    final String litPart = safeWird.substring(0, highlightEnd);
    final String restPart = safeWird.substring(highlightEnd);

    IconData previewIconData;
    switch (cfg.iconShapeName) {
      case 'نجمة':
        previewIconData = Icons.star_rounded;
        break;
      case 'مسبحة':
        previewIconData = Icons.fingerprint_rounded;
        break;
      case 'جرس':
        previewIconData = Icons.notifications_active_rounded;
        break;
      case 'مسجد':
        previewIconData = Icons.mosque_rounded;
        break;
      case 'هلال':
      default:
        previewIconData = Icons.nights_stay_rounded;
        break;
    }

    Alignment horizontalPreviewAlign = Alignment.center;
    if (cfg.sideAlignment == 'يمين') {
      horizontalPreviewAlign = Alignment.centerRight;
    } else if (cfg.sideAlignment == 'يسار') {
      horizontalPreviewAlign = Alignment.centerLeft;
    }

    final bool isInteractiveCircle = cfg.shapeIndex == 3;
    final BorderRadius shapeRadius = switch (cfg.shapeIndex.clamp(0, 4)) {
      0 => BorderRadius.circular(999),
      1 => BorderRadius.circular(18),
      2 => BorderRadius.circular(10),
      3 => BorderRadius.circular(999),
      _ => BorderRadius.circular(20),
    };

    return Container(
      color: navyBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          // ==================== معاينة حية للشكل والخط والألوان والتلوين التدريجي ====================
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: navyCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: accent.withOpacity(0.55),
                width: cfg.notifDecoration ? 1.8 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune_rounded,
                        color: accent,
                        size: 18 * effectiveFontScale.clamp(0.9, 1.5)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'معاينة حية • ${_fiveShapes[cfg.shapeIndex.clamp(0, 4)]} • ${cfg.placement} (${cfg.sideAlignment})',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 12 * effectiveFontScale,
                          color: accent,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _startPreviewHighlightLoop,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.play_circle_outline_rounded,
                          color: accent,
                          size: 19 * effectiveFontScale.clamp(0.9, 1.5),
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _onTapDismissRegularNotification,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          color: textSecondary,
                          size: 18 * effectiveFontScale.clamp(0.9, 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: horizontalPreviewAlign,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (cfg.shapeIndex == 4) ...[
                        Container(
                          width: 2.5,
                          height: 22,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [accent, iconColor],
                            ),
                          ),
                        ),
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: iconColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.2),
                          ),
                        ),
                      ],
                      InkWell(
                        onTap: _startPreviewHighlightLoop,
                        borderRadius: shapeRadius,
                        child: isInteractiveCircle
                            ? Container(
                                width: (126 * dynamicScale).clamp(108.0, 154.0),
                                height: (126 * dynamicScale).clamp(108.0, 154.0),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: templateColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accent,
                                    width: cfg.borderLineStyle == 2 ? 2.8 : 2.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withOpacity(0.32),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Container(
                                  decoration: cfg.borderLineStyle == 1
                                      ? BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: accent.withOpacity(0.38),
                                            width: 1.0,
                                          ),
                                        )
                                      : null,
                                  padding: const EdgeInsets.all(6),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: iconColor,
                                        child: Icon(
                                          previewIconData,
                                          color: Colors.white,
                                          size: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Flexible(
                                        child: RichText(
                                          textAlign: TextAlign.center,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          text: TextSpan(
                                            style: _resolveAlertTextStyle(
                                              cfg.alertFontFamily,
                                              fontSize: 11.5 * dynamicScale.clamp(0.85, 1.15),
                                              color: inkColor,
                                            ),
                                            children: [
                                              TextSpan(
                                                text: litPart,
                                                style: TextStyle(
                                                  color: activeHighlightColor,
                                                ),
                                              ),
                                              TextSpan(text: restPart),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Container(
                                constraints: BoxConstraints(
                                  maxWidth: 320 * dynamicScale.clamp(0.82, 1.15),
                                ),
                                padding: EdgeInsets.symmetric(
                                  horizontal: 13 * dynamicScale.clamp(0.85, 1.15),
                                  vertical: 7 * dynamicScale.clamp(0.85, 1.15),
                                ),
                                decoration: BoxDecoration(
                                  color: templateColor,
                                  borderRadius: shapeRadius,
                                  border: Border.all(
                                    color: accent,
                                    width: cfg.borderLineStyle == 2
                                        ? 2.6
                                        : (cfg.notifDecoration ? 1.8 : 1.1),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withOpacity(
                                        cfg.borderLineStyle == 2 ? 0.40 : 0.22,
                                      ),
                                      blurRadius:
                                          cfg.borderLineStyle == 2 ? 14 : 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: iconColor,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        previewIconData,
                                        color: Colors.white,
                                        size: 13.5,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: RichText(
                                        textAlign: TextAlign.right,
                                        text: TextSpan(
                                          style: _resolveAlertTextStyle(
                                            cfg.alertFontFamily,
                                            fontSize: 13.5 *
                                                dynamicScale.clamp(0.85, 1.18),
                                            color: inkColor,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: litPart,
                                              style: TextStyle(
                                                color: activeHighlightColor,
                                              ),
                                            ),
                                            TextSpan(text: restPart),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ==================== الإشعار الدوري والقالب والألوان ====================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: navyCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'تفعيل الإشعار الدوري (الأذكار)',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 15 * effectiveFontScale,
                      color: textPrimary,
                    ),
                  ),
                  value: cfg.notifEnabled,
                  onChanged: (v) =>
                      _updateConfig(cfg.copyWith(notifEnabled: v)),
                ),
                const SizedBox(height: 8),
                _labeledBox(
                  label: 'الوقت / التكرار (من 5 دقائق ومضاعفاتها)',
                  bg: navyField,
                  borderColor: Colors.white.withOpacity(0.14),
                  fontScale: effectiveFontScale,
                  child: DropdownButton<int>(
                    value: safeInterval,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: navyField,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                    items: _minuteMultiples
                        .map(
                          (m) => DropdownMenuItem<int>(
                            value: m,
                            child: Text('كل $m دقيقة'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _updateConfig(cfg.copyWith(intervalMinutes: v));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _labeledBox(
                        label: 'شكل الإشعار (5 أشكال)',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<int>(
                          value: cfg.shapeIndex.clamp(0, 4),
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: List.generate(
                            _fiveShapes.length,
                            (i) => DropdownMenuItem<int>(
                              value: i,
                              child: Text(_fiveShapes[i]),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(shapeIndex: v));
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _labeledBox(
                        label: 'خطوط الإطار',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<int>(
                          value: cfg.borderLineStyle.clamp(0, 2),
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: List.generate(
                            _borderLineStyles.length,
                            (i) => DropdownMenuItem<int>(
                              value: i,
                              child: Text(_borderLineStyles[i]),
                            ),
                          ),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(borderLineStyle: v));
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _labeledBox(
                        label: 'الموضع العمودي',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<String>(
                          value: _placementOptions.contains(cfg.placement)
                              ? cfg.placement
                              : _placementOptions.first,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: _placementOptions
                              .map(
                                (p) => DropdownMenuItem<String>(
                                  value: p,
                                  child: Text(p),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(placement: v));
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _labeledBox(
                        label: 'الموضع الجانبي',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<String>(
                          value: _sideOptions.contains(cfg.sideAlignment)
                              ? cfg.sideAlignment
                              : 'وسط',
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: _sideOptions
                              .map(
                                (s) => DropdownMenuItem<String>(
                                  value: s,
                                  child: Text(s),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(sideAlignment: v));
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _labeledBox(
                  label: 'لون الإطار والسمة',
                  bg: navyField,
                  borderColor: accent.withOpacity(0.75),
                  fontScale: effectiveFontScale,
                  child: DropdownButton<String>(
                    value: _colorOptions.contains(cfg.colorName)
                        ? cfg.colorName
                        : _colorOptions.first,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: navyField,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                    items: _colorOptions
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c,
                            child: Text(c),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _updateConfig(cfg.copyWith(colorName: v));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _labeledBox(
                        label: 'شكل الأيقونة',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<String>(
                          value: _iconShapeOptions.contains(cfg.iconShapeName)
                              ? cfg.iconShapeName
                              : _iconShapeOptions.first,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: _iconShapeOptions
                              .map(
                                (ic) => DropdownMenuItem<String>(
                                  value: ic,
                                  child: Text(ic),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(iconShapeName: v));
                            }
                          },
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _labeledBox(
                        label: 'الخط في الإشعار',
                        bg: navyField,
                        borderColor: Colors.white.withOpacity(0.14),
                        fontScale: effectiveFontScale,
                        child: DropdownButton<String>(
                          value: _alertFontOptions.contains(cfg.alertFontFamily)
                              ? cfg.alertFontFamily
                              : _alertFontOptions.first,
                          isExpanded: true,
                          underline: const SizedBox.shrink(),
                          dropdownColor: navyField,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13 * effectiveFontScale,
                            color: textPrimary,
                          ),
                          items: _alertFontOptions
                              .map(
                                (f) => DropdownMenuItem<String>(
                                  value: f,
                                  child: Text(
                                    f,
                                    style: _resolveAlertTextStyle(
                                      f,
                                      fontSize: 13 * effectiveFontScale,
                                      color: textPrimary,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              _updateConfig(cfg.copyWith(alertFontFamily: v));
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _swatchRow(
                  label: 'لون القالب',
                  swatches: _templateSwatches,
                  selected: cfg.templateColorValue,
                  accent: accent,
                  fontScale: effectiveFontScale,
                  onPick: (c) =>
                      _updateConfig(cfg.copyWith(templateColorValue: c)),
                ),
                const SizedBox(height: 8),
                _swatchRow(
                  label: 'لون خط الإشعار',
                  swatches: _textSwatches,
                  selected: cfg.textColorValue,
                  accent: accent,
                  fontScale: effectiveFontScale,
                  onPick: (c) => _updateConfig(cfg.copyWith(textColorValue: c)),
                ),
                const SizedBox(height: 8),
                _swatchRow(
                  label: 'لون الأيقونة',
                  swatches: _iconSwatches,
                  selected: cfg.iconColorValue,
                  accent: accent,
                  fontScale: effectiveFontScale,
                  onPick: (c) => _updateConfig(cfg.copyWith(iconColorValue: c)),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'زخرفة الإشعار',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                  ),
                  value: cfg.notifDecoration,
                  onChanged: (v) =>
                      _updateConfig(cfg.copyWith(notifDecoration: v)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'التلوين التدريجي (كلمة بكلمة)',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    'يمر التلوين كلمة بكلمة مرة واحدة ثم يعود للونه الأصلي',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontSize: 11.5 * effectiveFontScale,
                      color: textSecondary,
                    ),
                  ),
                  value: cfg.progressiveHighlightEnabled,
                  onChanged: (v) {
                    _updateConfig(
                      cfg.copyWith(progressiveHighlightEnabled: v),
                    );
                  },
                ),
                if (cfg.progressiveHighlightEnabled) ...[
                  _swatchRow(
                    label: 'لون التلوين',
                    swatches: _highlightSwatches,
                    selected: cfg.highlightColorValue,
                    accent: accent,
                    fontScale: effectiveFontScale,
                    onPick: (c) =>
                        _updateConfig(cfg.copyWith(highlightColorValue: c)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'سرعة التلوين: ${_speedLabel(cfg.highlightSpeedMs)} (${cfg.highlightSpeedMs} ms/كلمة)',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 13 * effectiveFontScale,
                      color: textPrimary,
                    ),
                  ),
                  Slider(
                    activeColor: accent,
                    inactiveColor: Colors.white.withOpacity(0.16),
                    value: cfg.highlightSpeedMs.clamp(100, 450).toDouble(),
                    min: 100,
                    max: 450,
                    divisions: 7,
                    onChanged: (v) => _updateConfig(
                      cfg.copyWith(highlightSpeedMs: v.round()),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'مدة بقاء الإشعار على الشاشة: ${cfg.wirdDisplaySeconds} ثانية',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5 * effectiveFontScale,
                    color: textPrimary,
                  ),
                ),
                Slider(
                  activeColor: accent,
                  inactiveColor: Colors.white.withOpacity(0.16),
                  value: cfg.wirdDisplaySeconds.clamp(4, 60).toDouble(),
                  min: 4,
                  max: 60,
                  divisions: 14,
                  onChanged: (v) => _updateConfig(
                    cfg.copyWith(wirdDisplaySeconds: v.round()),
                  ),
                ),
                Text(
                  'حجم الإشعار والخط والقالب: ${(clampedScale * 100).round()}% (55% عادي - 100% مكبّر)',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5 * effectiveFontScale,
                    color: textPrimary,
                  ),
                ),
                Slider(
                  activeColor: accent,
                  inactiveColor: Colors.white.withOpacity(0.16),
                  value: clampedScale,
                  min: 0.55,
                  max: 1.0,
                  onChanged: (v) => _updateConfig(
                    cfg.copyWith(notifSizeScale: v.clamp(0.55, 1.0)),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: navyField,
                    foregroundColor: textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: BorderSide(color: accent.withOpacity(0.45)),
                    ),
                  ),
                  onPressed: () => widget.onTriggerPrimarySimulation(
                    title: 'إشعار أذكاري • كل $safeInterval دقيقة',
                    body: safeWird,
                    isWird: false,
                    durationSeconds: cfg.wirdDisplaySeconds,
                  ),
                  icon: Icon(Icons.remove_red_eye_rounded, color: accent),
                  label: Text(
                    'محاكاة ظهور الإشعار',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5 * effectiveFontScale,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    side: BorderSide(color: Colors.white.withOpacity(0.18)),
                  ),
                  onPressed: widget.onRequestOverlayPermission,
                  icon: Icon(Icons.layers_rounded, color: accent),
                  label: Text(
                    'صلاحية الظهور فوق التطبيقات',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ==================== إشعار الورد ====================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: navyCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'إشعار الورد اليومي (عداد دائري + لاحقاً)',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 15 * effectiveFontScale,
                    color: accent,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'تفعيل إشعار الورد اليومي في موعده',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5 * effectiveFontScale,
                      color: textPrimary,
                    ),
                  ),
                  value: cfg.wirdAlertEnabled,
                  onChanged: (v) =>
                      _updateConfig(cfg.copyWith(wirdAlertEnabled: v)),
                ),
                const SizedBox(height: 6),

                _labeledBox(
                  label: 'العدد المختار للورد',
                  bg: navyField,
                  borderColor: Colors.white.withOpacity(0.14),
                  fontScale: effectiveFontScale,
                  child: DropdownButton<int>(
                    value: _wirdCountOptions.contains(cfg.wirdTargetCount)
                        ? cfg.wirdTargetCount
                        : _wirdCountOptions[2],
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: navyField,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                    items: _wirdCountOptions
                        .map(
                          (cnt) => DropdownMenuItem<int>(
                            value: cnt,
                            child: Text('$cnt مرة'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _onChangeWirdTarget(cfg, v);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),

                _labeledBox(
                  label: 'مهلة زر "لاحقاً" في إشعار الورد',
                  bg: navyField,
                  borderColor: Colors.white.withOpacity(0.14),
                  fontScale: effectiveFontScale,
                  child: DropdownButton<int>(
                    value: _snoozeOptions.contains(cfg.wirdSnoozeMinutes)
                        ? cfg.wirdSnoozeMinutes
                        : 60,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: navyField,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 14 * effectiveFontScale,
                      color: textPrimary,
                    ),
                    items: _snoozeOptions
                        .map(
                          (m) => DropdownMenuItem<int>(
                            value: m,
                            child: Text(
                              m == 30
                                  ? 'بعد نصف ساعة (30 دقيقة)'
                                  : 'بعد ساعة كاملة (60 دقيقة)',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _updateConfig(cfg.copyWith(wirdSnoozeMinutes: v));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),

                InkWell(
                  onTap: () => _onWirdTapDecrement(cfg),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: navyField,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withOpacity(0.45)),
                    ),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: (36 +
                                  (cfg.wirdRemainingCount /
                                          cfg.wirdTargetCount.clamp(1, 10000)) *
                                      18)
                              .clamp(34.0, 54.0),
                          height: (36 +
                                  (cfg.wirdRemainingCount /
                                          cfg.wirdTargetCount.clamp(1, 10000)) *
                                      18)
                              .clamp(34.0, 54.0),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withOpacity(0.18),
                            border: Border.all(color: accent, width: 1.8),
                          ),
                          child: Text(
                            '${cfg.wirdRemainingCount}',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'المتبقي في الورد: ${cfg.wirdRemainingCount} / ${cfg.wirdTargetCount}',
                                style: TextStyle(
                                  fontFamily: widget.fontFamily,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14 * effectiveFontScale,
                                  color: textPrimary,
                                ),
                              ),
                              Text(
                                'انقر للتسبيح (-1) وتصغير الدائرة',
                                style: TextStyle(
                                  fontFamily: widget.fontFamily,
                                  fontSize: 11.5 * effectiveFontScale,
                                  color: textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'إعادة ضبط العدد',
                          onPressed: () => _onResetWirdCount(cfg),
                          icon: Icon(Icons.refresh_rounded, color: accent),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: textPrimary,
                    side: BorderSide(color: Colors.white.withOpacity(0.18)),
                  ),
                  onPressed: () => _pickTime(
                    initial: cfg.wirdStartTime,
                    onPicked: (t) =>
                        _updateConfig(cfg.copyWith(wirdStartTime: t)),
                  ),
                  icon: Icon(Icons.schedule_rounded, color: accent, size: 18),
                  label: Text(
                    'موعد ظهور الورد يوميًا: ${_formatClock12(cfg.wirdStartTime)}',
                    style: TextStyle(fontFamily: widget.fontFamily),
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  'مهلة بقاء الورد عند ظهوره: ${cfg.wirdDisplaySeconds} ثانية',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13 * effectiveFontScale,
                    color: textPrimary,
                  ),
                ),
                Slider(
                  activeColor: accent,
                  inactiveColor: Colors.white.withOpacity(0.16),
                  value: cfg.wirdDisplaySeconds.clamp(5, 60).toDouble(),
                  min: 5,
                  max: 60,
                  divisions: 11,
                  onChanged: (v) => _updateConfig(
                    cfg.copyWith(wirdDisplaySeconds: v.round()),
                  ),
                ),
                const SizedBox(height: 4),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'اختر ورد اليوم أو أضف ورداً من عندك:',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5 * effectiveFontScale,
                        color: textSecondary,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _openAddCustomWirdDialog,
                      icon: Icon(Icons.add_circle_outline,
                          color: accent, size: 18),
                      label: Text(
                        'إضافة ورد',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          color: accent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                _labeledBox(
                  label: 'الورد المختار',
                  bg: navyField,
                  borderColor: Colors.white.withOpacity(0.14),
                  fontScale: effectiveFontScale,
                  child: DropdownButton<String>(
                    value: safeWird,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    dropdownColor: navyField,
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontSize: 13 * effectiveFontScale,
                      color: textPrimary,
                    ),
                    items: allWirds
                        .map(
                          (w) => DropdownMenuItem<String>(
                            value: w,
                            child: Text(
                              w,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        _updateConfig(cfg.copyWith(selectedWirdText: v));
                      }
                    },
                  ),
                ),
                const SizedBox(height: 10),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  collapsedIconColor: accent,
                  iconColor: accent,
                  title: Text(
                    'ترتيب أوراد اليوم (${allWirds.length})',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 13 * effectiveFontScale,
                      color: textSecondary,
                    ),
                  ),
                  children: [
                    for (int i = 0; i < allWirds.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: navyField,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '${i + 1}. ',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                allWirds[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: widget.fontFamily,
                                  fontSize: 12 * effectiveFontScale,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                Icons.arrow_upward_rounded,
                                size: 17,
                                color: i > 0 ? accent : Colors.white24,
                              ),
                              onPressed: i > 0
                                  ? () {
                                      final nextOrder =
                                          List<String>.from(allWirds);
                                      final item = nextOrder.removeAt(i);
                                      nextOrder.insert(i - 1, item);
                                      _updateConfig(
                                        cfg.copyWith(wirdOrder: nextOrder),
                                      );
                                    }
                                  : null,
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: Icon(
                                Icons.arrow_downward_rounded,
                                size: 17,
                                color: i < allWirds.length - 1
                                    ? accent
                                    : Colors.white24,
                              ),
                              onPressed: i < allWirds.length - 1
                                  ? () {
                                      final nextOrder =
                                          List<String>.from(allWirds);
                                      final item = nextOrder.removeAt(i);
                                      nextOrder.insert(i + 1, item);
                                      _updateConfig(
                                        cfg.copyWith(wirdOrder: nextOrder),
                                      );
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: const Color(0xFF0B1220),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => widget.onTriggerPrimarySimulation(
                    title:
                        'الورد • متبقي ${cfg.wirdRemainingCount} من ${cfg.wirdTargetCount}',
                    body: safeWird,
                    isWird: true,
                    durationSeconds: cfg.wirdDisplaySeconds,
                  ),
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(
                    'محاكاة إشعار الورد الآن',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ==================== التحكم بالأذان ====================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: navyCard,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withOpacity(0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الأذان ومكان الاستماع والمحاكاة',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 15 * effectiveFontScale,
                    color: textPrimary,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'تفعيل الأذان',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      color: textPrimary,
                    ),
                  ),
                  value: _adhanEnabled,
                  onChanged: (v) async {
                    await AdhanNotificationController.setMasterEnabled(v);
                    if (mounted) setState(() => _adhanEnabled = v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: accent,
                  title: Text(
                    'تشغيل صوت الأذان من ملف الأوديو',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      color: textPrimary,
                    ),
                  ),
                  value: _adhanAudioEnabled,
                  onChanged: (v) async {
                    await AdhanNotificationController.setAdhanAudioEnabled(v);
                    if (mounted) setState(() => _adhanAudioEnabled = v);
                  },
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: navyField,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: accent.withOpacity(0.45)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.mosque_rounded, color: accent),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'الموعد القادم: ${nextPrayer.$1}',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
                                fontSize: 14 * effectiveFontScale,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              'الوقت: ${_formatClock12(nextPrayer.$2)} • ${nextPrayer.$3}',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontSize: 12 * effectiveFontScale,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: AdhanAudioRegistry.fivePrayers.map((p) {
                    final activePrayer = !_disabledPrayers.contains(p);
                    return FilterChip(
                      label: Text(
                        p,
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          color: activePrayer ? navyBg : textSecondary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      selected: activePrayer,
                      selectedColor: accent,
                      backgroundColor: navyField,
                      onSelected: (sel) async {
                        await AdhanNotificationController.setPrayerEnabled(
                          p,
                          sel,
                        );
                        final d = await AdhanNotificationController
                            .getDisabledPrayers();
                        if (mounted) setState(() => _disabledPrayers = d);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: navyField,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _playingAdhanAudio
                                ? Icons.graphic_eq_rounded
                                : Icons.audiotrack_rounded,
                            color: accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _playingAdhanAudio
                                  ? 'يشتغل الآن: $_activeAdhanSourceLabel'
                                  : 'ملف الأذان: $_activeAdhanSourceLabel',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontSize: 12 * effectiveFontScale,
                                color: textPrimary,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _playingAdhanAudio
                                  ? Colors.red.shade700
                                  : accent,
                              foregroundColor: _playingAdhanAudio
                                  ? Colors.white
                                  : const Color(0xFF0B1220),
                            ),
                            onPressed: () => _toggleAdhanAudioFromAssets(
                                simulateAlert: false),
                            icon: Icon(
                              _playingAdhanAudio
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(_playingAdhanAudio ? 'إيقاف' : 'تشغيل'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(color: accent.withOpacity(0.55)),
                        ),
                        onPressed: () =>
                            _toggleAdhanAudioFromAssets(simulateAlert: true),
                        icon: const Icon(Icons.notifications_active_rounded),
                        label: Text(
                          'محاكاة تشغيل الأذان (${nextPrayer.$1})',
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _labeledBox({
    required String label,
    required Color bg,
    required Color borderColor,
    required double fontScale,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontSize: 11.5 * fontScale,
              color: const Color(0xFF9FB0C9),
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _swatchRow({
    required String label,
    required List<int> swatches,
    required int selected,
    required Color accent,
    required double fontScale,
    required ValueChanged<int> onPick,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1D2B45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.14)),
      ),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontSize: 12.5 * fontScale,
              fontWeight: FontWeight.bold,
              color: const Color(0xFFF3F6FB),
            ),
          ),
          const Spacer(),
          for (final hex in swatches) ...[
            GestureDetector(
              onTap: () => onPick(hex),
              child: Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: hex == 0 ? Colors.transparent : Color(hex),
                  gradient: hex == 0
                      ? const LinearGradient(
                          colors: [
                            Color(0xFFE11D48),
                            Color(0xFF0D9488),
                            Color(0xFFD97706),
                          ],
                        )
                      : null,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected == hex ? accent : Colors.white54,
                    width: selected == hex ? 2.4 : 1.0,
                  ),
                ),
                child: selected == hex
                    ? Icon(
                        Icons.check,
                        size: 13,
                        color: hex != 0 && Color(hex).computeLuminance() > 0.5
                            ? Colors.black
                            : Colors.white,
                      )
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
