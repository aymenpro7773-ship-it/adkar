import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/hijri_events_data.dart';
import '../../services/adhan_service.dart';
import '../../services/azkari_hub_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/hijri_date_helper.dart';

class TodayHijriEvent {
  final int hijriMonth;
  final int hijriDay;
  final String title;
  final String summary;

  const TodayHijriEvent({
    required this.hijriMonth,
    required this.hijriDay,
    required this.title,
    required this.summary,
  });
}

class TodayStoryData {
  final String title;
  final String excerpt;
  final String fullText;
  final String lesson;

  const TodayStoryData({
    required this.title,
    required this.excerpt,
    required this.fullText,
    required this.lesson,
  });
}

class TodayTab extends StatefulWidget {
  final Map<String, int> stats;
  final String fontFamily;
  final double appFontScale;
  final double largeTextScale;
  final double smallTextScale;
  final bool showOrnamentation;
  final void Function(int sectionIndex) onOpenAdhkarSection;
  final VoidCallback onOpenTasbih;
  final VoidCallback onOpenQibla;
  final VoidCallback onOpenNotif;
  final Future<void> Function() onStoryRead;

  const TodayTab({
    super.key,
    required this.stats,
    required this.fontFamily,
    required this.appFontScale,
    required this.largeTextScale,
    required this.smallTextScale,
    required this.showOrnamentation,
    required this.onOpenAdhkarSection,
    required this.onOpenTasbih,
    required this.onOpenQibla,
    required this.onOpenNotif,
    required this.onStoryRead,
  });

  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  static const String _adhanVolumesPrefKey = 'azkari_adhan_volumes_v1';
  static const String _manualPrayersModeKey = 'azkari_manual_prayers_mode_v1';

  static const List<String> _adhanPrayers = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  String _locationLabel = 'إب • توقيت اليوم';
  bool _isRefreshingPrayers = false;
  bool _isManualPrayerMode = false;
  int _hijriDayOffset = 0;
  Map<String, int> _liveStats = <String, int>{};
  StreamSubscription<dynamic>? _historySub;

  Map<String, double> _adhanVolumes = {
    'الفجر': 0.75,
    'الظهر': 0.85,
    'العصر': 0.85,
    'المغرب': 0.90,
    'العشاء': 0.85,
  };

  Map<String, TimeOfDay> _prayerTimes = Map<String, TimeOfDay>.from(
    AzkariHubService.defaultPrayerTimesForToday(),
  );

  static const List<(String, int)> _adhkarSections = [
    ('أذكار الصباح', 1),
    ('أذكار المساء', 2),
    ('أذكار بعد الصلاة', 6),
    ('الرقية الشرعية', 3),
    ('الجمعة وسورة الكهف', 5),
    ('أدعية مأثورة', 4),
    ('دعاء الاستخارة', 7),
    ('دعاء السفر', 8),
    ('أذكاري', 0),
  ];

  static const List<TodayStoryData> _stories = [
    TodayStoryData(
      title: 'الاستغفار ومفاتيح الفرج',
      excerpt:
          'قال تعالى: (فَقُلْتُ اسْتَغْفِرُوا رَبَّكُمْ إِنَّهُ كَانَ غَفَّارًا).',
      fullText:
          'جاء رجل إلى الحسن البصري يشكو الجدب وقلة المطر، فقال له: استغفر الله. وجاء آخر يشكو الفقر فقال: استغفر الله. وجاء ثالث يشكو تأخر الولد فقال: استغفر الله. ثم ذكر قوله تعالى عن نوح عليه السلام: فقلت استغفروا ربكم إنه كان غفارا يرسل السماء عليكم مدرارا.',
      lesson:
          'المداومة على الاستغفار سبب للطهارة والفرج وسعة الرزق.',
    ),
    TodayStoryData(
      title: 'الذكر حياة القلوب',
      excerpt:
          'قال تعالى: (أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ).',
      fullText:
          'كان السلف الصالح يجدون في ذكر الله أنساً وحفظاً وطمأنينة، فإذا ضاق أمر أو عظمت حاجة لجؤوا إلى الذكر والتلاوة والاستغفار فشرح الله صدورهم.',
      lesson:
          'اجعل لسانك رطباً بذكر الله في كل حين.',
    ),
    TodayStoryData(
      title: 'الصلاة على النبي ﷺ',
      excerpt:
          'من صلى على النبي ﷺ صلاةً واحدة صلى الله عليه بها عشراً.',
      fullText:
          'سأل أبيّ بن كعب رضي الله عنه النبي ﷺ عن كثرة الصلاة عليه، فقال النبي ﷺ: إذن تُكفى همّك ويُغفر ذنبك.',
      lesson:
          'الإكثار من الصلاة والسلام على رسول الله ﷺ كفاية للهم ومغفرة للذنب.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _liveStats = Map<String, int>.from(widget.stats);
    _loadHijriOffset();
    _loadAdhanVolumes();
    _refreshTasbihFromHub();
    _historySub = AzkariHubService.historyStream.listen((_) {
      _refreshTasbihFromHub();
    });
    _loadPrayersAndLocation(forceAutoCompute: false);
  }

  @override
  void didUpdateWidget(covariant TodayTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stats != oldWidget.stats) {
      _liveStats = {
        ..._liveStats,
        ...widget.stats,
      };
    }
  }

