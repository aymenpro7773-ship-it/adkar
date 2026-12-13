import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PrayerSlot {
  final String prayerName;
  final TimeOfDay time;

  const PrayerSlot(this.prayerName, this.time);
}

typedef PrayerTimesLoader = Future<List<PrayerSlot>> Function();

class AdhanPrayerConfig {
  final bool enabled;
  final bool playAdhanAudio;
  final int minutesBefore;
  final String prayerName;
  final TimeOfDay time;

  const AdhanPrayerConfig({
    this.enabled = true,
    this.playAdhanAudio = true,
    this.minutesBefore = 0,
    required this.prayerName,
    required this.time,
  });

  AdhanPrayerConfig copyWith({
    bool? enabled,
    bool? playAdhanAudio,
    int? minutesBefore,
    String? prayerName,
    TimeOfDay? time,
  }) {
    return AdhanPrayerConfig(
      enabled: enabled ?? this.enabled,
      playAdhanAudio: playAdhanAudio ?? this.playAdhanAudio,
      minutesBefore: minutesBefore ?? this.minutesBefore,
      prayerName: prayerName ?? this.prayerName,
      time: time ?? this.time,
    );
  }
}

class AdhanAudioRegistry {
  static const String adhanFileName = 'adhan_call.mp3';
  static const String adhanAssetPath = 'assets/audio/adhan_call.mp3';
  static const String adhanPlayerSourcePath = 'audio/adhan_call.mp3';

  static const List<String> fivePrayers = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  static const Map<String, String> prayerVirtueAndReward = {
    'الفجر':
        'مَنْ صَلَّى الْفَجْرَ فِي جَمَاعَةٍ فَهُوَ فِي ذِمَّةِ اللَّهِ، وَمَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ.',
    'الظهر':
        'حَافِظُوا عَلَى الصَّلَوَاتِ وَالصَّلَاةِ الْوُسْطَى، وَقُومُوا لِلَّهِ قَانِتِينَ • أَذْكَارُ مَا بَعْدَ الصَّلَاةِ تَسْبِيحُ اللَّهِ وَتَحْمِيدُهُ وَتَكْبِيرُهُ.',
    'العصر':
        'مَنْ صَلَّى الْبَرْدَيْنِ (الْفَجْرَ وَالْعَصْرَ) دَخَلَ الْجَنَّةَ، وَاسْتَغْفِرْ وَسَبِّحْ قَبْلَ غُرُوبِ الشَّمْسِ.',
    'المغرب':
        'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ، وَبَادِرْ بِالصَّلَاةِ وَأَذْكَارِ الْمَسَاءِ.',
    'العشاء':
        'مَنْ صَلَّى الْعِشَاءَ فِي جَمَاعَةٍ فَكَأَنَّمَا قَامَ نِصْفَ اللَّيْلِ، وَاخْتِمْ يَوْمَكَ بِذِكْرٍ وَاسْتِغْفَارٍ.',
  };

  static const Map<String, String> postPrayerSunnahDhikr = {
    'الفجر':
        'أَسْتَغْفِرُ اللَّهَ (3) • اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ • اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْماً نَافِعاً وَرِزْقاً طَيِّباً وَعَمَلاً مُتَقَبَّلاً.',
    'الظهر':
        'سُبْحَانَ اللَّهِ (33) • الْحَمْدُ لِلَّهِ (33) • اللَّهُ أَكْبَرُ (33) • لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ.',
    'العصر':
        'أَسْتَغْفِرُ اللَّهِ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ • أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ.',
    'المغرب':
        'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ • اللَّهُمَّ أَجِرْنِي مِنَ النَّارِ (7 مرات بعد المغرب والفجر).',
    'العشاء':
        'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ • اللَّهُمَّ اغْفِرْ لِي ذَنْبِي كُلَّهُ دِقَّهُ وَجِلَّهُ.',
  };
}

