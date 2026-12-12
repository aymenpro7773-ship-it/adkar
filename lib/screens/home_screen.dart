import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/adhan_service.dart';
import '../services/azkari_hub_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import 'settings_screen.dart';
import 'tabs/adhkar_tab.dart';
import 'tabs/notification_tab.dart';
import 'tabs/qibla_tab.dart';
import 'tabs/settings_tab.dart';
import 'tabs/tasbih_tab.dart';
import 'tabs/today_tab.dart';

class _PrimaryAlertBannerData {
  final String title;
  final String body;
  final bool isWird;
  final int remainingWird;
  final int targetWird;
  final int durationSeconds;
  final bool isMorningEveningCircle;
  final bool isEvening;
  final bool isFriday;
  final String audioAsset;
  final String circleLabel;

  const _PrimaryAlertBannerData({
    required this.title,
    required this.body,
    required this.isWird,
    required this.durationSeconds,
    this.remainingWird = 0,
    this.targetWird = 100,
    this.isMorningEveningCircle = false,
    this.isEvening = false,
    this.isFriday = false,
    this.audioAsset = '',
    this.circleLabel = '',
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const MethodChannel _overlayChannel =
      MethodChannel('muslim_adhkar/overlay_channel');

  int _tabIndex = 0;
  int _adhkarSectionIndex = 0;

  AppSettingsState _appSettings = const AppSettingsState();
  NotificationConfigState _notifConfig = const NotificationConfigState();

  Map<String, int> _stats = const {
    'adhkarCompleted': 0,
    'tasbihCount': 0,
    'wirdCompleted': 0,
    'storiesRead': 0,
    'activeDays': 1,
  };

  _PrimaryAlertBannerData? _primaryAlert;
  Timer? _alertAutoHideTimer;
  Timer? _periodicReminderTimer;
  Timer? _periodWatchTimer;
  Timer? _alertHighlightTimer;
  Timer? _circleProgressTimer;
  int _alertHighlightChars = 0;
  double _circleAudioProgress = 0.0;
  String? _lastTriggeredMorningDayKey;
  String? _lastTriggeredEveningDayKey;
  String? _lastTriggeredFridayDayKey;

  ({
    String title,
    String message,
    String actionLabel,
    IconData icon,
    Future<void> Function() onAction,
  })? _cloudPrompt;

  StreamSubscription<AdhanAlertPayload?>? _adhanSub;
  StreamSubscription? _historySub;
  StreamSubscription<ExternalAudioSession?>? _audioSub;
  ExternalAudioSession? _audioSession;
  AdhanAlertPayload? _activeAdhanPayload;

  @override
  void initState() {
    super.initState();
    _overlayChannel.setMethodCallHandler((call) async {
      if (call.method == 'openAdhkarSection' && mounted) {
        final args = call.arguments as Map<dynamic, dynamic>?;
        final category = (args?['categoryIndex'] as num?)?.toInt() ?? 0;
        setState(() {
          _adhkarSectionIndex = category.clamp(0, 20);
          _tabIndex = 1;
        });
      } else if (call.method == 'overlayPermissionGranted') {
        await NotificationService.rescheduleAll();
        if (mounted) {
          setState(() => _cloudPrompt = null);
          unawaited(_promptForCriticalPermissions());
        }
      }
    });
    _suppressBlackBar();
    _refreshStats();
    _reschedulePeriodicAlert();
    _startMorningEveningWatch();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _consumePendingSection();
      Future<void>.delayed(const Duration(milliseconds: 550), () {
        if (mounted) _showStartupMessages();
      });
    });

    _activeAdhanPayload = AdhanNotificationController.currentAlert;
    _adhanSub = AdhanNotificationController.activeAlertStream.listen((payload) {
      if (!mounted) return;
      if (!_appSettings.adhanNotificationEnabled && payload != null) {
        AdhanNotificationController.dismissActiveAlert(stopAudio: true);
        return;
      }
      setState(() => _activeAdhanPayload = payload);
    });

    _audioSession = NotificationService.currentAudioSession;
    _audioSub = NotificationService.audioSessionStream.listen((session) {
      if (!mounted) return;
      setState(() => _audioSession = session);
      _syncCircleProgressPolling();
    });

    _historySub = AzkariHubService.historyStream.listen((_) {
      _refreshStats();
    });

    AdhanNotificationController.startBackgroundWatch(
      loadPrayerTimesFn: _loadPrayerSlots,
    );
  }