  @override
  void dispose() {
    _historySub?.cancel();
    super.dispose();
  }

  Future<void> _refreshTasbihFromHub() async {
    try {
      final rawTotal = await AzkariHubService.getTasbihCount();
      final int tasbihTotal = rawTotal is int ? rawTotal : 0;
      if (!mounted) return;
      final current =
          _liveStats['tasbihCount'] ?? widget.stats['tasbihCount'] ?? 0;
      setState(() {
        _liveStats = {
          ..._liveStats,
          ...widget.stats,
          'tasbihCount': tasbihTotal > current ? tasbihTotal : current,
        };
      });
    } catch (_) {}
  }

  String _volumeLevelLabel(double value) {
    final pct = (value * 100).round();
    if (pct <= 0) return 'صامت (0%)';
    if (pct < 35) return 'منخفض ($pct%)';
    if (pct < 75) return 'متوسط ($pct%)';
    return 'مرتفع ($pct%)';
  }

  IconData _volumeIcon(double value) {
    final pct = (value * 100).round();
    if (pct <= 0) return Icons.volume_off_rounded;
    if (pct < 40) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  Future<void> _loadAdhanVolumes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final updated = Map<String, double>.from(_adhanVolumes);
      for (final p in _adhanPrayers) {
        final v = prefs.getDouble('${_adhanVolumesPrefKey}_$p');
        if (v != null) {
          updated[p] = v.clamp(0.0, 1.0);
        }
      }
      if (mounted) {
        setState(() => _adhanVolumes = updated);
      }
    } catch (_) {}
  }

  Future<void> _setAdhanVolume(String prayerName, double value) async {
    final clamped = value.clamp(0.0, 1.0);
    if (mounted) {
      setState(() {
        _adhanVolumes = {
          ..._adhanVolumes,
          prayerName: clamped,
        };
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('${_adhanVolumesPrefKey}_$prayerName', clamped);
    } catch (_) {}
    await _syncAdhanWithMap(_prayerTimes);
  }

  Future<void> _loadHijriOffset() async {
    final saved = await HijriDateHelper.loadSavedOffset();
    if (mounted) {
      setState(() => _hijriDayOffset = saved);
    }
  }

  Future<void> _cycleHijriOffset() async {
    int nextOffset;
    if (_hijriDayOffset == 0) {
      nextOffset = 1;
    } else if (_hijriDayOffset == 1) {
      nextOffset = -1;
    } else {
      nextOffset = 0;
    }

    final saved = await HijriDateHelper.saveOffset(nextOffset);
    if (mounted) {
      setState(() => _hijriDayOffset = saved);
    }
  }

  Future<void> _setManualPrayerMode(bool manual) async {
    if (mounted) {
      setState(() => _isManualPrayerMode = manual);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_manualPrayersModeKey, manual);
    } catch (_) {}
  }

  Future<void> _syncAdhanWithMap(Map<String, TimeOfDay> times) async {
    final slots = times.entries
        .map((e) => PrayerSlot(e.key, e.value))
        .toList(growable: false);
    await AdhanNotificationController.syncAndCheckPrayers(slots: slots);
  }

  Future<void> _applyManualPrayerTimes(
    Map<String, TimeOfDay> updatedMap, {
    String label = 'إب • تعديل يدوي',
  }) async {
    await _setManualPrayerMode(true);
    if (!mounted) return;
    setState(() {
      _prayerTimes = Map<String, TimeOfDay>.from(updatedMap);
      _locationLabel = label;
    });
    await AzkariHubService.syncPrayerReminders(customTimes: updatedMap);
    await _syncAdhanWithMap(updatedMap);
  }

  Future<void> _pickSinglePrayerTime(
    String prayerName,
    StateSetter setSheetState,
  ) async {
    final current =
        _prayerTimes[prayerName] ?? const TimeOfDay(hour: 12, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      helpText: 'تعديل وقت $prayerName',
    );
    if (picked == null) return;

    final updated = Map<String, TimeOfDay>.from(_prayerTimes);
    updated[prayerName] = picked;

    setSheetState(() {
      _prayerTimes = updated;
    });
    await _applyManualPrayerTimes(updated, label: 'إب • تعديل يدوي');
  }

  void _openManualPrayersSheet(
    Color primary,
    Color cardColor,
    Color textColor,
    Color subColor,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final entries = _prayerTimes.entries.toList();
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.35),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Icon(Icons.edit_calendar_rounded, color: primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'تعديل الأذان ومستوى الصوت لكل صلاة',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 16 *
                                  widget.appFontScale *
                                  widget.largeTextScale,
                              color: textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اضغط على الوقت لتعديله، واسحب المقياس لتحديد مستوى صوت كل أذان.',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontSize: 12 * widget.appFontScale,
                        color: subColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...entries.map((entry) {
                      final hasVolume = _adhanVolumes.containsKey(entry.key);
                      final vol = _adhanVolumes[entry.key] ?? 0.85;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.07),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: primary.withOpacity(0.2)),
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () =>
                                  _pickSinglePrayerTime(entry.key, setSheetState),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.key,
                                      style: TextStyle(
                                        fontFamily: widget.fontFamily,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14 * widget.appFontScale,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _formatTime(entry.value),
                                    style: TextStyle(
                                      fontFamily: widget.fontFamily,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5 * widget.appFontScale,
                                      color: primary,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    Icons.edit_rounded,
                                    size: 18,
                                    color: primary,
                                  ),
                                ],
                              ),
                            ),
                            if (hasVolume) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(
                                    _volumeIcon(vol),
                                    size: 18,
                                    color: primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Slider(
                                      value: vol,
                                      min: 0.0,
                                      max: 1.0,
                                      divisions: 20,
                                      activeColor: primary,
                                      onChanged: (v) async {
                                        setSheetState(() {
                                          _adhanVolumes = {
                                            ..._adhanVolumes,
                                            entry.key: v,
                                          };
                                        });
                                        await _setAdhanVolume(entry.key, v);
                                      },
                                    ),
                                  ),
                                  Text(
                                    _volumeLevelLabel(vol),
                                    style: TextStyle(
                                      fontFamily: widget.fontFamily,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11.5 * widget.appFontScale,
                                      color: primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _loadPrayersAndLocation(
                                forceAutoCompute: true,
                              );
                            },
                            icon:
                                const Icon(Icons.my_location_rounded, size: 18),
                            label: Text(
                              'حساب تلقائي',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                            ),
                            child: Text(
                              'تم',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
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
          );
        },
      ),
    );
  }

  Future<void> _loadPrayersAndLocation({bool forceAutoCompute = true}) async {
    if (_isRefreshingPrayers) return;
    if (mounted) {
      setState(() => _isRefreshingPrayers = true);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final bool wasManual =
          prefs.getBool(_manualPrayersModeKey) ?? _isManualPrayerMode;

      final saved = await AzkariHubService.loadPrayerTimes();
      if (mounted) {
        setState(() {
          _prayerTimes = saved;
          _isManualPrayerMode = wasManual;
          _locationLabel =
              wasManual ? 'إب • تعديل يدوي' : 'إب • المواقيت المحفوظة';
        });
      }
      await _syncAdhanWithMap(saved);

      if (wasManual && !forceAutoCompute) {
        return;
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          setState(() => _locationLabel = 'إب • GPS متوقف');
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && forceAutoCompute) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted && forceAutoCompute) {
          setState(() => _locationLabel = 'إب • إذن الموقع غير مفعل');
        }
        return;
      }

      Position? lastKnown;
      try {
        lastKnown = await Geolocator.getLastKnownPosition();
      } catch (_) {}

      Position? pos = lastKnown;
      try {
        pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 7),
        );
      } catch (_) {
        pos = lastKnown;
      }
      if (pos == null) return;
      final resolvedPos = pos;

      await AzkariHubService.setUserLocation(
        latitude: resolvedPos.latitude,
        longitude: resolvedPos.longitude,
      );

      final computed = _computePrayers(
        resolvedPos.latitude,
        resolvedPos.longitude,
      );

      await _setManualPrayerMode(false);
      await AzkariHubService.syncPrayerReminders(
        customTimes: computed,
      );
      await _syncAdhanWithMap(computed);

      if (!mounted) return;
      setState(() {
        _locationLabel =
            '(${resolvedPos.latitude.toStringAsFixed(2)}°، ${resolvedPos.longitude.toStringAsFixed(2)}°)';
        _prayerTimes = computed;
      });
    } catch (e) {
      debugPrint('تعذر تحديث مواقيت الصلاة: $e');
    } finally {
      if (mounted) {
        setState(() => _isRefreshingPrayers = false);
      }
    }
  }

  double _degToRad(double deg) => deg * math.pi / 180.0;
  double _radToDeg(double rad) => rad * 180.0 / math.pi;

  TimeOfDay _hoursToTimeOfDay(double hours) {
    final norm = ((hours % 24.0) + 24.0) % 24.0;
    var h = norm.floor();
    var m = ((norm - h) * 60.0).round();

    if (m == 60) {
      m = 0;
      h = (h + 1) % 24;
    }

    return TimeOfDay(hour: h, minute: m);
  }

  double _hourAngleForAltitude(
    double latRad,
    double declRad,
    double altitudeDeg,
  ) {
    final altRad = _degToRad(altitudeDeg);
    final denom = math.cos(latRad) * math.cos(declRad);
    if (denom.abs() < 1e-9) return 0.0;
    final cosHa = ((math.sin(altRad) - math.sin(latRad) * math.sin(declRad)) /
            denom)
        .clamp(-1.0, 1.0);
    return _radToDeg(math.acos(cosHa)) / 15.0;
  }

  double _resolveTimezoneOffsetHours(DateTime date, double lng) {
    final offsetMins = date.timeZoneOffset.inMinutes;
    if (offsetMins != 0) {
      return offsetMins / 60.0;
    }
    return (lng / 15.0).roundToDouble();
  }

  (double eqTimeMinutes, double declRad) _solarCoordsForDayFraction(
    int doy,
    double approxLocalHour,
    double tzHours,
    double lng,
  ) {
    final utcHour = approxLocalHour - tzHours;
    final g = (2.0 * math.pi / 365.0) * ((doy - 1) + ((utcHour - 12.0) / 24.0));
    final eqTimeMinutes = 229.18 *
        (0.000075 +
            0.001868 * math.cos(g) -
            0.032077 * math.sin(g) -
            0.014615 * math.cos(2.0 * g) -
            0.040849 * math.sin(2.0 * g));

    final declRad = 0.006918 -
        0.399912 * math.cos(g) +
        0.070257 * math.sin(g) -
        0.006758 * math.cos(2.0 * g) +
        0.000907 * math.sin(2.0 * g) -
        0.002697 * math.cos(3.0 * g) +
        0.00148 * math.sin(3.0 * g);
    return (eqTimeMinutes, declRad);
  }

  Map<String, TimeOfDay> _computePrayers(
    double lat,
    double lng, {
    DateTime? date,
  }) {
    final targetDate = date ?? DateTime.now();
    final doy = DateTime.utc(targetDate.year, targetDate.month, targetDate.day)
            .difference(DateTime.utc(targetDate.year, 1, 1))
            .inDays +
        1;

    final latRad = _degToRad(lat);
    final tzHours = _resolveTimezoneOffsetHours(targetDate, lng);

    final (eqDhuhr, declDhuhr) = _solarCoordsForDayFraction(doy, 12.0, tzHours, lng);
    final dhuhr = 12.0 + tzHours - (lng / 15.0) - (eqDhuhr / 60.0);

    final (eqSunrise, declSunrise) =
        _solarCoordsForDayFraction(doy, 6.0, tzHours, lng);
    final dhuhrSunrise = 12.0 + tzHours - (lng / 15.0) - (eqSunrise / 60.0);
    final sunrise = dhuhrSunrise -
        _hourAngleForAltitude(latRad, declSunrise, -0.833);

    final (eqFajr, declFajr) =
        _solarCoordsForDayFraction(doy, 5.0, tzHours, lng);
    final dhuhrFajr = 12.0 + tzHours - (lng / 15.0) - (eqFajr / 60.0);
    final fajr =
        dhuhrFajr - _hourAngleForAltitude(latRad, declFajr, -18.0);

    final (eqAsr, declAsr) =
        _solarCoordsForDayFraction(doy, 15.5, tzHours, lng);
    final dhuhrAsr = 12.0 + tzHours - (lng / 15.0) - (eqAsr / 60.0);
    final zenithDistRad = (latRad - declAsr).abs();
    final asrAltitudeRad = math.atan(1.0 / (1.0 + math.tan(zenithDistRad)));
    final asr = dhuhrAsr +
        _hourAngleForAltitude(latRad, declAsr, _radToDeg(asrAltitudeRad));

    final (eqSunset, declSunset) =
        _solarCoordsForDayFraction(doy, 18.0, tzHours, lng);
    final dhuhrSunset = 12.0 + tzHours - (lng / 15.0) - (eqSunset / 60.0);
    final sunset =
        dhuhrSunset + _hourAngleForAltitude(latRad, declSunset, -0.833);
    final maghrib = sunset + (2.0 / 60.0);

    final (eqIsha, declIsha) =
        _solarCoordsForDayFraction(doy, 19.5, tzHours, lng);
    final dhuhrIsha = 12.0 + tzHours - (lng / 15.0) - (eqIsha / 60.0);
    final isha =
        dhuhrIsha + _hourAngleForAltitude(latRad, declIsha, -17.0);

    return {
      'الفجر': _hoursToTimeOfDay(fajr),
      'الشروق': _hoursToTimeOfDay(sunrise),
      'الظهر': _hoursToTimeOfDay(dhuhr),
      'العصر': _hoursToTimeOfDay(asr),
      'المغرب': _hoursToTimeOfDay(maghrib),
      'العشاء': _hoursToTimeOfDay(isha),
    };
  }

  TodayHijriEvent _eventForHijriDay(
    int month,
    int day,
    String monthName,
  ) {
    final ev = HijriEventsRepository.eventForDay(
      month: month,
      day: day,
      monthName: monthName,
    );
    return TodayHijriEvent(
      hijriMonth: ev.hijriMonth,
      hijriDay: ev.hijriDay,
      title: ev.title,
      summary: ev.summary,
    );
  }

  String _formatTime(TimeOfDay tod) {
    final period = tod.hour >= 12 ? 'م' : 'ص';
    var h12 = tod.hour % 12;
    if (h12 == 0) h12 = 12;

    return '${h12.toString().padLeft(2, '0')}:'
        '${tod.minute.toString().padLeft(2, '0')} $period';
  }

  int _statValue(List<String> keys, {int fallback = 0}) {
    for (final k in keys) {
      final val = _liveStats[k] ?? widget.stats[k];
      if (val != null && val > 0) return val;
    }
    for (final k in keys) {
      final val = _liveStats[k] ?? widget.stats[k];
      if (val != null) return val;
    }
    return fallback;
  }

  void _openStatsSheet(
    Color primary,
    Color gold,
    Color cardColor,
    Color textColor,
    Color subColor,
  ) {
    _refreshTasbihFromHub();

    final dhikrCount =
        _statValue(['adhkarCompleted', 'adhkar', 'dhikr', 'totalAdhkar']);
    final tasbihCount = _statValue(['tasbihCount', 'tasbih', 'subhanallah']);
    final storiesCount = _statValue(['storiesRead', 'stories', 'storyRead']);
    final wirdCount = _statValue(['wirdCompleted', 'wird', 'wirdCount']);
    final activeDays = _statValue(['activeDays'], fallback: 1);
    final totalAll = dhikrCount + tasbihCount + storiesCount + wirdCount;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.insights_rounded, color: primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'إحصائيات الذكر والتسبيح',
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize:
                                17 * widget.appFontScale * widget.largeTextScale,
                            color: textColor,
                          ),
                        ),
                        Text(
                          'مجموع التفاعل: $totalAll • أيام النشاط: $activeDays',
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontSize: 12.5 * widget.appFontScale,
                            color: subColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildStatRowTile(
                icon: Icons.auto_awesome_rounded,
                color: primary,
                label: 'عدد الأذكار المكتملة',
                value: dhikrCount,
                textColor: textColor,
              ),
              _buildStatRowTile(
                icon: Icons.fingerprint_rounded,
                color: gold,
                label: 'التسبيح',
                value: tasbihCount,
                textColor: textColor,
              ),
              _buildStatRowTile(
                icon: Icons.spa_rounded,
                color: const Color(0xFF0D9488),
                label: 'الورد المكتمل',
                value: wirdCount,
                textColor: textColor,
              ),
              _buildStatRowTile(
                icon: Icons.menu_book_rounded,
                color: const Color(0xFF6366F1),
                label: 'القصص المقروءة',
                value: storiesCount,
                textColor: textColor,
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  widget.onOpenTasbih();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.fingerprint_rounded),
                label: Text(
                  'الانتقال إلى المسبحة الذكية',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatRowTile({
    required IconData icon,
    required Color color,
    required String label,
    required int value,
    required Color textColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontWeight: FontWeight.w700,
                fontSize: 13.5 * widget.appFontScale,
                color: textColor,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$value',
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontWeight: FontWeight.bold,
                fontSize: 14 * widget.appFontScale,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openStorySheet(
    TodayStoryData story,
    Color primary,
    Color cardColor,
  ) async {
    await widget.onStoryRead();
    await _refreshTasbihFromHub();
    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  story.title,
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 18 * widget.appFontScale * widget.largeTextScale,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  story.fullText,
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontSize: 14.5 * widget.appFontScale,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'الفائدة: ${story.lesson}',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5 * widget.appFontScale,
                      color: primary,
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final isMorning = now.hour >= 3 && now.hour < 15;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    final hijriInfo = HijriDateHelper.computeForDate(
      gregorianDate: now,
      dayOffset: _hijriDayOffset,
    );
    final hijriFormatted = hijriInfo.fullArabic;
    final hijriEvent = _eventForHijriDay(
      hijriInfo.month,
      hijriInfo.day,
      hijriInfo.monthName,
    );

    final dayIndex = DateUtils.dateOnly(now).millisecondsSinceEpoch ~/
        const Duration(days: 1).inMilliseconds;
    final todayStory = _stories[dayIndex % _stories.length];

    final dhikrCount =
        _statValue(['adhkarCompleted', 'adhkar', 'dhikr', 'totalAdhkar']);
    final tasbihCount = _statValue(['tasbihCount', 'tasbih', 'subhanallah']);
    final wirdAndStoriesCount =
        _statValue(['wirdCompleted', 'wird', 'wirdCount']) +
            _statValue(['storiesRead', 'stories', 'storyRead']);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isMorning
                  ? [primary, gold.withOpacity(0.85)]
                  : [
                      const Color(0xFF134E4A),
                      const Color(0xFF1E293B),
                    ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            border: widget.showOrnamentation
                ? Border.all(
                    color: Colors.white.withOpacity(0.32),
                    width: 1.4,
                  )
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  isMorning
                      ? Icons.wb_sunny_rounded
                      : Icons.nights_stay_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'أذكاري',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontSize: 12.5 *
                            widget.appFontScale *
                            widget.smallTextScale,
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withOpacity(0.9),
                      ),
                    ),
                    Text(
                      isMorning
                          ? 'صباح الخير والبركة'
                          : 'مساء النور والسكينة',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontSize: 19.5 *
                            widget.appFontScale *
                            widget.largeTextScale,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.insights_rounded, color: primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'إحصائيات الذكر والتسبيح',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5 *
                              widget.appFontScale *
                              widget.largeTextScale,
                          color: textColor,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _openStatsSheet(
                        primary,
                        gold,
                        cardColor,
                        textColor,
                        subColor,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: Text(
                        'تفاصيل',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5 * widget.appFontScale,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildMiniStatCard(
                        label: 'الأذكار',
                        count: dhikrCount,
                        color: primary,
                        icon: Icons.auto_awesome_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniStatCard(
                        label: 'تسبيح',
                        count: tasbihCount,
                        color: gold,
                        icon: Icons.fingerprint_rounded,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMiniStatCard(
                        label: 'ورد وقصص',
                        count: wirdAndStoriesCount,
                        color: const Color(0xFF0D9488),
                        icon: Icons.menu_book_rounded,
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
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      color: gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'تاريخ اليوم الهجري: $hijriFormatted',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5 *
                              widget.appFontScale *
                              widget.largeTextScale,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip:
                          'ضبط التاريخ الهجري (${_hijriDayOffset >= 0 ? '+$_hijriDayOffset' : '$_hijriDayOffset'} يوم)',
                      icon: Icon(
                        Icons.tune_rounded,
                        color: gold,
                        size: 20,
                      ),
                      onPressed: _cycleHijriOffset,
                    ),
                  ],
                ),
                const Divider(height: 18),
                Text(
                  'في مثل هذا التاريخ الهجري (${hijriInfo.day} ${hijriInfo.monthName}):',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13 * widget.appFontScale,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hijriEvent.title,
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 14 * widget.appFontScale,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hijriEvent.summary,
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontSize: 13 * widget.appFontScale,
                    height: 1.65,
                    color: subColor,
                  ),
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
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.access_time_filled_rounded,
                      color: primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'أوقات الصلوات • $_locationLabel',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 14 *
                              widget.appFontScale *
                              widget.largeTextScale,
                          color: textColor,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'تعديل يدوي ومستوى الصوت',
                      icon: Icon(
                        Icons.edit_rounded,
                        color: gold,
                        size: 20,
                      ),
                      onPressed: () => _openManualPrayersSheet(
                        primary,
                        cardColor,
                        textColor,
                        subColor,
                      ),
                    ),
                    IconButton(
                      tooltip: 'تحديث المواقيت',
                      icon: _isRefreshingPrayers
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: primary,
                              ),
                            )
                          : Icon(
                              Icons.refresh_rounded,
                              color: primary,
                            ),
                      onPressed: _isRefreshingPrayers
                          ? null
                          : () => _loadPrayersAndLocation(
                                forceAutoCompute: true,
                              ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _prayerTimes.entries.map((entry) {
                    final vol = _adhanVolumes[entry.key];
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _openManualPrayersSheet(
                        primary,
                        cardColor,
                        textColor,
                        subColor,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: primary.withOpacity(0.22),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              entry.key,
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5 * widget.appFontScale,
                                color: primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatTime(entry.value),
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontSize: 12.5 * widget.appFontScale,
                                color: textColor,
                              ),
                            ),
                            if (vol != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                _volumeLevelLabel(vol),
                                style: TextStyle(
                                  fontFamily: widget.fontFamily,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 10.5 * widget.appFontScale,
                                  color: gold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  }).toList(),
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
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      color: primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'أقسام الأذكار',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize:
                            15 * widget.appFontScale * widget.largeTextScale,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _adhkarSections.map((item) {
                    return ActionChip(
                      label: Text(
                        item.$1,
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5 * widget.appFontScale,
                        ),
                      ),
                      onPressed: () => widget.onOpenAdhkarSection(item.$2),
                    );
                  }).toList(),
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
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_stories_rounded,
                      color: gold,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'قصة اليوم: ${todayStory.title}',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize:
                              15.5 * widget.appFontScale * widget.largeTextScale,
                          color: gold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  todayStory.excerpt,
                  style: GoogleFonts.amiri(
                    fontSize: 19 * widget.appFontScale,
                    height: 1.7,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'فائدة: ${todayStory.lesson}',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontSize: 13 * widget.appFontScale,
                    color: subColor,
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _openStorySheet(
                      todayStory,
                      primary,
                      cardColor,
                    ),
                    icon: const Icon(Icons.menu_book_rounded),
                    label: const Text('قراءة القصة كاملة'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStatCard({
    required String label,
    required int count,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.24)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontWeight: FontWeight.bold,
              fontSize: 15 * widget.appFontScale,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontWeight: FontWeight.w600,
              fontSize: 11.5 * widget.appFontScale,
              color: color.withOpacity(0.9),
            ),
          ),
        ],
      ),
    );
  }
}