class AdhanAlertPayload {
  final String id;
  final String prayerName;
  final String scheduledTimeLabel;
  final String rewardText;
  final String sunnahDhikrText;
  final bool playAudio;

  const AdhanAlertPayload({
    required this.id,
    required this.prayerName,
    required this.scheduledTimeLabel,
    required this.rewardText,
    required this.sunnahDhikrText,
    required this.playAudio,
  });
}

class AdhanNotificationController with WidgetsBindingObserver {
  AdhanNotificationController._();

  static final AdhanNotificationController instance =
      AdhanNotificationController._();

  static const String _adhanMasterEnabledKey = 'azkari_adhan_master_enabled_v1';
  static const String _adhanDisabledPrayersKey =
      'azkari_adhan_disabled_prayers_v1';
  static const String _adhanAudioEnabledKey = 'azkari_adhan_audio_enabled_v1';

  static const MethodChannel _platformChannel =
      MethodChannel('muslim_adhkar/overlay_channel');
  static const MethodChannel _adhanChannel =
      MethodChannel('muslim_adhkar/adhan_channel');

  static final AudioPlayer _player = AudioPlayer();
  static final StreamController<AdhanAlertPayload?> _activeAlertController =
      StreamController<AdhanAlertPayload?>.broadcast();

  static Timer? _backgroundWatchTimer;
  static String? _lastTriggeredSlotKey;
  static AdhanAlertPayload? _currentAlert;
  static PrayerTimesLoader? _loadPrayerTimesProvider;
  static List<PrayerSlot> _liveSlots = const [];
  static bool _observerRegistered = false;
  static bool _isChecking = false;

  static Stream<AdhanAlertPayload?> get activeAlertStream =>
      _activeAlertController.stream;

  static AdhanAlertPayload? get currentAlert => _currentAlert;