  Future<void> _consumePendingSection() async {
    try {
      final idx =
          await _overlayChannel.invokeMethod<int>('consumePendingSection') ??
              -1;
      if (idx >= 0 && mounted) {
        setState(() {
          _adhkarSectionIndex = idx.clamp(0, 20);
          _tabIndex = 1;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _alertAutoHideTimer?.cancel();
    _periodicReminderTimer?.cancel();
    _periodWatchTimer?.cancel();
    _alertHighlightTimer?.cancel();
    _circleProgressTimer?.cancel();
    _adhanSub?.cancel();
    _audioSub?.cancel();
    _historySub?.cancel();
    super.dispose();
  }

  Future<String> _nextRotatingDhikr() async {
    return NotificationService.getNextMyNotificationDhikr();
  }

  void _startMorningEveningWatch() {
    _periodWatchTimer?.cancel();
    _periodWatchTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final dayKey = '${now.year}-${now.month}-${now.day}';

      final mTime = _appSettings.morningAdhkarTime;
      if (now.hour == mTime.hour &&
          now.minute == mTime.minute &&
          _lastTriggeredMorningDayKey != dayKey) {
        _lastTriggeredMorningDayKey = dayKey;
        showMorningAdhkarCircleAlert();
      }

      final eTime = _appSettings.eveningAdhkarTime;
      if (now.hour == eTime.hour &&
          now.minute == eTime.minute &&
          _lastTriggeredEveningDayKey != dayKey) {
        _lastTriggeredEveningDayKey = dayKey;
        showEveningAdhkarCircleAlert();
      }

      if (now.weekday == DateTime.friday &&
          now.hour == 8 &&
          now.minute == 0 &&
          _lastTriggeredFridayDayKey != dayKey) {
        _lastTriggeredFridayDayKey = dayKey;
        showFridayAdhkarCircleAlert();
      }
    });
  }

  void _syncCircleProgressPolling() {
    _circleProgressTimer?.cancel();
    if (_primaryAlert?.isMorningEveningCircle != true) {
      if (_circleAudioProgress != 0.0 && mounted) {
        setState(() => _circleAudioProgress = 0.0);
      }
      return;
    }
    _circleProgressTimer =
        Timer.periodic(const Duration(milliseconds: 500), (_) async {
      if (!mounted || _primaryAlert?.isMorningEveningCircle != true) {
        _circleProgressTimer?.cancel();
        return;
      }
      final snap = await NotificationService.getAudioProgress();
      if (!mounted) return;
      if (snap != null) {
        final pos = snap['positionMs'] ?? 0;
        final dur = snap['durationMs'] ?? 0;
        final nextFrac = dur > 0 ? (pos / dur).clamp(0.0, 1.0) : 0.0;
        if ((nextFrac - _circleAudioProgress).abs() > 0.005) {
          setState(() => _circleAudioProgress = nextFrac);
        }
      } else if (_circleAudioProgress != 0.0) {
        setState(() => _circleAudioProgress = 0.0);
      }
    });
  }

  void _startAlertProgressiveHighlight(String body) {
    _alertHighlightTimer?.cancel();
    _alertHighlightChars = 0;
    if (!_notifConfig.progressiveHighlightEnabled || body.isEmpty) {
      return;
    }
    final len = body.length.clamp(1, 220);
    int step = 0;
    _alertHighlightTimer =
        Timer.periodic(const Duration(milliseconds: 95), (timer) {
      if (!mounted ||
          _primaryAlert == null ||
          !_notifConfig.progressiveHighlightEnabled) {
        timer.cancel();
        return;
      }
      step++;
      if (step <= len) {
        setState(() => _alertHighlightChars = step);
      } else if (step <= len + 7) {
        // تثبيت لحظي بعد الاكتمال قبل العودة للون الأصلي
      } else {
        timer.cancel();
        setState(() => _alertHighlightChars = 0);
      }
    });
  }

  void _armAlertAutoHide(int durationSeconds) {
    _alertAutoHideTimer?.cancel();
    final safeSeconds = durationSeconds.clamp(4, 180);
    _alertAutoHideTimer = Timer(Duration(seconds: safeSeconds), () {
      if (mounted) {
        _alertHighlightTimer?.cancel();
        setState(() {
          _primaryAlert = null;
          _alertHighlightChars = 0;
        });
      }
    });
  }

  void showMorningAdhkarCircleAlert({int durationSeconds = 45}) {
    if (!mounted) return;
    if (_appSettings.notifVibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_appSettings.notifSoundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }
    setState(() {
      _circleAudioProgress = 0.0;
      _primaryAlert = _PrimaryAlertBannerData(
        title: 'أذكار الصباح',
        body: '',
        isWird: false,
        durationSeconds: durationSeconds,
        isMorningEveningCircle: true,
        isEvening: false,
        isFriday: false,
        audioAsset: 'audio/morning_adhkar.mp3',
        circleLabel: 'أذكار الصباح',
      );
    });
    _syncCircleProgressPolling();
  }

  void showEveningAdhkarCircleAlert({int durationSeconds = 45}) {
    if (!mounted) return;
    if (_appSettings.notifVibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_appSettings.notifSoundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }
    setState(() {
      _circleAudioProgress = 0.0;
      _primaryAlert = _PrimaryAlertBannerData(
        title: 'أذكار المساء',
        body: '',
        isWird: false,
        durationSeconds: durationSeconds,
        isMorningEveningCircle: true,
        isEvening: true,
        isFriday: false,
        audioAsset: 'audio/evening_adhkar.mp3',
        circleLabel: 'أذكار المساء',
      );
    });
    _syncCircleProgressPolling();
  }

  void showFridayAdhkarCircleAlert({int durationSeconds = 60}) {
    if (!mounted) return;
    if (_appSettings.notifVibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_appSettings.notifSoundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }
    setState(() {
      _circleAudioProgress = 0.0;
      _primaryAlert = _PrimaryAlertBannerData(
        title: 'يوم الجمعة',
        body: '',
        isWird: false,
        durationSeconds: durationSeconds,
        isMorningEveningCircle: true,
        isEvening: false,
        isFriday: true,
        audioAsset: 'audio/kahf_dibrov.mp3',
        circleLabel: 'سورة الكهف والجمعة',
      );
    });
    _syncCircleProgressPolling();
  }

  Future<void> _suppressBlackBar() async {
    for (final method in const [
      'hideFloatingDhikr',
      'hideOverlay',
      'stopOverlayService',
    ]) {
      try {
        await _overlayChannel.invokeMethod(method);
      } catch (_) {}
    }
  }

  Future<List<PrayerSlot>> _loadPrayerSlots() async {
    final map = await AzkariHubService.loadPrayerTimes();
    final entries = <PrayerSlot>[];
    if (map is Map) {
      map.forEach((k, v) {
        if (v is TimeOfDay) {
          entries.add(PrayerSlot(k.toString(), v));
        }
      });
    }
    return entries;
  }

  int _readInt(Map<dynamic, dynamic>? map, String key, int fallback) {
    if (map == null) return fallback;
    final dynamic value = map[key];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  Future<void> _refreshStats() async {
    final total = await AzkariHubService.getTotalStats();
    final tasbih = await AzkariHubService.getTasbihCount();
    await AdhanNotificationController.syncAndCheckPrayers(
      loadPrayerTimesFn: _loadPrayerSlots,
    );
    if (!mounted) return;
    final Map<dynamic, dynamic>? totalMap = total is Map ? total : null;
    final int fromHistory = _readInt(totalMap, 'tasbihCount', 0);
    final int tasbihInt = tasbih is int ? tasbih : 0;
    final Map<String, int> safeStats = {
      'adhkarCompleted': _readInt(totalMap, 'adhkarCompleted', 0),
      'tasbihCount': fromHistory > tasbihInt ? fromHistory : tasbihInt,
      'wirdCompleted': _readInt(totalMap, 'wirdCompleted', 0),
      'storiesRead': _readInt(totalMap, 'storiesRead', 0),
      'activeDays': _readInt(totalMap, 'activeDays', 1),
    };
    setState(() {
      _stats = safeStats;
    });
  }

  void _reschedulePeriodicAlert() {
    _periodicReminderTimer?.cancel();
    if (!_notifConfig.notifEnabled) return;

    final intervalMins = _notifConfig.intervalMinutes.clamp(5, 180);
    _periodicReminderTimer = Timer.periodic(
      Duration(minutes: intervalMins),
      (_) async {
        if (!mounted) return;
        final prefs = await SharedPreferences.getInstance();
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        final lastMs = prefs.getInt('azkari_last_periodic_ms_v1') ?? 0;
        if (lastMs > 0 && (nowMs - lastMs) < 45000) {
          return;
        }
        await prefs.setInt('azkari_last_periodic_ms_v1', nowMs);
        final dhikr = await _nextRotatingDhikr();
        if (!mounted) return;
        await _showPrimaryAlert(
          title: '',
          body: dhikr,
          isWird: false,
          durationSeconds: _notifConfig.wirdDisplaySeconds,
          isSimulation: false,
        );
      },
    );
  }

  Future<void> _showPrimaryAlert({
    required String title,
    required String body,
    required bool isWird,
    required int durationSeconds,
    bool isSimulation = true,
  }) async {
    await _suppressBlackBar();

    if (_appSettings.notifVibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (_appSettings.notifSoundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }

    final bool cleanPeriodic = !isWird;
    final String resolvedBody = cleanPeriodic
        ? (body.trim().isNotEmpty ? body : await _nextRotatingDhikr())
        : body;

    int remainingWird = _notifConfig.wirdTargetCount.clamp(1, 10000);
    int targetWird = _notifConfig.wirdTargetCount.clamp(1, 10000);
    if (isWird) {
      final wirdState =
          await NotificationService.ensureWirdCountdownInitialized();
      remainingWird = wirdState.remainingCount;
      targetWird = wirdState.targetCount;
    }

    bool shownNative = false;
    try {
      shownNative = await _overlayChannel.invokeMethod<bool>(
            'showSmallNotification',
            {
              'title': cleanPeriodic ? '' : title,
              'body': resolvedBody,
              'isCompact': true,
              'style': 'compact',
              'shapeIndex': _notifConfig.shapeIndex,
              'placement': _notifConfig.placement,
              'sideAlignment': _notifConfig.sideAlignment,
              'colorName': _notifConfig.colorName,
              'iconShapeName': _notifConfig.iconShapeName,
              'fontFamily': _notifConfig.alertFontFamily,
              'templateColor': _notifConfig.templateColorValue,
              'textColor': _notifConfig.textColorValue,
              'iconColor': _notifConfig.iconColorValue,
              'sizeScale': computeBalancedAlertScale(_notifConfig.notifSizeScale),
              'decoration': _notifConfig.notifDecoration,
              'progressiveHighlight':
                  _notifConfig.progressiveHighlightEnabled,
              'isWird': isWird,
              'cleanDhikrOnly': cleanPeriodic,
              'allowLater': isWird,
              'snoozeMinutes': _notifConfig.wirdSnoozeMinutes,
              'durationSeconds': durationSeconds,
              'soundEnabled': _appSettings.notifSoundEnabled,
              'vibrationEnabled': _appSettings.notifVibrationEnabled,
            },
          ) ??
          false;
    } catch (_) {}

    if (!mounted) return;
    // إذا رسمت النافذة العائمة فوق التطبيقات الإشعار بالفعل فلا نكرر بطاقة ثانية فوقه
    if (shownNative && !isSimulation) {
      return;
    }
    setState(() {
      _primaryAlert = _PrimaryAlertBannerData(
        title: isWird ? 'ورد اليوم' : '',
        body: resolvedBody,
        isWird: isWird,
        remainingWird: remainingWird,
        targetWird: targetWird,
        durationSeconds: durationSeconds,
      );
    });
    if (!isWird) {
      _startAlertProgressiveHighlight(resolvedBody);
      _armAlertAutoHide(durationSeconds);
    } else {
      _startAlertProgressiveHighlight(resolvedBody);
    }
  }

  Future<void> _requestOverlayAccess() async {
    try {
      await _overlayChannel.invokeMethod('requestOverlayPermission');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'افتح إعدادات الهاتف > التطبيقات > أذكاري > الظهور فوق التطبيقات',
          ),
        ),
      );
    }
  }

  Future<void> _requestExactAlarmAccess() async {
    try {
      await _overlayChannel.invokeMethod('requestExactAlarmPermission');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('تعذر فتح إعدادات المنبه الدقيق لهذا التطبيق.')),
      );
    }
  }

  Future<void> _promptForCriticalPermissions() async {
    if (!mounted || defaultTargetPlatform != TargetPlatform.android) return;
    bool hasPermission = false;
    try {
      hasPermission =
          await _overlayChannel.invokeMethod<bool>('hasOverlayPermission') ??
              false;
    } catch (_) {
      return;
    }
    if (!mounted) return;
    if (!hasPermission) {
      setState(() {
        _cloudPrompt = (
          title: 'الظهور فوق التطبيقات',
          message:
              'فعّل الظهور فوق التطبيقات لتظهر الأذكار والمشغّل الدائري بسلاسة فوق الشاشة.',
          actionLabel: 'تفعيل الآن',
          icon: Icons.layers_rounded,
          onAction: () async {
            setState(() => _cloudPrompt = null);
            await _requestOverlayAccess();
          },
        );
      });
      return;
    }

    bool hasExactAlarm = true;
    try {
      hasExactAlarm =
          await _overlayChannel.invokeMethod<bool>('hasExactAlarmPermission') ??
              false;
    } catch (_) {
      return;
    }
    if (!hasExactAlarm && mounted) {
      setState(() {
        _cloudPrompt = (
          title: 'دقة مواقيت الأذكار والأذان',
          message:
              'السماح بالمنبهات الدقيقة يضمن وصول الأذان والأذكار في وقتها تماماً دون تأخير.',
          actionLabel: 'تفعيل الدقة',
          icon: Icons.alarm_on_rounded,
          onAction: () async {
            setState(() => _cloudPrompt = null);
            await _requestExactAlarmAccess();
          },
        );
      });
      return;
    }

    bool ignoringBattery = true;
    try {
      ignoringBattery = await _overlayChannel
              .invokeMethod<bool>('isIgnoringBatteryOptimizations') ??
          true;
    } catch (_) {}
    if (!ignoringBattery && mounted) {
      setState(() {
        _cloudPrompt = (
          title: 'استمرارية العمل في الخلفية',
          message:
              'استثنِ التطبيق من توفير البطارية لتستمر الأذكار والأذان في الخلفية بهدوء وموثوقية.',
          actionLabel: 'سماح',
          icon: Icons.cloud_done_rounded,
          onAction: () async {
            setState(() => _cloudPrompt = null);
            try {
              await _overlayChannel
                  .invokeMethod('requestIgnoreBatteryOptimizations');
            } catch (_) {}
          },
        );
      });
    } else if (mounted && _cloudPrompt != null) {
      setState(() => _cloudPrompt = null);
    }
  }

  Future<void> _showStartupMessages() async {
    if (!mounted) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('azkari_first_launch_welcome_shown') != true) {
        await prefs.setBool('azkari_first_launch_welcome_shown', true);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (dialogContext) => Directionality(
            textDirection: TextDirection.rtl,
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Color(0xFFFFFDF8),
                      Color(0xFFF3FBF8),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: const Color(0xFFD9B25F),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0F766E).withOpacity(0.22),
                      blurRadius: 26,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F766E), Color(0xFF14B8A6)],
                        ),
                        border: Border.all(
                          color: const Color(0xFFFDE68A),
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF14B8A6).withOpacity(0.32),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.nights_stay_rounded,
                        color: Color(0xFFFFFBEB),
                        size: 32,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'رسالة التطبيق',
                      textAlign: TextAlign.center,
                      style: AppTheme.resolveFontStyle(
                        _appSettings.fontFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F766E),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFF99F6E4),
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        'تم إنشاء التطبيق لسبب وحيد وهو الوضع الذي نحن فيه ولن ينتهي إلا بذكر الله والاستغفار والتعلق بالله، وما كان الله معذبهم وهم يستغفرون، ولن يستطيع كائن من كان أن يرفع ضرنا ويكشف كربنا إلا الله، والله ولي التوفيق.',
                        textAlign: TextAlign.center,
                        style: AppTheme.resolveFontStyle(
                          _appSettings.fontFamily,
                          fontSize: 15,
                          height: 1.65,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF132A22),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 2,
                        ),
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.check_circle_outline_rounded),
                        label: Text(
                          'متابعة بذكر الله',
                          style: AppTheme.resolveFontStyle(
                            _appSettings.fontFamily,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    } catch (_) {}
    if (mounted) await _promptForCriticalPermissions();
  }

  Color _resolveAccentColor(bool isDark) {
    switch (_notifConfig.colorName) {
      case 'زمردي':
        return isDark ? AppColors.darkPrimary : AppColors.primaryEmerald;
      case 'فيروزي':
        return const Color(0xFF14B8A6);
      case 'كحلي':
        return const Color(0xFF3B82F6);
      case 'ذهبي':
      default:
        return isDark ? AppColors.darkGold : AppColors.warmGold;
    }
  }

  TextStyle _resolveAlertBodyStyle(double fontSize, Color color) {
    return AppTheme.resolveFontStyle(
      _notifConfig.alertFontFamily,
      fontSize: fontSize,
      height: 1.35,
      color: color,
      fontWeight: FontWeight.w600,
    );
  }

  Widget _buildMorningEveningCircleAlert(_PrimaryAlertBannerData alert) {
    final bool evening = alert.isEvening;
    final bool friday = alert.isFriday;
    final Color neonColor = friday
        ? const Color(0xFF10B981)
        : (evening ? const Color(0xFF38BDF8) : const Color(0xFF00F5D4));
    final String label = alert.circleLabel.isNotEmpty
        ? alert.circleLabel
        : (friday
            ? 'الجمعة والكهف'
            : (evening ? 'أذكار المساء' : 'أذكار الصباح'));
    final String trackId = friday
        ? 'friday_kahf_circle'
        : (evening ? 'evening_circle' : 'morning_circle');
    final String resolvedAsset = alert.audioAsset.isNotEmpty
        ? alert.audioAsset
        : (friday
            ? 'audio/kahf_dibrov.mp3'
            : (evening
                ? 'audio/evening_adhkar.mp3'
                : 'audio/morning_adhkar.mp3'));
    final bool thisPlaying =
        _audioSession?.id == trackId && _audioSession?.isPlaying == true;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xEE0B1220),
            boxShadow: [
              BoxShadow(
                color: neonColor.withOpacity(0.50),
                blurRadius: 18,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: CircularProgressIndicator(
                  value: _circleAudioProgress.clamp(0.0, 1.0),
                  strokeWidth: 4.5,
                  backgroundColor: neonColor.withOpacity(0.22),
                  valueColor: AlwaysStoppedAnimation<Color>(neonColor),
                ),
              ),
              InkWell(
                onTap: () async {
                  if (_audioSession?.id == trackId) {
                    await NotificationService.pauseOrResumeAudioTrack();
                  } else {
                    await NotificationService.playAudioTrack(
                      id: trackId,
                      title: label,
                      assetPath: resolvedAsset,
                    );
                  }
                },
                customBorder: const CircleBorder(),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: neonColor,
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: neonColor.withOpacity(0.55),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Icon(
                    thisPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: const Color(0xFF07111E),
                    size: 32,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () {
            _alertAutoHideTimer?.cancel();
            _circleProgressTimer?.cancel();
            setState(() {
              _primaryAlert = null;
              _adhkarSectionIndex = friday ? 5 : (evening ? 2 : 1);
              _tabIndex = 1;
            });
          },
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xEE0B1220),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: neonColor, width: 1.2),
            ),
            child: Text(
              label,
              style: AppTheme.resolveFontStyle(
                _appSettings.fontFamily,
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: neonColor,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () {
            _alertAutoHideTimer?.cancel();
            _circleProgressTimer?.cancel();
            setState(() => _primaryAlert = null);
          },
          customBorder: const CircleBorder(),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xEE0B1220),
              shape: BoxShape.circle,
              border: Border.all(color: neonColor, width: 1.2),
            ),
            child: const Icon(
              Icons.close_rounded,
              size: 16,
              color: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPrimarySelectedAlertWidget(_PrimaryAlertBannerData alert) {
    if (alert.isMorningEveningCircle) {
      return _buildMorningEveningCircleAlert(alert);
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _resolveAccentColor(isDark);
    final customSurf = Color(_notifConfig.templateColorValue);
    final customInk = Color(_notifConfig.textColorValue);
    final customIcon = Color(_notifConfig.iconColorValue);

    if (alert.isWird) {
      return WirdAlertCardWidget(
        wirdText: alert.body,
        remainingCount: alert.remainingWird,
        targetCount: alert.targetWird,
        fontFamily: _notifConfig.alertFontFamily,
        fontScale: _appSettings.appFontScale,
        accentColor: accent,
        surfaceColor: customSurf,
        textColor: customInk,
        iconColor: customIcon,
        snoozeMinutes: _notifConfig.wirdSnoozeMinutes,
        onLater: () async {
          await NotificationService.snoozeWirdReminder(
            minutes: _notifConfig.wirdSnoozeMinutes,
          );
          if (!mounted) return;
          setState(() => _primaryAlert = null);
        },
        onDecrement: () async {
          final completed = (alert.remainingWird) <= 1;
          final updated =
              await NotificationService.ensureWirdCountdownInitialized();
          if (!mounted) return;
          if (completed) {
            await AzkariHubService.recordWirdCompleted(delta: 1);
            await _refreshStats();
          }
          setState(() {
            _primaryAlert = _primaryAlert?.copyWith(
              body: updated.text,
              remainingWird: updated.remainingCount,
              targetWird: updated.targetCount,
            );
          });
        },
        onClose: () {
          _alertAutoHideTimer?.cancel();
          setState(() => _primaryAlert = null);
        },
      );
    }

    final s = computeBalancedAlertScale(_notifConfig.notifSizeScale);
    final idx = _notifConfig.shapeIndex.clamp(0, 4);
    final dec = _notifConfig.notifDecoration;

    BorderRadius radius;
    switch (idx) {
      case 0:
        radius = BorderRadius.circular(28);
        break;
      case 1:
        radius = BorderRadius.circular(32);
        break;
      case 2:
        radius = BorderRadius.circular(14);
        break;
      case 3:
        radius = const BorderRadius.vertical(
          top: Radius.circular(6),
          bottom: Radius.circular(22),
        );
        break;
      case 4:
      default:
        radius = BorderRadius.circular(20);
        break;
    }

    final double hPad = (12.0 * s).clamp(8.0, 18.0);
    final double vPad = (8.0 * s).clamp(6.0, 14.0);
    final double maxCardWidth = (idx == 0 ? 240.0 : 300.0) * s;
    final double bodyFontSize = computeBalancedAlertFontSize(
      baseSize: idx == 4 ? 13.0 : 12.5,
      alertScale: _notifConfig.notifSizeScale,
      appFontScale: _appSettings.appFontScale,
    );

    return GestureDetector(
      onTap: () {
        _alertAutoHideTimer?.cancel();
        setState(() => _primaryAlert = null);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (idx == 4) ...[
            Container(width: 2.5, height: 22, color: accent),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
          ],
          Material(
            elevation: 8,
            color: Colors.transparent,
            borderRadius: radius,
            child: Container(
              constraints:
                  BoxConstraints(maxWidth: maxCardWidth.clamp(190.0, 390.0)),
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
              decoration: BoxDecoration(
                color: customSurf,
                borderRadius: radius,
                border: Border.all(
                  color: accent,
                  width: dec ? 1.8 : 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accent.withOpacity(dec ? 0.24 : 0.12),
                    blurRadius: dec ? 12 : 6,
                    spreadRadius: 0,
                  ),
                ],
              ),
              child: _notifConfig.progressiveHighlightEnabled &&
                      _alertHighlightChars > 0
                  ? RichText(
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: _resolveAlertBodyStyle(bodyFontSize, customInk),
                        children: [
                          TextSpan(
                            text: alert.body.substring(
                              0,
                              _alertHighlightChars.clamp(0, alert.body.length),
                            ),
                            style: const TextStyle(color: Color(0xFFEF4444)),
                          ),
                          TextSpan(
                            text: alert.body.substring(
                              _alertHighlightChars.clamp(0, alert.body.length),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Text(
                      alert.body,
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: _resolveAlertBodyStyle(bodyFontSize, customInk),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  ThemeData _buildAppTheme(BuildContext context) {
    final platformDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final useDark = _appSettings.themeMode == 'dark' ||
        (_appSettings.themeMode == 'system' && platformDark);

    final scale = _appSettings.appFontScale.clamp(0.8, 1.45);
    final base = useDark
        ? AppTheme.darkTheme(scale, fontFamily: _appSettings.fontFamily)
        : AppTheme.lightTheme(scale, fontFamily: _appSettings.fontFamily);

    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: _resolveAccentColor(useDark),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = _buildAppTheme(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final cardColor = theme.cardColor;
    final bgColor = theme.scaffoldBackgroundColor;

    final tabs = <Widget>[
      TodayTab(
        stats: _stats,
        fontFamily: _appSettings.fontFamily,
        appFontScale: _appSettings.appFontScale,
        largeTextScale: _appSettings.largeTextScale,
        smallTextScale: _appSettings.smallTextScale,
        showOrnamentation: _appSettings.showOrnamentation,
        onOpenAdhkarSection: (idx) {
          setState(() {
            _adhkarSectionIndex = idx;
            _tabIndex = 1;
          });
        },
        onOpenTasbih: () => setState(() => _tabIndex = 2),
        onOpenQibla: () => setState(() => _tabIndex = 3),
        onOpenNotif: () => setState(() => _tabIndex = 4),
        onStoryRead: () async {
          await AzkariHubService.recordDailyActivity(storiesDelta: 1);
          await _refreshStats();
        },
      ),
      AdhkarTab(
        initialCategoryIndex: _adhkarSectionIndex,
        fontFamily: _appSettings.fontFamily,
        appFontScale: _appSettings.appFontScale,
        onDhikrDone: () async {
          await AzkariHubService.recordDailyActivity(adhkarDelta: 1);
          await _refreshStats();
        },
      ),
      TasbihTab(
        fontFamily: _appSettings.fontFamily,
        appFontScale: _appSettings.appFontScale,
        onTasbihUpdated: (_) => _refreshStats(),
      ),
      QiblaTab(
        fontFamily: _appSettings.fontFamily,
        appFontScale: _appSettings.appFontScale,
        isActive: _tabIndex == 3,
      ),
      NotificationTab(
        fontFamily: _appSettings.fontFamily,
        appFontScale: _appSettings.appFontScale,
        config: _notifConfig,
        onConfigChanged: (nextCfg) {
          setState(() => _notifConfig = nextCfg);
          _reschedulePeriodicAlert();
          AdhanNotificationController.syncAndCheckPrayers(
            loadPrayerTimesFn: _loadPrayerSlots,
          );
        },
        onTriggerPrimarySimulation: ({
          required String title,
          required String body,
          required bool isWird,
          required int durationSeconds,
        }) {
          _showPrimaryAlert(
            title: title,
            body: body,
            isWird: isWird,
            durationSeconds: durationSeconds,
          );
        },
        onRequestOverlayPermission: _requestOverlayAccess,
      ),
      SettingsTab(
        state: _appSettings,
        onStateChanged: (nextState) async {
          setState(() {
            _appSettings = nextState;
            _lastTriggeredMorningDayKey = null;
            _lastTriggeredEveningDayKey = null;
          });
          _startMorningEveningWatch();
          if (!nextState.adhanNotificationEnabled) {
            await AdhanNotificationController.dismissActiveAlert(
                stopAudio: true);
          } else {
            await AdhanNotificationController.syncAndCheckPrayers(
              loadPrayerTimesFn: _loadPrayerSlots,
            );
          }
        },
        onOpenDetailedSettings: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()),
          ).then((_) => _refreshStats());
        },
      ),
    ];

    double alignY = 0.0;
    if (_notifConfig.placement == 'أعلى الشاشة') {
      alignY = -0.85;
    } else if (_notifConfig.placement == 'أسفل الشاشة') {
      alignY = 0.85;
    }
    double alignX = 0.0;
    if (_notifConfig.sideAlignment == 'يمين') {
      alignX = 0.85;
    } else if (_notifConfig.sideAlignment == 'يسار') {
      alignX = -0.85;
    }
    final Alignment alertAlignment =
        (_primaryAlert?.isMorningEveningCircle == true)
            ? (_notifConfig.sideAlignment == 'يسار'
                ? Alignment.centerLeft
                : Alignment.centerRight)
            : Alignment(alignX, alignY);

    return Theme(
      data: theme,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          fontFamily: _appSettings.fontFamily,
          fontSize: 14 * _appSettings.appFontScale,
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: bgColor,
            appBar: AppBar(
              elevation: 0,
              backgroundColor: isDark ? const Color(0xFF0E1626) : primary,
              foregroundColor: Colors.white,
              title: Text(
                'أذكاري',
                style: TextStyle(
                  fontFamily: _appSettings.fontFamily,
                  fontWeight: FontWeight.bold,
                  fontSize: 19 *
                      _appSettings.appFontScale *
                      _appSettings.largeTextScale,
                ),
              ),
              actions: [
                IconButton(
                  tooltip: 'القبلة',
                  icon: const Icon(Icons.explore_outlined),
                  onPressed: () => setState(() => _tabIndex = 3),
                ),
                IconButton(
                  tooltip: 'الإشعار',
                  icon: const Icon(Icons.notifications_none_rounded),
                  onPressed: () => setState(() => _tabIndex = 4),
                ),
              ],
            ),
            body: Stack(
              children: [
                IndexedStack(
                  index: _tabIndex,
                  children: tabs,
                ),
                if (_activeAdhanPayload != null &&
                    _appSettings.adhanNotificationEnabled)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: AdhanBannerCard(
                      alert: _activeAdhanPayload!,
                      onDismissOnly: () =>
                          AdhanNotificationController.dismissActiveAlert(
                        stopAudio: true,
                      ),
                      onDisablePrayer: () => AdhanNotificationController
                          .disableThisPrayerFromAlert(
                        _activeAdhanPayload!.prayerName,
                      ),
                      onOpenTasbihOrDhikr: () async {
                        await AdhanNotificationController.dismissActiveAlert(
                          stopAudio: true,
                        );
                        if (mounted) {
                          setState(() {
                            _adhkarSectionIndex = 6;
                            _tabIndex = 1;
                          });
                        }
                      },
                    ),
                  ),
                if (_cloudPrompt != null)
                  Positioned(
                    top: 10,
                    left: 14,
                    right: 14,
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: [
                              Color(0xFFFFFFFF),
                              Color(0xFFECFDF5),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: const Color(0xFF5EEAD4),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF0F766E).withOpacity(0.18),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFFCCFBF1),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF2DD4BF),
                                ),
                              ),
                              child: Icon(
                                _cloudPrompt!.icon,
                                color: const Color(0xFF0F766E),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _cloudPrompt!.title,
                                    style: AppTheme.resolveFontStyle(
                                      _appSettings.fontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF0F766E),
                                    ),
                                  ),
                                  Text(
                                    _cloudPrompt!.message,
                                    style: AppTheme.resolveFontStyle(
                                      _appSettings.fontFamily,
                                      fontSize: 12,
                                      height: 1.35,
                                      color: const Color(0xFF1F3B36),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0F766E),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                elevation: 0,
                              ),
                              onPressed: () =>
                                  unawaited(_cloudPrompt!.onAction()),
                              child: Text(
                                _cloudPrompt!.actionLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 28,
                                minHeight: 28,
                              ),
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Color(0xFF4B6B65),
                              ),
                              onPressed: () =>
                                  setState(() => _cloudPrompt = null),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_primaryAlert != null)
                  Align(
                    alignment: alertAlignment,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: _buildPrimarySelectedAlertWidget(_primaryAlert!),
                    ),
                  ),
              ],
            ),
            bottomNavigationBar: BottomNavigationBar(
              currentIndex: _tabIndex,
              type: BottomNavigationBarType.fixed,
              backgroundColor: isDark ? const Color(0xFF0E1626) : cardColor,
              selectedItemColor: primary,
              unselectedItemColor:
                  isDark ? AppColors.darkSubtext : AppColors.lightSubtext,
              selectedLabelStyle: TextStyle(
                fontFamily: _appSettings.fontFamily,
                fontWeight: FontWeight.bold,
                fontSize: 11 *
                    _appSettings.appFontScale *
                    _appSettings.smallTextScale,
              ),
              unselectedLabelStyle: TextStyle(
                fontFamily: _appSettings.fontFamily,
                fontSize: 10.5 *
                    _appSettings.appFontScale *
                    _appSettings.smallTextScale,
              ),
              onTap: (i) => setState(() => _tabIndex = i),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home_rounded),
                  label: 'اليوم',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.menu_book_outlined),
                  activeIcon: Icon(Icons.menu_book_rounded),
                  label: 'الأذكار',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.fingerprint),
                  activeIcon: Icon(Icons.fingerprint),
                  label: 'المسبحة',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.explore_outlined),
                  activeIcon: Icon(Icons.explore_rounded),
                  label: 'القبلة',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.notifications_none_rounded),
                  activeIcon: Icon(Icons.notifications_rounded),
                  label: 'الإشعار',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.settings_outlined),
                  activeIcon: Icon(Icons.settings_rounded),
                  label: 'الإعدادات',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension on _PrimaryAlertBannerData {
  _PrimaryAlertBannerData copyWith({
    String? title,
    String? body,
    bool? isWird,
    int? remainingWird,
    int? targetWird,
    int? durationSeconds,
    bool? isMorningEveningCircle,
    bool? isEvening,
    bool? isFriday,
    String? audioAsset,
    String? circleLabel,
  }) {
    return _PrimaryAlertBannerData(
      title: title ?? this.title,
      body: body ?? this.body,
      isWird: isWird ?? this.isWird,
      remainingWird: remainingWird ?? this.remainingWird,
      targetWird: targetWird ?? this.targetWird,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      isMorningEveningCircle:
          isMorningEveningCircle ?? this.isMorningEveningCircle,
      isEvening: isEvening ?? this.isEvening,
      isFriday: isFriday ?? this.isFriday,
      audioAsset: audioAsset ?? this.audioAsset,
      circleLabel: circleLabel ?? this.circleLabel,
    );
  }
}