  static String _format24(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static Future<List<PrayerSlot>> _resolveDynamicSlots([
    List<PrayerSlot>? explicitSlots,
  ]) async {
    if (explicitSlots != null && explicitSlots.isNotEmpty) {
      _liveSlots = List<PrayerSlot>.from(explicitSlots);
      return _liveSlots;
    }
    if (_loadPrayerTimesProvider != null) {
      final loaded = await _loadPrayerTimesProvider!();
      if (loaded.isNotEmpty) {
        _liveSlots = List<PrayerSlot>.from(loaded);
        return _liveSlots;
      }
    }
    return _liveSlots;
  }

  static Future<bool> isMasterEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_adhanMasterEnabledKey) ?? true;
  }

  static Future<void> setMasterEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adhanMasterEnabledKey, enabled);
    if (!enabled) {
      await dismissActiveAlert(stopAudio: true);
      try {
        await _adhanChannel.invokeMethod<void>('cancelPrayerTimes');
      } catch (_) {}
    } else {
      final slots = await _resolveDynamicSlots();
      await _syncNativePrayerAlarms(slots);
      await _checkAndTriggerDueAdhan(slots);
    }
  }

  static Future<bool> isAdhanAudioEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_adhanAudioEnabledKey) ?? true;
  }

  static Future<void> setAdhanAudioEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_adhanAudioEnabledKey, enabled);
    if (!enabled) {
      await stopAdhanAudio();
    }
  }

  static Future<Set<String>> getDisabledPrayers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_adhanDisabledPrayersKey);
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final list = jsonDecode(raw);
      if (list is List) {
        return list.map((e) => e.toString()).toSet();
      }
    } catch (_) {}
    return <String>{};
  }

  static Future<void> setPrayerEnabled(String prayerName, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    final disabled = await getDisabledPrayers();
    if (enabled) {
      disabled.remove(prayerName);
    } else {
      disabled.add(prayerName);
      if (_currentAlert?.prayerName == prayerName) {
        await dismissActiveAlert(stopAudio: true);
      }
    }
    await prefs.setString(
        _adhanDisabledPrayersKey, jsonEncode(disabled.toList()));
    final slots = await _resolveDynamicSlots();
    await _syncNativePrayerAlarms(slots);
    await _checkAndTriggerDueAdhan(slots);
  }

  static Future<void> _syncNativePrayerAlarms(List<PrayerSlot> slots) async {
    final fiveOnly = <PrayerSlot>[];
    for (final name in AdhanAudioRegistry.fivePrayers) {
      final match = slots.where((s) => s.prayerName == name);
      if (match.isNotEmpty) {
        fiveOnly.add(match.first);
      }
    }
    if (fiveOnly.length != AdhanAudioRegistry.fivePrayers.length) return;

    final prayers = fiveOnly
        .map((slot) => {
              'name': slot.prayerName,
              'hour': slot.time.hour,
              'minute': slot.time.minute,
            })
        .toList(growable: false);
    try {
      await _adhanChannel.invokeMethod<void>('cancelPrayerTimes');
      if (await isMasterEnabled()) {
        await _adhanChannel.invokeMethod<void>(
          'schedulePrayerTimes',
          {'prayers': prayers},
        );
      }
    } catch (_) {}
  }

  static Future<bool> isPrayerEnabled(String prayerName) async {
    final master = await isMasterEnabled();
    if (!master) return false;
    final disabled = await getDisabledPrayers();
    return !disabled.contains(prayerName);
  }

  static void startBackgroundWatch({
    PrayerTimesLoader? loadPrayerTimesFn,
  }) {
    if (loadPrayerTimesFn != null) {
      _loadPrayerTimesProvider = loadPrayerTimesFn;
    }

    if (!_observerRegistered) {
      WidgetsBinding.instance.addObserver(instance);
      _observerRegistered = true;
    }

    _backgroundWatchTimer?.cancel();
    _backgroundWatchTimer =
        Timer.periodic(const Duration(seconds: 10), (_) async {
      final slots = await _resolveDynamicSlots();
      await _checkAndTriggerDueAdhan(slots);
    });

    Future<void>(() async {
      final slots = await _resolveDynamicSlots();
      await _checkAndTriggerDueAdhan(slots);
    });
  }

  static Future<void> syncAndCheckPrayers({
    PrayerTimesLoader? loadPrayerTimesFn,
    List<PrayerSlot>? slots,
  }) async {
    if (loadPrayerTimesFn != null) {
      _loadPrayerTimesProvider = loadPrayerTimesFn;
    }
    final resolvedSlots = await _resolveDynamicSlots(slots);
    await _syncNativePrayerAlarms(resolvedSlots);
    await _checkAndTriggerDueAdhan(resolvedSlots);
  }

  static void stopBackgroundWatch() {
    _backgroundWatchTimer?.cancel();
    _backgroundWatchTimer = null;
    if (_observerRegistered) {
      WidgetsBinding.instance.removeObserver(instance);
      _observerRegistered = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future<void>(() async {
        final slots = await _resolveDynamicSlots();
        await _checkAndTriggerDueAdhan(slots);
      });
    }
  }

  static Future<void> _checkAndTriggerDueAdhan(
    List<PrayerSlot> prayerSlots,
  ) async {
    if (_isChecking) return;
    _isChecking = true;
    try {
      final masterEnabled = await isMasterEnabled();
      if (!masterEnabled) return;

      final now = DateTime.now();
      if (now.second < 4) return;

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();

      for (final slot in prayerSlots) {
        final prayerName = slot.prayerName;
        if (!AdhanAudioRegistry.fivePrayers.contains(prayerName)) continue;

        final tod = slot.time;
        if (tod.hour == now.hour && tod.minute == now.minute) {
          final timeLabel = _format24(tod);
          final slotKey =
              '${now.year}-${now.month}-${now.day}_${prayerName}_$timeLabel';
          if (_lastTriggeredSlotKey == slotKey) continue;

          final enabledForPrayer = await isPrayerEnabled(prayerName);
          if (!enabledForPrayer) continue;

          _lastTriggeredSlotKey = slotKey;

          final nativeSlotKey = '$prayerName|$timeLabel';
          final lastNativeSlot = prefs.getString('azkari_last_adhan_slot_v1');
          final lastNativeMs = prefs.getInt('azkari_last_adhan_time_ms_v1') ?? 0;
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          final alreadyFiredNatively = lastNativeSlot != null &&
              (lastNativeSlot == nativeSlotKey ||
                  lastNativeSlot.startsWith('$prayerName|')) &&
              (nowMs - lastNativeMs) >= 0 &&
              (nowMs - lastNativeMs) < 120000;

          if (alreadyFiredNatively) {
            final audioAllowed = await isAdhanAudioEnabled();
            final payload = AdhanAlertPayload(
              id: 'adhan_${prayerName}_$nowMs',
              prayerName: prayerName,
              scheduledTimeLabel: timeLabel,
              rewardText: AdhanAudioRegistry.prayerVirtueAndReward[prayerName] ??
                  'حَيَّ عَلَى الصَّلَاةِ • حَيَّ عَلَى الْفَلَاحِ • أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ.',
              sunnahDhikrText:
                  AdhanAudioRegistry.postPrayerSunnahDhikr[prayerName] ??
                      'أَسْتَغْفِرُ اللَّهَ • سُبْحَانَ اللَّهِ • الْحَمْدُ لِلَّهِ • اللَّهُ أَكْبَرُ.',
              playAudio: audioAllowed,
            );
            _currentAlert = payload;
            if (!_activeAlertController.isClosed) {
              _activeAlertController.add(payload);
            }
            break;
          }

          await prefs.setString('azkari_last_adhan_slot_v1', nativeSlotKey);
          await prefs.setInt('azkari_last_adhan_time_ms_v1', nowMs);

          await triggerAdhanAlert(
            prayerName: prayerName,
            scheduledTimeLabel: timeLabel,
          );
          break;
        }
      }
    } finally {
      _isChecking = false;
    }
  }

  static Future<void> _pushAdhanAboveApps(AdhanAlertPayload payload) async {
    final args = <String, dynamic>{
      'id': payload.id,
      'prayerName': payload.prayerName,
      'title':
          'حان الآن موعد أذان ${payload.prayerName} (${payload.scheduledTimeLabel})',
      'body': '${payload.rewardText}\n\n${payload.sunnahDhikrText}',
      'scheduledTimeLabel': payload.scheduledTimeLabel,
      'rewardText': payload.rewardText,
      'sunnahDhikrText': payload.sunnahDhikrText,
      'routeTarget': '/qibla',
      'playAudio': payload.playAudio,
    };

    for (final method in const [
      'showAdhanOverlay',
      'showFloatingAdhan',
      'showOverlayAlert',
      'showFloatingDhikr',
    ]) {
      try {
        await _platformChannel.invokeMethod<void>(method, args);
        break;
      } catch (_) {}
    }

    try {
      await _adhanChannel.invokeMethod<void>('onAdhanTriggered', args);
    } catch (_) {}
  }

  static Future<void> _hideAdhanAboveApps() async {
    for (final method in const [
      'hideAdhanOverlay',
      'hideFloatingAdhan',
      'hideFloatingDhikr',
      'hideOverlay',
    ]) {
      try {
        await _platformChannel.invokeMethod<void>(method);
      } catch (_) {}
    }
    try {
      await _adhanChannel.invokeMethod<void>('onAdhanDismissed');
    } catch (_) {}
  }

  static Future<void> triggerAdhanAlert({
    required String prayerName,
    required String scheduledTimeLabel,
    bool forceAudio = false,
  }) async {
    final enabled = await isPrayerEnabled(prayerName);
    if (!enabled) return;

    final audioAllowed = await isAdhanAudioEnabled();
    final reward = AdhanAudioRegistry.prayerVirtueAndReward[prayerName] ??
        'حَيَّ عَلَى الصَّلَاةِ • حَيَّ عَلَى الْفَلَاحِ • أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ.';
    final sunnah = AdhanAudioRegistry.postPrayerSunnahDhikr[prayerName] ??
        'أَسْتَغْفِرُ اللَّهَ • سُبْحَانَ اللَّهِ • الْحَمْدُ لِلَّهِ • اللَّهُ أَكْبَرُ.';

    final payload = AdhanAlertPayload(
      id: 'adhan_${prayerName}_${DateTime.now().millisecondsSinceEpoch}',
      prayerName: prayerName,
      scheduledTimeLabel: scheduledTimeLabel,
      rewardText: reward,
      sunnahDhikrText: sunnah,
      playAudio: audioAllowed,
    );

    _currentAlert = payload;
    if (!_activeAlertController.isClosed) {
      _activeAlertController.add(payload);
    }

    await _pushAdhanAboveApps(payload);
    if (audioAllowed) {
      try {
        await _adhanChannel.invokeMethod<void>('playAdhan', {
          'prayerName': prayerName,
          'prayerTime': scheduledTimeLabel,
        });
      } catch (_) {}
    }
  }

  static Future<bool> playAdhanAudio({String prayerName = 'الأذان'}) async {
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _adhanChannel.invokeMethod<void>('playAdhan', {
        'prayerName': prayerName,
        'prayerTime': '',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopAdhanAudio() async {
    try {
      await _player.stop();
    } catch (_) {}
    try {
      await _adhanChannel.invokeMethod<void>('stopAdhan');
    } catch (_) {}
    try {
      await _platformChannel.invokeMethod<void>('stopAdhanAudio');
    } catch (_) {}
  }

  static Future<void> dismissActiveAlert({bool stopAudio = true}) async {
    if (stopAudio) {
      await stopAdhanAudio();
    }
    await _hideAdhanAboveApps();
    _currentAlert = null;
    if (!_activeAlertController.isClosed) {
      _activeAlertController.add(null);
    }
  }

  static Future<void> disableThisPrayerFromAlert(String prayerName) async {
    await setPrayerEnabled(prayerName, false);
    await dismissActiveAlert(stopAudio: true);
  }
}

class AdhanBannerCard extends StatelessWidget {
  final AdhanAlertPayload alert;
  final VoidCallback onDismissOnly;
  final VoidCallback onDisablePrayer;
  final VoidCallback onOpenTasbihOrDhikr;

  const AdhanBannerCard({
    super.key,
    required this.alert,
    required this.onDismissOnly,
    required this.onDisablePrayer,
    required this.onOpenTasbihOrDhikr,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final surface = theme.cardColor;
    final onSurface = theme.colorScheme.onSurface;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        elevation: 10,
        borderRadius: BorderRadius.circular(22),
        color: surface,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: primary.withOpacity(0.55), width: 1.6),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: primary.withOpacity(0.14),
                    child: Icon(Icons.mosque_rounded, color: primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'حان الآن موعد أذان ${alert.prayerName} (${alert.scheduledTimeLabel})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: onSurface,
                          ),
                        ),
                        Text(
                          'استعد للصلاة واغتنم أجر الوقت والذكر',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: onSurface.withOpacity(0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'إغلاق وإيقاف الصوت',
                    onPressed: onDismissOnly,
                    icon: Icon(Icons.close_rounded,
                        color: onSurface.withOpacity(0.75)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'فضل الوقت: ${alert.rewardText}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'ذكر ما بعد الصلاة: ${alert.sunnahDhikrText}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: onSurface.withOpacity(0.78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: onDisablePrayer,
                    icon:
                        const Icon(Icons.notifications_off_outlined, size: 18),
                    label: Text('إلغاء أذان ${alert.prayerName}'),
                  ),
                  TextButton.icon(
                    onPressed: onDismissOnly,
                    icon: const Icon(Icons.volume_off_rounded, size: 18),
                    label: const Text('إيقاف الأذان الآن'),
                  ),
                  ElevatedButton.icon(
                    onPressed: onOpenTasbihOrDhikr,
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('أذكار ما بعد الصلاة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
