import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../data/adhkar/adhkar_my_notifications.dart';
import '../data/adhkar/wird_items.dart';
import '../theme/app_theme.dart';

enum NotificationStylePreset {
  feminineFloral,
  feminineRoseGold,
  masculineRoyal,
  masculineEmeraldSand,
  customTheme,
}

enum OverlayAnchorPosition {
  top,
  center,
  bottom,
}

enum OverlaySideAlignment {
  right,
  center,
  left,
}

enum OverlayCardSize {
  compact,
  standard,
  large,
}

double _safeDouble(dynamic value, double fallback, double min, double max) {
  if (value is num && value.isFinite) {
    return value.toDouble().clamp(min, max);
  }
  final parsed = double.tryParse(value?.toString() ?? '');
  if (parsed != null && parsed.isFinite) {
    return parsed.clamp(min, max);
  }
  return fallback.clamp(min, max);
}

int _safeInt(dynamic value, int fallback, int min, int max) {
  if (value is int) {
    return value.clamp(min, max);
  }
  if (value is num && value.isFinite) {
    return value.round().clamp(min, max);
  }
  final parsed = int.tryParse(value?.toString() ?? '');
  if (parsed != null) {
    return parsed.clamp(min, max);
  }
  return fallback.clamp(min, max);
}

double computeBalancedAlertScale(double rawScale) {
  final double safeRaw = _safeDouble(rawScale, 0.72, 0.1, 100.0);
  final double percent = safeRaw > 2.0 ? safeRaw : safeRaw * 100.0;
  final double clampedPercent = percent.clamp(55.0, 100.0);
  final double ratio = (clampedPercent - 55.0) / (100.0 - 55.0);
  return (0.82 + ratio * (1.28 - 0.82)).clamp(0.80, 1.32);
}

double computeBalancedAlertFontSize({
  required double baseSize,
  required double alertScale,
  double appFontScale = 1.0,
}) {
  final double scale = computeBalancedAlertScale(alertScale);
  final double safeAppScale = _safeDouble(appFontScale, 1.0, 0.85, 1.35);
  return (baseSize * scale * safeAppScale).clamp(12.0, 26.0);
}

class AzkariSettingsConfig {
  final NotificationStylePreset stylePreset;
  final OverlayAnchorPosition anchorPosition;
  final OverlaySideAlignment sideAlignment;
  final OverlayCardSize cardSize;
  final double cardScaleFactor;
  final String colorName;
  final String iconShapeName;
  final bool showOrnaments;
  final bool progressiveHighlightEnabled;
  final bool showAboveApps;
  final bool soundEnabled;
  final bool vibrationEnabled;

  final int customPrimaryColor;
  final int customSecondaryColor;
  final int customSurfaceStartColor;
  final int customSurfaceEndColor;
  final int customBorderColor;
  final int customTextColor;
  final int customIconColor;

  final double customAlignmentX;
  final double customAlignmentY;
  final bool useCustomAlignment;

  final String fontFamily;
  final String alertFontFamily;
  final double appFontScale;
  final bool compassAutoCalibrate;
  final bool prayerTimesReminderEnabled;
  final int prayerReminderMinutesBefore;
  final bool tasbihHapticEnabled;
  final int tasbihDefaultTarget;

  final bool generalNotifications;
  final bool morningNotifications;
  final bool eveningNotifications;
  final bool wirdNotifications;
  final bool periodicNotifications;
  final bool backgroundWorkEnabled;

  final int morningHour;
  final int morningMinute;
  final int eveningHour;
  final int eveningMinute;
  final int wirdHour;
  final int wirdMinute;
  final int wirdTargetCount;
  final int wirdSnoozeMinutes;
  final int intervalMinutes;

  const AzkariSettingsConfig({
    this.stylePreset = NotificationStylePreset.masculineRoyal,
    this.anchorPosition = OverlayAnchorPosition.top,
    this.sideAlignment = OverlaySideAlignment.center,
    this.cardSize = OverlayCardSize.standard,
    this.cardScaleFactor = 0.72,
    this.colorName = 'ذهبي',
    this.iconShapeName = 'هلال',
    this.showOrnaments = false,
    this.progressiveHighlightEnabled = true,
    this.showAboveApps = false,
    this.soundEnabled = true,
    this.vibrationEnabled = true,
    this.customPrimaryColor = 0xFF0F766E,
    this.customSecondaryColor = 0xFFD97706,
    this.customSurfaceStartColor = 0xFFFFFFFF,
    this.customSurfaceEndColor = 0xFFF0FDFA,
    this.customBorderColor = 0xFF2DD4BF,
    this.customTextColor = 0xFF102A27,
    this.customIconColor = 0xFF14B8A6,
    this.customAlignmentX = 0.0,
    this.customAlignmentY = -0.75,
    this.useCustomAlignment = false,
    this.fontFamily = 'Amiri',
    this.alertFontFamily = 'Cairo',
    this.appFontScale = 1.0,
    this.compassAutoCalibrate = true,
    this.prayerTimesReminderEnabled = true,
    this.prayerReminderMinutesBefore = 10,
    this.tasbihHapticEnabled = true,
    this.tasbihDefaultTarget = 33,
    this.generalNotifications = true,
    this.morningNotifications = true,
    this.eveningNotifications = true,
    this.wirdNotifications = true,
    this.periodicNotifications = true,
    this.backgroundWorkEnabled = true,
    this.morningHour = 8,
    this.morningMinute = 0,
    this.eveningHour = 17,
    this.eveningMinute = 0,
    this.wirdHour = 20,
    this.wirdMinute = 0,
    this.wirdTargetCount = 100,
    this.wirdSnoozeMinutes = 60,
    this.intervalMinutes = 15,
  });

  double get effectiveScale => computeBalancedAlertScale(cardScaleFactor);

  double get safeFontScale {
    return _safeDouble(appFontScale, 1.0, 0.85, 1.35);
  }

  TextStyle buildTextStyle({
    double baseFontSize = 13.0,
    double extraScale = 1.0,
    FontWeight? fontWeight,
    Color? color,
    double? height,
  }) {
    final resolvedSize = computeBalancedAlertFontSize(
      baseSize: baseFontSize,
      alertScale: cardScaleFactor * _safeDouble(extraScale, 1.0, 0.5, 2.0),
      appFontScale: safeFontScale,
    );
    return AppTheme.resolveFontStyle(
      alertFontFamily,
      fontSize: resolvedSize,
      fontWeight: fontWeight,
      color: color,
      height: height ?? 1.3,
    );
  }

  AzkariSettingsConfig copyWith({
    NotificationStylePreset? stylePreset,
    OverlayAnchorPosition? anchorPosition,
    OverlaySideAlignment? sideAlignment,
    OverlayCardSize? cardSize,
    double? cardScaleFactor,
    String? colorName,
    String? iconShapeName,
    bool? showOrnaments,
    bool? progressiveHighlightEnabled,
    bool? showAboveApps,
    bool? soundEnabled,
    bool? vibrationEnabled,
    int? customPrimaryColor,
    int? customSecondaryColor,
    int? customSurfaceStartColor,
    int? customSurfaceEndColor,
    int? customBorderColor,
    int? customTextColor,
    int? customIconColor,
    double? customAlignmentX,
    double? customAlignmentY,
    bool? useCustomAlignment,
    String? fontFamily,
    String? alertFontFamily,
    double? appFontScale,
    bool? compassAutoCalibrate,
    bool? prayerTimesReminderEnabled,
    int? prayerReminderMinutesBefore,
    bool? tasbihHapticEnabled,
    int? tasbihDefaultTarget,
    bool? generalNotifications,
    bool? morningNotifications,
    bool? eveningNotifications,
    bool? wirdNotifications,
    bool? periodicNotifications,
    bool? backgroundWorkEnabled,
    int? morningHour,
    int? morningMinute,
    int? eveningHour,
    int? eveningMinute,
    int? wirdHour,
    int? wirdMinute,
    int? wirdTargetCount,
    int? wirdSnoozeMinutes,
    int? intervalMinutes,
  }) {
    final nextScale =
        _safeDouble(cardScaleFactor ?? this.cardScaleFactor, 0.72, 0.1, 100.0);
    final rawAppFont = fontFamily ?? this.fontFamily;
    final rawAlertFont = alertFontFamily ?? this.alertFontFamily;
    final safeAppFont =
        (rawAppFont.isEmpty || rawAppFont == 'Arial') ? 'Amiri' : rawAppFont;
    final safeAlertFont = (rawAlertFont.isEmpty || rawAlertFont == 'Arial')
        ? 'Cairo'
        : rawAlertFont;
    return AzkariSettingsConfig(
      stylePreset: stylePreset ?? this.stylePreset,
      anchorPosition: anchorPosition ?? this.anchorPosition,
      sideAlignment: sideAlignment ?? this.sideAlignment,
      cardSize: cardSize ?? this.cardSize,
      cardScaleFactor: computeBalancedAlertScale(nextScale),
      colorName: (colorName ?? this.colorName).isNotEmpty
          ? (colorName ?? this.colorName)
          : 'ذهبي',
      iconShapeName: (iconShapeName ?? this.iconShapeName).isNotEmpty
          ? (iconShapeName ?? this.iconShapeName)
          : 'هلال',
      showOrnaments: showOrnaments ?? this.showOrnaments,
      progressiveHighlightEnabled:
          progressiveHighlightEnabled ?? this.progressiveHighlightEnabled,
      showAboveApps: showAboveApps ?? this.showAboveApps,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      customPrimaryColor: customPrimaryColor ?? this.customPrimaryColor,
      customSecondaryColor: customSecondaryColor ?? this.customSecondaryColor,
      customSurfaceStartColor:
          customSurfaceStartColor ?? this.customSurfaceStartColor,
      customSurfaceEndColor:
          customSurfaceEndColor ?? this.customSurfaceEndColor,
      customBorderColor: customBorderColor ?? this.customBorderColor,
      customTextColor: customTextColor ?? this.customTextColor,
      customIconColor: customIconColor ?? this.customIconColor,
      customAlignmentX: _safeDouble(
          customAlignmentX ?? this.customAlignmentX, 0.0, -1.0, 1.0),
      customAlignmentY: _safeDouble(
          customAlignmentY ?? this.customAlignmentY, -0.75, -1.0, 1.0),
      useCustomAlignment: useCustomAlignment ?? this.useCustomAlignment,
      fontFamily: safeAppFont,
      alertFontFamily: safeAlertFont,
      appFontScale:
          _safeDouble(appFontScale ?? this.appFontScale, 1.0, 0.85, 1.35),
      compassAutoCalibrate: compassAutoCalibrate ?? this.compassAutoCalibrate,
      prayerTimesReminderEnabled:
          prayerTimesReminderEnabled ?? this.prayerTimesReminderEnabled,
      prayerReminderMinutesBefore: _safeInt(
          prayerReminderMinutesBefore ?? this.prayerReminderMinutesBefore,
          10,
          0,
          60),
      tasbihHapticEnabled: tasbihHapticEnabled ?? this.tasbihHapticEnabled,
      tasbihDefaultTarget: _safeInt(
          tasbihDefaultTarget ?? this.tasbihDefaultTarget, 33, 1, 10000),
      generalNotifications: generalNotifications ?? this.generalNotifications,
      morningNotifications: morningNotifications ?? this.morningNotifications,
      eveningNotifications: eveningNotifications ?? this.eveningNotifications,
      wirdNotifications: wirdNotifications ?? this.wirdNotifications,
      periodicNotifications:
          periodicNotifications ?? this.periodicNotifications,
      backgroundWorkEnabled:
          backgroundWorkEnabled ?? this.backgroundWorkEnabled,
      morningHour: _safeInt(morningHour ?? this.morningHour, 8, 0, 23),
      morningMinute: _safeInt(morningMinute ?? this.morningMinute, 0, 0, 59),
      eveningHour: _safeInt(eveningHour ?? this.eveningHour, 17, 0, 23),
      eveningMinute: _safeInt(eveningMinute ?? this.eveningMinute, 0, 0, 59),
      wirdHour: _safeInt(wirdHour ?? this.wirdHour, 20, 0, 23),
      wirdMinute: _safeInt(wirdMinute ?? this.wirdMinute, 0, 0, 59),
      wirdTargetCount:
          _safeInt(wirdTargetCount ?? this.wirdTargetCount, 100, 1, 10000),
      wirdSnoozeMinutes:
          _safeInt(wirdSnoozeMinutes ?? this.wirdSnoozeMinutes, 60, 15, 180),
      intervalMinutes:
          _safeInt(intervalMinutes ?? this.intervalMinutes, 15, 1, 240),
    );
  }
}

typedef NotificationAppearanceConfig = AzkariSettingsConfig;

class NotificationPalette {
  final Color primaryColor;
  final Color secondaryColor;
  final Color surfaceStart;
  final Color surfaceEnd;
  final Color borderColor;
  final Color textColor;
  final Color mutedTextColor;
  final Color badgeBg;
  final Color badgeText;
  final String ornamentGlyph;
  final String styleLabel;

  const NotificationPalette({
    required this.primaryColor,
    required this.secondaryColor,
    required this.surfaceStart,
    required this.surfaceEnd,
    required this.borderColor,
    required this.textColor,
    required this.mutedTextColor,
    required this.badgeBg,
    required this.badgeText,
    required this.ornamentGlyph,
    required this.styleLabel,
  });

  static NotificationPalette fromConfig(AzkariSettingsConfig config) {
    switch (config.stylePreset) {
      case NotificationStylePreset.feminineFloral:
        return const NotificationPalette(
          primaryColor: Color(0xFFD85A8A),
          secondaryColor: Color(0xFF9D72C8),
          surfaceStart: Color(0xFFFFF5F8),
          surfaceEnd: Color(0xFFF7EEFF),
          borderColor: Color(0xFFE9A8C2),
          textColor: Color(0xFF3B1E2E),
          mutedTextColor: Color(0xFF7A4B63),
          badgeBg: Color(0xFFFCE4EE),
          badgeText: Color(0xFFB83B6B),
          ornamentGlyph: '',
          styleLabel: 'وردي ولافندر',
        );
      case NotificationStylePreset.feminineRoseGold:
        return const NotificationPalette(
          primaryColor: Color(0xFFC25975),
          secondaryColor: Color(0xFFD49A6A),
          surfaceStart: Color(0xFFFFFAF7),
          surfaceEnd: Color(0xFFFFF0F3),
          borderColor: Color(0xFFEAB8A8),
          textColor: Color(0xFF3E2228),
          mutedTextColor: Color(0xFF835560),
          badgeBg: Color(0xFFFDE8EC),
          badgeText: Color(0xFFA6435E),
          ornamentGlyph: '',
          styleLabel: 'روز جولد وكريمي',
        );
      case NotificationStylePreset.masculineEmeraldSand:
        return const NotificationPalette(
          primaryColor: Color(0xFF0F766E),
          secondaryColor: Color(0xFF0284C7),
          surfaceStart: Color(0xFFFFFFFF),
          surfaceEnd: Color(0xFFECFDF5),
          borderColor: Color(0xFF2DD4BF),
          textColor: Color(0xFF102A27),
          mutedTextColor: Color(0xFF3F625E),
          badgeBg: Color(0xFFCCFBF1),
          badgeText: Color(0xFF0F766E),
          ornamentGlyph: '',
          styleLabel: 'فيروزي مضيء',
        );
      case NotificationStylePreset.customTheme:
        final p = Color(config.customPrimaryColor);
        final s = Color(config.customSecondaryColor);
        final st = Color(config.customSurfaceStartColor);
        final en = Color(config.customSurfaceEndColor);
        final bd = Color(config.customBorderColor);
        final tx = Color(config.customTextColor);
        return NotificationPalette(
          primaryColor: p,
          secondaryColor: s,
          surfaceStart: st,
          surfaceEnd: en,
          borderColor: bd,
          textColor: tx,
          mutedTextColor: tx.withOpacity(0.75),
          badgeBg: p.withOpacity(0.12),
          badgeText: p,
          ornamentGlyph: '',
          styleLabel: 'مخصص',
        );
      case NotificationStylePreset.masculineRoyal:
        return const NotificationPalette(
          primaryColor: Color(0xFF1B5E4A),
          secondaryColor: Color(0xFFC59B27),
          surfaceStart: Color(0xFFF4F9F6),
          surfaceEnd: Color(0xFFFAF5E6),
          borderColor: Color(0xFFD5BE78),
          textColor: Color(0xFF132A22),
          mutedTextColor: Color(0xFF426356),
          badgeBg: Color(0xFFE3F1EB),
          badgeText: Color(0xFF144E3D),
          ornamentGlyph: '',
          styleLabel: 'زمردي وذهبي',
        );
    }
  }
}

class WirdCountdownState {
  final String itemId;
  final String title;
  final String text;
  final int remainingCount;
  final int targetCount;
  final DateTime? updatedAt;

  const WirdCountdownState({
    required this.itemId,
    required this.title,
    required this.text,
    required this.remainingCount,
    required this.targetCount,
    this.updatedAt,
  });

  bool get isCompleted => remainingCount <= 0;

  WirdCountdownState copyWith({
    String? itemId,
    String? title,
    String? text,
    int? remainingCount,
    int? targetCount,
    DateTime? updatedAt,
  }) {
    final nextTarget = _safeInt(targetCount ?? this.targetCount, 100, 1, 10000);
    final nextRem = _safeInt(
        remainingCount ?? this.remainingCount, nextTarget, 0, nextTarget);
    return WirdCountdownState(
      itemId: itemId ?? this.itemId,
      title: title ?? this.title,
      text: text ?? this.text,
      remainingCount: nextRem,
      targetCount: nextTarget,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'title': title,
        'text': text,
        'remainingCount': remainingCount,
        'targetCount': targetCount,
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory WirdCountdownState.fromJson(Map<String, dynamic> json) {
    final int target = _safeInt(json['targetCount'], 100, 1, 10000);
    final int rem = _safeInt(json['remainingCount'], target, 0, target);
    return WirdCountdownState(
      itemId: (json['itemId'] ?? 'w_default').toString(),
      title: (json['title'] ?? '').toString(),
      text: (json['text'] ?? 'سبحان الله').toString(),
      remainingCount: rem,
      targetCount: target,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class ActiveDhikrAlert {
  final String id;
  final String routeTarget;
  final String categoryTitle;
  final String title;
  final String body;
  final int? remainingWird;
  final int? targetWird;
  final bool isWirdReminder;
  final bool allowLater;
  final bool dismissOnTap;
  final bool isMorningEveningCircle;
  final bool isEvening;
  final String circleLabel;

  const ActiveDhikrAlert({
    required this.id,
    required this.routeTarget,
    required this.categoryTitle,
    required this.title,
    required this.body,
    this.remainingWird,
    this.targetWird,
    this.isWirdReminder = false,
    this.allowLater = false,
    this.dismissOnTap = true,
    this.isMorningEveningCircle = false,
    this.isEvening = false,
    this.circleLabel = '',
  });

  ActiveDhikrAlert copyWith({
    String? id,
    String? routeTarget,
    String? categoryTitle,
    String? title,
    String? body,
    int? remainingWird,
    int? targetWird,
    bool? isWirdReminder,
    bool? allowLater,
    bool? dismissOnTap,
    bool? isMorningEveningCircle,
    bool? isEvening,
    String? circleLabel,
  }) {
    return ActiveDhikrAlert(
      id: id ?? this.id,
      routeTarget: routeTarget ?? this.routeTarget,
      categoryTitle: categoryTitle ?? this.categoryTitle,
      title: title ?? this.title,
      body: body ?? this.body,
      remainingWird: remainingWird ?? this.remainingWird,
      targetWird: targetWird ?? this.targetWird,
      isWirdReminder: isWirdReminder ?? this.isWirdReminder,
      allowLater: allowLater ?? this.allowLater,
      dismissOnTap: dismissOnTap ?? this.dismissOnTap,
      isMorningEveningCircle:
          isMorningEveningCircle ?? this.isMorningEveningCircle,
      isEvening: isEvening ?? this.isEvening,
      circleLabel: circleLabel ?? this.circleLabel,
    );
  }
}

class WirdAlertCardWidget extends StatefulWidget {
  final String wirdText;
  final int remainingCount;
  final int targetCount;
  final String fontFamily;
  final double fontScale;
  final Color accentColor;
  final Color? surfaceColor;
  final Color? textColor;
  final Color? iconColor;
  final VoidCallback onDecrement;
  final VoidCallback? onClose;
  final VoidCallback? onLater;
  final int snoozeMinutes;
  final AzkariSettingsConfig? config;

  const WirdAlertCardWidget({
    super.key,
    required this.wirdText,
    required this.remainingCount,
    required this.targetCount,
    required this.fontFamily,
    required this.fontScale,
    required this.accentColor,
    this.surfaceColor,
    this.textColor,
    this.iconColor,
    required this.onDecrement,
    this.onClose,
    this.onLater,
    this.snoozeMinutes = 60,
    this.config,
  });

  @override
  State<WirdAlertCardWidget> createState() => _WirdAlertCardWidgetState();
}

class _WirdAlertCardWidgetState extends State<WirdAlertCardWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmerCtrl;
  late final Animation<double> _shimmerOpacity;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _shimmerOpacity = Tween<double>(begin: 0.0, end: 0.22).animate(
      CurvedAnimation(parent: _shimmerCtrl, curve: Curves.easeOut),
    );
  }

  @override
  void didUpdateWidget(covariant WirdAlertCardWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.remainingCount != widget.remainingCount) {
      _shimmerCtrl.forward(from: 0.0).then((_) {
        if (mounted) _shimmerCtrl.reverse();
      });
    }
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config ?? const AzkariSettingsConfig();
    final palette = NotificationPalette.fromConfig(cfg);
    final double scale = cfg.effectiveScale;
    final Color cardSurf = widget.surfaceColor ?? palette.surfaceStart;
    final Color cardSurfEnd = widget.surfaceColor ?? palette.surfaceEnd;
    final Color borderCol = widget.accentColor;
    final Color inkCol = widget.textColor ?? palette.textColor;
    final Color icCol = widget.iconColor ?? widget.accentColor;

    final int safeTarget = widget.targetCount <= 0 ? 100 : widget.targetCount;
    final int safeRem = widget.remainingCount.clamp(0, safeTarget);
    final double ratio = safeRem / safeTarget;
    final double circleSize =
        ((42.0 * ratio) + 18.0).clamp(18.0, 46.0) * scale.clamp(0.85, 1.2);
    final double numberFontSize =
        ((13.5 * ratio) + 9.5).clamp(9.5, 15.0) * scale.clamp(0.85, 1.2);

    final double dhikrFontSize = computeBalancedAlertFontSize(
      baseSize: 13.5,
      alertScale: cfg.cardScaleFactor,
      appFontScale: widget.fontScale,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          child: GestureDetector(
            onTap: () async {
              _shimmerCtrl.forward(from: 0.0).then((_) {
                if (mounted) _shimmerCtrl.reverse();
              });
              await NotificationService.decrementWirdOnTap(
                openAlertCard: false,
                updateActiveAlert: true,
              );
              widget.onDecrement();
            },
            child: AnimatedBuilder(
              animation: _shimmerOpacity,
              builder: (context, child) {
                return Container(
                  constraints: BoxConstraints(
                    minWidth: 165,
                    maxWidth: (295.0 * scale).clamp(210.0, 355.0),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: (12.0 * scale).clamp(10.0, 16.0),
                    vertical: (8.0 * scale).clamp(7.0, 12.0),
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: [cardSurf, cardSurfEnd],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: borderCol,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: borderCol.withOpacity(0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                      BoxShadow(
                        color: icCol.withOpacity(_shimmerOpacity.value),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: child,
                );
              },
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.wirdText.trim(),
                      textAlign: TextAlign.right,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.resolveFontStyle(
                        widget.fontFamily,
                        fontSize: dhikrFontSize,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                        color: inkCol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: circleSize,
                    height: circleSize,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: icCol.withOpacity(0.16),
                      border: Border.all(
                        color: icCol,
                        width: 1.7,
                      ),
                    ),
                    child: Text(
                      '$safeRem',
                      style: AppTheme.resolveFontStyle(
                        widget.fontFamily,
                        fontSize: numberFontSize,
                        fontWeight: FontWeight.bold,
                        color: icCol,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.onLater != null || widget.onClose != null) ...[
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onLater != null)
                InkWell(
                  onTap: widget.onLater,
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: cardSurf,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: borderCol,
                        width: 1.4,
                      ),
                    ),
                    child: Text(
                      'لاحقاً',
                      style: AppTheme.resolveFontStyle(
                        widget.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: borderCol,
                      ),
                    ),
                  ),
                ),
              if (widget.onClose != null) ...[
                const SizedBox(height: 5),
                InkWell(
                  onTap: () {
                    NotificationService.dismissCurrentAlert();
                    widget.onClose?.call();
                  },
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cardSurf,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: borderCol.withOpacity(0.45),
                        width: 1.1,
                      ),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: inkCol.withOpacity(0.75),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}class ExternalAudioSession {
  final String id;
  final String title;
  final String assetOrUrl;
  final bool isPlaying;

  const ExternalAudioSession({
    required this.id,
    required this.title,
    required this.assetOrUrl,
    this.isPlaying = false,
  });

  ExternalAudioSession copyWith({
    String? id,
    String? title,
    String? assetOrUrl,
    bool? isPlaying,
  }) {
    return ExternalAudioSession(
      id: id ?? this.id,
      title: title ?? this.title,
      assetOrUrl: assetOrUrl ?? this.assetOrUrl,
      isPlaying: isPlaying ?? this.isPlaying,
    );
  }
}

typedef AudioTrackSession = ExternalAudioSession;

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static const MethodChannel _overlayChannel =
      MethodChannel('muslim_adhkar/overlay_channel');
  static const MethodChannel _adhanChannel =
      MethodChannel('muslim_adhkar/adhan_channel');
  static final AudioPlayer _audioPlayer = AudioPlayer();

  static bool _initialized = false;
  static bool _isRescheduling = false;
  static bool _isSchedulingPrayers = false;

  static const String _audioChannelId = 'azkari_audio_player_channel_v1';
  static const int _audioPlayerNotifId = 777;
  static const String _actionToggleAudio = 'audio_toggle_pause_resume';
  static const String _actionStopAudio = 'audio_stop_dismiss';

  static const String _adhkarDataAssetPath = 'assets/data/adhkar.json';
  static const String _myNotificationsCursorKey =
      'azkari_my_notifications_cycle_cursor_v1';
  static const String _tabCustomEntriesKey = 'azkari_custom_adhkar_entries_v1';
  static const String _tabReplacedEntriesKey =
      'azkari_replaced_adhkar_entries_v1';
  static List<String>? _cachedDataPool;
  static int _myNotificationsCursor = 0;
  static Timer? _autoHideAlertTimer;
  static Timer? _reappearTimer;

  static const String _notifTabStateKey = 'azkari_notif_tab_state_v1';
  static const List<String> _displayDurationSecondsKeys = [
    'wirdDisplaySeconds',
    'overlayDisplaySeconds',
    'alertDisplaySeconds',
    'notificationDisplaySeconds',
    'displayDurationSeconds',
    'alertDurationSeconds',
    'notificationDurationSeconds',
  ];

  static Future<int> getNotificationDisplayDurationSeconds({
    int fallbackSeconds = 10,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();

    final String? tabRaw = prefs.getString(_notifTabStateKey);
    if (tabRaw != null && tabRaw.isNotEmpty) {
      try {
        final decoded = json.decode(tabRaw);
        if (decoded is Map<String, dynamic>) {
          final dynamic rawSec = decoded['wirdDisplaySeconds'];
          if (rawSec is int && rawSec > 0) {
            return rawSec.clamp(4, 60);
          }
          if (rawSec is num && rawSec.isFinite && rawSec > 0) {
            return rawSec.round().clamp(4, 60);
          }
        }
      } catch (_) {}
    }

    for (final key in _displayDurationSecondsKeys) {
      if (!prefs.containsKey(key)) continue;
      final dynamic raw = prefs.get(key);
      if (raw is int && raw > 0) {
        return raw.clamp(4, 60);
      }
      if (raw is double && raw.isFinite && raw > 0) {
        return raw.round().clamp(4, 60);
      }
      if (raw is String) {
        final parsed =
            int.tryParse(raw.trim()) ?? double.tryParse(raw.trim())?.round();
        if (parsed != null && parsed > 0) {
          return parsed.clamp(4, 60);
        }
      }
    }

    return fallbackSeconds.clamp(4, 60);
  }

  static Future<Duration> getReappearDelayDuration() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? tabRaw = prefs.getString(_notifTabStateKey);
    if (tabRaw != null && tabRaw.isNotEmpty) {
      try {
        final decoded = json.decode(tabRaw);
        if (decoded is Map<String, dynamic>) {
          final int mins = _safeInt(decoded['intervalMinutes'], 5, 1, 240);
          return Duration(minutes: mins);
        }
      } catch (_) {}
    }

    final int cfgMins = _safeInt(prefs.get('intervalMinutes'), 5, 1, 240);
    return Duration(minutes: cfgMins);
  }

  static void dismissAlertOnTapAndReschedule({Duration? customDelay}) {
    dismissCurrentAlert();
    _reappearTimer?.cancel();

    unawaited(() async {
      final Duration delay = customDelay ?? await getReappearDelayDuration();
      _reappearTimer?.cancel();
      _reappearTimer = Timer(delay, () {
        unawaited(showPeriodicDhikrAlertNow(showSystemNotif: false));
      });
    }());
  }

  static Future<List<String>> _loadAdhkarFromDataFile() async {
    if (_cachedDataPool != null && _cachedDataPool!.isNotEmpty) {
      return _cachedDataPool!;
    }
    final List<String> items = [];
    final Set<String> seen = {};

    void addItem(dynamic raw) {
      final String cleaned = (raw ?? '').toString().trim();
      if (cleaned.isEmpty || cleaned.length > 260) return;
      if (seen.add(cleaned)) {
        items.add(cleaned);
      }
    }

    try {
      final String jsonStr = await rootBundle.loadString(_adhkarDataAssetPath);
      final decoded = json.decode(jsonStr);
      void walk(dynamic node) {
        if (node is String) {
          addItem(node);
        } else if (node is List) {
          for (final element in node) {
            walk(element);
          }
        } else if (node is Map) {
          for (final key in const [
            'text',
            'dhikr',
            'content',
            'arabic',
            'title'
          ]) {
            if (node[key] is String) {
              addItem(node[key]);
            }
          }
          for (final value in node.values) {
            if (value is List || value is Map) {
              walk(value);
            }
          }
        }
      }

      walk(decoded);
    } catch (_) {}

    if (items.isNotEmpty) {
      _cachedDataPool = items;
    }
    return items;
  }

  static Future<String> getNextMyNotificationDhikr() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> pool = [];
    final Set<String> seen = {};

    void addText(String raw) {
      final String cleaned = raw.trim();
      if (cleaned.isEmpty) return;
      if (seen.add(cleaned)) {
        pool.add(cleaned);
      }
    }

    final Set<String> hiddenIds = <String>{};
    final String? replacedRaw = prefs.getString(_tabReplacedEntriesKey);
    if (replacedRaw != null && replacedRaw.isNotEmpty) {
      try {
        final decoded = json.decode(replacedRaw);
        if (decoded is Map && decoded['my_notifications'] is List) {
          for (final id in decoded['my_notifications'] as List) {
            hiddenIds.add(id.toString());
          }
        }
      } catch (_) {}
    }

    for (final item in myNotificationAdhkarList) {
      if (hiddenIds.contains(item.id) && !item.id.startsWith('custom_')) {
        continue;
      }
      addText(item.text);
    }

    final String? customRaw = prefs.getString(_tabCustomEntriesKey);
    if (customRaw != null && customRaw.isNotEmpty) {
      try {
        final decoded = json.decode(customRaw);
        if (decoded is Map && decoded['my_notifications'] is List) {
          for (final entry in decoded['my_notifications'] as List) {
            if (entry is Map) {
              addText((entry['text'] ?? '').toString());
            }
          }
        }
      } catch (_) {}
    }

    if (pool.isEmpty) {
      final fromData = await _loadAdhkarFromDataFile();
      for (final item in fromData) {
        addText(item);
      }
    }

    if (pool.isEmpty) {
      return 'سبحان الله وبحمده، سبحان الله العظيم';
    }

    final int savedCursor =
        prefs.getInt(_myNotificationsCursorKey) ?? _myNotificationsCursor;
    final int currentIdx =
        ((savedCursor % pool.length) + pool.length) % pool.length;
    final String chosen = pool[currentIdx];
    final int nextIdx = (currentIdx + 1) % pool.length;
    _myNotificationsCursor = nextIdx;
    await prefs.setInt(_myNotificationsCursorKey, nextIdx);
    return chosen;
  }

  static void _scheduleAutoDismissAfterConfiguredDuration() {
    _autoHideAlertTimer?.cancel();
    unawaited(() async {
      final seconds = await getNotificationDisplayDurationSeconds(
        fallbackSeconds: 10,
      );
      _autoHideAlertTimer?.cancel();
      _autoHideAlertTimer = Timer(Duration(seconds: seconds), () {
        dismissCurrentAlert();
      });
    }());
  }

  static ExternalAudioSession? _currentAudioSession;
  static ExternalAudioSession? get currentAudioSession => _currentAudioSession;
  static bool _nativeAudioSession = false;
  static bool _audioListenersAttached = false;
  static int _playRequestSeq = 0;
  static Timer? _nativeAudioMonitorTimer;

  static final StreamController<ExternalAudioSession?> _audioSessionController =
      StreamController<ExternalAudioSession?>.broadcast();
  static Stream<ExternalAudioSession?> get audioSessionStream =>
      _audioSessionController.stream;

  static void _ensureAudioListeners() {
    if (_audioListenersAttached) return;
    _audioListenersAttached = true;
    _audioPlayer.onPlayerComplete.listen((_) {
      if (!_nativeAudioSession && _currentAudioSession != null) {
        unawaited(stopAudioTrack());
      }
    });
  }

  static void _startNativeAudioMonitor(int reqSeq) {
    _nativeAudioMonitorTimer?.cancel();
    _nativeAudioMonitorTimer = Timer.periodic(
      const Duration(milliseconds: 950),
      (timer) async {
        if (!_nativeAudioSession ||
            _currentAudioSession == null ||
            reqSeq != _playRequestSeq) {
          timer.cancel();
          return;
        }
        try {
          final raw = await _overlayChannel
              .invokeMapMethod<String, dynamic>('getDhikrAudioProgress');
          if (reqSeq != _playRequestSeq || !_nativeAudioSession) {
            timer.cancel();
            return;
          }
          if (raw == null) {
            timer.cancel();
            _nativeAudioSession = false;
            _currentAudioSession = null;
            _audioSessionController.add(null);
            return;
          }
          final bool isPlayingNow = _safeInt(raw['isPlaying'], 0, 0, 1) == 1;
          final session = _currentAudioSession;
          if (session != null && session.isPlaying != isPlayingNow) {
            _currentAudioSession = session.copyWith(isPlaying: isPlayingNow);
            _audioSessionController.add(_currentAudioSession);
          }
        } catch (_) {}
      },
    );
  }

  static Future<void> _showOrUpdateAudioShadeNotification({
    required String title,
    required bool isPlaying,
  }) async {
    try {
      if (!_initialized) {
        await init();
      }
      final AndroidNotificationDetails details = AndroidNotificationDetails(
        _audioChannelId,
        'مشغل الصوت الخارجي',
        channelDescription:
            'التحكم بتشغيل وايقاف صوت الاذكار من شريط الاشعارات',
        importance: Importance.low,
        priority: Priority.low,
        ongoing: false,
        autoCancel: false,
        showWhen: false,
        playSound: false,
        enableVibration: false,
        category: AndroidNotificationCategory.transport,
        actions: <AndroidNotificationAction>[
          AndroidNotificationAction(
            _actionToggleAudio,
            isPlaying ? 'ايقاف مؤقت' : 'استئناف',
            showsUserInterface: false,
            cancelNotification: false,
          ),
          const AndroidNotificationAction(
            _actionStopAudio,
            'ايقاف والغاء',
            showsUserInterface: false,
            cancelNotification: true,
          ),
        ],
      );

      await _plugin.show(
        _audioPlayerNotifId,
        title,
        isPlaying ? 'جاري التشغيل' : 'متوقف مؤقتا',
        NotificationDetails(android: details),
        payload: 'audio_session',
      );
    } catch (_) {}
  }

  static Future<void> _hideAudioShadeNotification() async {
    try {
      await _plugin.cancel(_audioPlayerNotifId);
    } catch (_) {}
  }

  static Future<void> _stopUnderlyingPlayersOnly() async {
    _nativeAudioMonitorTimer?.cancel();
    _nativeAudioMonitorTimer = null;
    if (_nativeAudioSession) {
      try {
        await _overlayChannel.invokeMethod<void>('stopDhikrAudio');
      } catch (_) {}
    }
    try {
      await _audioPlayer.stop();
    } catch (_) {}
    try {
      await _audioPlayer.release();
    } catch (_) {}
    _nativeAudioSession = false;
  }

  static Future<void> playAudioTrack({
    String id = 'dhikr_audio',
    String title = 'تلاوة وذكر',
    String assetPath = '',
    String url = '',
  }) async {
    _ensureAudioListeners();
    final int reqSeq = ++_playRequestSeq;

    try {
      await _stopUnderlyingPlayersOnly();
      await _hideAudioShadeNotification();
      if (reqSeq != _playRequestSeq) return;

      final String resolvedSource =
          url.trim().isNotEmpty ? url.trim() : assetPath.trim();
      if (resolvedSource.isEmpty) {
        throw ArgumentError('لم يتم تحديد ملف او رابط صوتي');
      }

      final bool isRemote = resolvedSource.startsWith('http://') ||
          resolvedSource.startsWith('https://');
      final String nativePath = isRemote
          ? resolvedSource
          : resolvedSource.replaceFirst(RegExp(r'^assets/'), '');

      bool startedNative = false;
      try {
        final ok = await _overlayChannel.invokeMethod<bool>('playDhikrAudio', {
          'assetPath': nativePath,
          'title': title,
          'trackId': id,
        });
        startedNative = ok == true;
        _nativeAudioSession = startedNative;
      } on PlatformException {
        _nativeAudioSession = false;
      } on MissingPluginException {
        _nativeAudioSession = false;
      }

      if (reqSeq != _playRequestSeq) {
        await _stopUnderlyingPlayersOnly();
        return;
      }

      if (startedNative) {
        final int maxAttempts = isRemote ? 55 : 22;
        for (int attempt = 0; attempt < maxAttempts; attempt++) {
          if (reqSeq != _playRequestSeq) {
            await _stopUnderlyingPlayersOnly();
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 200));
          if (reqSeq != _playRequestSeq) {
            await _stopUnderlyingPlayersOnly();
            return;
          }
          bool failed = false;
          try {
            failed = await _overlayChannel
                    .invokeMethod<bool>('didDhikrAudioFail') ==
                true;
          } catch (_) {}
          if (failed) {
            throw StateError('تعذر تشغيل الملف الصوتي');
          }
          try {
            final snap = await _overlayChannel
                .invokeMapMethod<String, dynamic>('getDhikrAudioProgress');
            if (snap == null) {
              if (attempt >= 8) {
                throw StateError('تعذر تشغيل الملف الصوتي');
              }
              continue;
            }
            final int buffering = _safeInt(snap['isBuffering'], 0, 0, 1);
            if (buffering == 0) {
              break;
            }
          } catch (e) {
            if (e is StateError) rethrow;
          }
        }
      } else {
        if (isRemote) {
          await _audioPlayer.play(UrlSource(resolvedSource));
        } else {
          await _audioPlayer.play(AssetSource(nativePath));
        }
      }

      if (reqSeq != _playRequestSeq) {
        await _stopUnderlyingPlayersOnly();
        return;
      }

      _currentAudioSession = ExternalAudioSession(
        id: id,
        title: title,
        assetOrUrl: resolvedSource,
        isPlaying: true,
      );
      _audioSessionController.add(_currentAudioSession);

      if (_nativeAudioSession) {
        _startNativeAudioMonitor(reqSeq);
      } else {
        await _showOrUpdateAudioShadeNotification(
          title: title,
          isPlaying: true,
        );
      }
    } catch (_) {
      if (reqSeq == _playRequestSeq) {
        await _stopUnderlyingPlayersOnly();
        _currentAudioSession = null;
        _audioSessionController.add(null);
        await _hideAudioShadeNotification();
      }
      rethrow;
    }
  }

  static Future<void> pauseOrResumeAudioTrack() async {
    try {
      final session = _currentAudioSession;
      if (session == null) return;
      if (session.isPlaying) {
        if (_nativeAudioSession) {
          await _overlayChannel.invokeMethod<void>('toggleDhikrAudio');
        } else {
          await _audioPlayer.pause();
        }
        _currentAudioSession = session.copyWith(isPlaying: false);
        _audioSessionController.add(_currentAudioSession);
        if (!_nativeAudioSession) {
          await _showOrUpdateAudioShadeNotification(
            title: _currentAudioSession!.title,
            isPlaying: false,
          );
        }
      } else {
        if (_nativeAudioSession) {
          await _overlayChannel.invokeMethod<void>('toggleDhikrAudio');
        } else {
          await _audioPlayer.resume();
        }
        _currentAudioSession = session.copyWith(isPlaying: true);
        _audioSessionController.add(_currentAudioSession);
        if (!_nativeAudioSession) {
          await _showOrUpdateAudioShadeNotification(
            title: _currentAudioSession!.title,
            isPlaying: true,
          );
        }
      }
    } catch (_) {}
  }

  static Future<void> stopAudioTrack() async {
    _playRequestSeq++;
    await _stopUnderlyingPlayersOnly();
    _currentAudioSession = null;
    _audioSessionController.add(null);
    await _hideAudioShadeNotification();
  }

  static Future<Map<String, int>?> getAudioProgress() async {
    try {
      if (_currentAudioSession == null) return null;
      if (_nativeAudioSession) {
        final raw = await _overlayChannel
            .invokeMapMethod<String, dynamic>('getDhikrAudioProgress');
        if (raw == null) return null;
        return {
          'positionMs': _safeInt(raw['positionMs'], 0, 0, 86400000),
          'durationMs': _safeInt(raw['durationMs'], 0, 0, 86400000),
          'isPlaying': _safeInt(raw['isPlaying'], 0, 0, 1),
        };
      }
      final position = await _audioPlayer.getCurrentPosition();
      final duration = await _audioPlayer.getDuration();
      return {
        'positionMs': (position?.inMilliseconds ?? 0).clamp(0, 86400000),
        'durationMs': (duration?.inMilliseconds ?? 0).clamp(0, 86400000),
        'isPlaying': _currentAudioSession?.isPlaying == true ? 1 : 0,
      };
    } catch (_) {
      return null;
    }
  }

  static Future<void> seekAudioTrackTo(Duration position) async {
    final safePosition =
        Duration(milliseconds: position.inMilliseconds.clamp(0, 86400000));
    try {
      if (_nativeAudioSession) {
        await _overlayChannel.invokeMethod<void>('seekDhikrAudio', {
          'positionMs': safePosition.inMilliseconds,
        });
      } else {
        await _audioPlayer.seek(safePosition);
      }
    } catch (_) {}
  }

  static const String _periodChannelId = 'azkari_period_channel_v2';
  static const String _wirdChannelId = 'azkari_wird_channel_v2';
  static const String _periodicChannelId = 'azkari_periodic_channel_v2';
  static const String _prayerChannelId = 'azkari_prayer_channel_v2';
  static const String _launcherChannelId = 'azkari_launcher_channel_v2';

  static const int _morningId = 101;
  static const int _eveningId = 102;
  static const int _wirdScheduledId = 150;
  static const int _wirdCountdownNotifId = 151;
  static const int _persistentLauncherId = 200;
  static const int _periodicBaseId = 300;
  static const int _prayerBaseId = 500;
  static const int _testNotifId = 999;

  static const String _wirdStateKey = 'wird_countdown_state_v2';
  static const String _wirdHourKey = 'wirdReminderHour';
  static const String _wirdMinuteKey = 'wirdReminderMinute';
  static const String _wirdEnabledKey = 'wirdNotificationsEnabled';
  static const String _stylePresetKey = 'notificationStylePreset';
  static const String _anchorPosKey = 'overlayAnchorPosition';
  static const String _sideAlignKey = 'overlaySideAlignment';
  static const String _cardSizeKey = 'overlayCardSize';
  static const String _cardScaleKey = 'overlayCardScaleFactor';
  static const String _colorNameKey = 'overlayColorName';
  static const String _iconShapeKey = 'overlayIconShapeName';
  static const String _showOrnamentsKey = 'overlayShowOrnaments';
  static const String _progressiveHighlightKey = 'progressiveHighlightEnabled';
  static const String _showAboveAppsKey = 'overlayShowAboveApps';
  static const String _soundEnabledKey = 'notifSoundEnabled';
  static const String _vibrationEnabledKey = 'notifVibrationEnabled';
  static const String _customPrimaryKey = 'overlayCustomPrimary';
  static const String _customSecondaryKey = 'overlayCustomSecondary';
  static const String _customSurfStartKey = 'overlayCustomSurfStart';
  static const String _customSurfEndKey = 'overlayCustomSurfEnd';
  static const String _customBorderKey = 'overlayCustomBorder';
  static const String _customTextKey = 'overlayCustomText';
  static const String _customIconKey = 'overlayCustomIcon';
  static const String _customAlignXKey = 'overlayCustomAlignX';
  static const String _customAlignYKey = 'overlayCustomAlignY';
  static const String _useCustomAlignKey = 'overlayUseCustomAlign';
  static const String _fontFamilyKey = 'appFontFamily';
  static const String _alertFontFamilyKey = 'alertFontFamily';
  static const String _appFontScaleKey = 'appFontScale';
  static const String _compassCalibrateKey = 'compassAutoCalibrate';
  static const String _prayerReminderKey = 'prayerTimesReminderEnabled';
  static const String _prayerBeforeMinKey = 'prayerReminderMinutesBefore';
  static const String _tasbihHapticKey = 'tasbihHapticEnabled';
  static const String _tasbihTargetKey = 'tasbihDefaultTarget';
  static const String _customWirdKey = 'modular_custom_wird_v2';
  static const String _wirdCustomOrderKey = 'wird_custom_order_v1';
  static const String _wirdSnoozeMinutesKey = 'wirdSnoozeMinutes';

  static final StreamController<ActiveDhikrAlert?> _alertStreamController =
      StreamController<ActiveDhikrAlert?>.broadcast();
  static final StreamController<String> _navigationStreamController =
      StreamController<String>.broadcast();
  static final StreamController<WirdCountdownState> _wirdStreamController =
      StreamController<WirdCountdownState>.broadcast();
  static final StreamController<AzkariSettingsConfig>
      _settingsStreamController =
      StreamController<AzkariSettingsConfig>.broadcast();

  static Stream<ActiveDhikrAlert?> get activeAlertStream =>
      _alertStreamController.stream;
  static Stream<String> get navigationStream =>
      _navigationStreamController.stream;
  static Stream<WirdCountdownState> get wirdStateStream =>
      _wirdStreamController.stream;
  static Stream<AzkariSettingsConfig> get settingsStream =>
      _settingsStreamController.stream;
  static Stream<AzkariSettingsConfig> get appearanceStream =>
      _settingsStreamController.stream;

  static void Function(String routeName)? onNavigateToRoute;
  static ActiveDhikrAlert? _currentAlert;
  static ActiveDhikrAlert? get currentAlert => _currentAlert;

  static final List<void Function(String routeName)> _routeListeners = [];
  static final List<void Function(WirdCountdownState state)> _wirdListeners =
      [];
  static final List<void Function(ActiveDhikrAlert? alert)> _alertListeners =
      [];
  static final List<void Function(AzkariSettingsConfig config)>
      _settingsListeners = [];

  static void addRouteListener(void Function(String routeName) listener) {
    if (!_routeListeners.contains(listener)) _routeListeners.add(listener);
  }

  static void removeRouteListener(void Function(String routeName) listener) {
    _routeListeners.remove(listener);
  }

  static void addWirdListener(
      void Function(WirdCountdownState state) listener) {
    if (!_wirdListeners.contains(listener)) _wirdListeners.add(listener);
  }

  static void removeWirdListener(
      void Function(WirdCountdownState state) listener) {
    _wirdListeners.remove(listener);
  }

  static void addAlertListener(
      void Function(ActiveDhikrAlert? alert) listener) {
    if (!_alertListeners.contains(listener)) _alertListeners.add(listener);
  }

  static void removeAlertListener(
      void Function(ActiveDhikrAlert? alert) listener) {
    _alertListeners.remove(listener);
  }

  static void addSettingsListener(
      void Function(AzkariSettingsConfig config) listener) {
    if (!_settingsListeners.contains(listener)) {
      _settingsListeners.add(listener);
    }
  }

  static void removeSettingsListener(
      void Function(AzkariSettingsConfig config) listener) {
    _settingsListeners.remove(listener);
  }

  static void addAppearanceListener(
      void Function(AzkariSettingsConfig config) listener) {
    addSettingsListener(listener);
  }

  static void removeAppearanceListener(
      void Function(AzkariSettingsConfig config) listener) {
    removeSettingsListener(listener);
  }

  static Future<void> hideBlackOverlayCompletely() async {
    for (final method in const [
      'hideFloatingDhikr',
      'hideOverlay',
      'stopOverlayService',
      'stopAdhanAudio',
      'dismissAllAdhan',
    ]) {
      try {
        await _overlayChannel.invokeMethod<void>(method);
      } catch (_) {}
    }
    try {
      await _adhanChannel.invokeMethod<void>('stopAdhanAudio');
    } catch (_) {}
  }

  static Future<void> hideOverlayCard() => dismissAllAlertsAndAudioNow();

  static Future<void> dismissAllAlertsAndAudioNow() async {
    _reappearTimer?.cancel();
    _reappearTimer = null;
    dismissCurrentAlert();
    await stopAudioTrack();
    await hideBlackOverlayCompletely();
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  static Future<void> requestOverlayPermission() async {
    await hideBlackOverlayCompletely();
    try {
      await _overlayChannel.invokeMethod<void>('requestOverlayPermission');
    } on PlatformException catch (e) {
      debugPrint('Overlay permission error: ${e.code} - ${e.message}');
    } on MissingPluginException catch (e) {
      debugPrint('Overlay channel is not implemented: $e');
    } catch (e) {
      debugPrint('Unexpected overlay permission error: $e');
    }
  }

  static Future<void> pushNativeFloatingOverlay(
    ActiveDhikrAlert alert,
    AzkariSettingsConfig config,
  ) async {
    await hideBlackOverlayCompletely();
  }

  static Future<void> init({
    void Function(String routeName)? onNavigate,
  }) async {
    if (onNavigate != null) {
      onNavigateToRoute = onNavigate;
    }

    await hideBlackOverlayCompletely();

    if (!_initialized) {
      tz.initializeTimeZones();
      try {
        final String localName = tz.local.name;
        if (localName.isEmpty || localName == 'UTC') {
          tz.setLocalLocation(tz.getLocation('Asia/Aden'));
        }
      } catch (_) {
        try {
          tz.setLocalLocation(tz.getLocation('UTC'));
        } catch (_) {}
      }

      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
      );

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
        onDidReceiveBackgroundNotificationResponse:
            _handleBackgroundNotificationResponse,
      );

      final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
          _plugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.requestExactAlarmsPermission();
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _audioChannelId,
            'مشغل الصوت الخارجي',
            description: 'التحكم بتشغيل وايقاف صوت الاذكار من شريط الاشعارات',
            importance: Importance.low,
            playSound: false,
            enableVibration: false,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _periodChannelId,
            'اذكار الصباح والمساء',
            description: 'تنبيهات اذكار الصباح والمساء في وقتها',
            importance: Importance.max,
            playSound: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _wirdChannelId,
            'الورد اليومي',
            description: 'اشعارات الورد اليومي',
            importance: Importance.high,
            playSound: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _periodicChannelId,
            'الاشعارات',
            description: 'اشعارات الاذكار',
            importance: Importance.high,
            playSound: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _prayerChannelId,
            'اوقات الصلوات',
            description: 'تنبيهات اوقات الصلوات',
            importance: Importance.high,
            playSound: false,
            enableVibration: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            _launcherChannelId,
            'تشغيل اذكارى',
            description: 'اشعار سريع لفتح التطبيق',
            importance: Importance.low,
            playSound: false,
          ),
        );
      }

      _initialized = true;
    }

    await ensureWirdCountdownInitialized();
    await rescheduleAll();
  }

  @pragma('vm:entry-point')
  static void _handleBackgroundNotificationResponse(
      NotificationResponse response) {
    if (response.actionId == _actionToggleAudio) {
      unawaited(pauseOrResumeAudioTrack());
    } else if (response.actionId == _actionStopAudio) {
      unawaited(dismissAllAlertsAndAudioNow());
    }
  }

  static void _handleNotificationResponse(NotificationResponse response) {
    if (response.actionId == _actionToggleAudio) {
      unawaited(pauseOrResumeAudioTrack());
      return;
    }
    if (response.actionId == _actionStopAudio) {
      unawaited(dismissAllAlertsAndAudioNow());
      return;
    }

    final String payload = response.payload ?? '';
    if (payload.startsWith('dismiss_route:')) {
      final String targetRoute = payload.replaceFirst('dismiss_route:', '');
      unawaited(dismissAllAlertsAndAudioNow());
      navigateTo(targetRoute);
      return;
    }

    if (payload.startsWith('route:')) {
      final String targetRoute = payload.replaceFirst('route:', '');
      navigateTo(targetRoute);
    }
  }

  static void navigateTo(String routeName) {
    dismissCurrentAlert();
    _navigationStreamController.add(routeName);
    if (onNavigateToRoute != null) {
      onNavigateToRoute!(routeName);
    }
    for (final listener in List.of(_routeListeners)) {
      listener(routeName);
    }
  }

  static void dismissCurrentAlert() {
    _autoHideAlertTimer?.cancel();
    _autoHideAlertTimer = null;
    _currentAlert = null;
    _alertStreamController.add(null);
    for (final listener in List.of(_alertListeners)) {
      listener(null);
    }
  }

  static Future<void> triggerPeriodicDhikrAlert() async {
    _reappearTimer?.cancel();
    _reappearTimer = null;
    await hideBlackOverlayCompletely();
    final cfg = await getSettingsConfig();
    if (cfg.vibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (cfg.soundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }

    final String nextDhikr = await getNextMyNotificationDhikr();
    final alert = ActiveDhikrAlert(
      id: 'periodic_${DateTime.now().millisecondsSinceEpoch}',
      routeTarget: '/my_adhkar',
      categoryTitle: '',
      title: '',
      body: nextDhikr,
      isWirdReminder: false,
      allowLater: false,
      dismissOnTap: true,
      isMorningEveningCircle: false,
      circleLabel: '',
    );

    _currentAlert = alert;
    _alertStreamController.add(alert);
    for (final listener in List.of(_alertListeners)) {
      listener(alert);
    }
    _scheduleAutoDismissAfterConfiguredDuration();
  }

  static Future<void> triggerWirdReminderAlert({
    String? customWirdText,
    int? customTargetCount,
  }) async {
    _autoHideAlertTimer?.cancel();
    _autoHideAlertTimer = null;
    _reappearTimer?.cancel();
    _reappearTimer = null;
    await hideBlackOverlayCompletely();
    final cfg = await getSettingsConfig();
    if (cfg.vibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
    if (cfg.soundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }

    WirdCountdownState state = await ensureWirdCountdownInitialized();
    if (customWirdText != null && customWirdText.trim().isNotEmpty) {
      final int target = _safeInt(
        customTargetCount ?? state.targetCount,
        state.targetCount,
        1,
        10000,
      );
      state = state.copyWith(
        text: customWirdText.trim(),
        targetCount: target,
        remainingCount:
            state.remainingCount > target ? target : state.remainingCount,
        updatedAt: DateTime.now(),
      );
      await _persistAndPublishWirdState(state, showCountdownNotif: false);
    }

    final alert = ActiveDhikrAlert(
      id: 'wird_${DateTime.now().millisecondsSinceEpoch}',
      routeTarget: '/wird',
      categoryTitle: 'ورد اليوم',
      title: 'ورد اليوم',
      body: state.text,
      remainingWird: state.remainingCount,
      targetWird: state.targetCount,
      isWirdReminder: true,
      allowLater: true,
      dismissOnTap: false,
      isMorningEveningCircle: false,
      circleLabel: '',
    );

    _currentAlert = alert;
    _alertStreamController.add(alert);
    for (final listener in List.of(_alertListeners)) {
      listener(alert);
    }
  }

  static Future<void> triggerStyledAlert(ActiveDhikrAlert alert) async {
    if (alert.isWirdReminder || alert.remainingWird != null) {
      await triggerWirdReminderAlert(
        customWirdText: alert.body,
        customTargetCount: alert.targetWird,
      );
    } else {
      await triggerPeriodicDhikrAlert();
    }
  }

  static Future<AzkariSettingsConfig> getSettingsConfig() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String presetStr = prefs.getString(_stylePresetKey) ??
        NotificationStylePreset.masculineRoyal.name;
    final String anchorStr =
        prefs.getString(_anchorPosKey) ?? OverlayAnchorPosition.top.name;
    final String sideStr =
        prefs.getString(_sideAlignKey) ?? OverlaySideAlignment.center.name;
    final String sizeStr =
        prefs.getString(_cardSizeKey) ?? OverlayCardSize.standard.name;

    final rawScale = _safeDouble(prefs.get(_cardScaleKey), 0.72, 0.1, 100.0);
    final balancedScale = computeBalancedAlertScale(rawScale);

    return AzkariSettingsConfig(
      stylePreset: NotificationStylePreset.values.firstWhere(
        (e) => e.name == presetStr,
        orElse: () => NotificationStylePreset.masculineRoyal,
      ),
      anchorPosition: OverlayAnchorPosition.values.firstWhere(
        (e) => e.name == anchorStr,
        orElse: () => OverlayAnchorPosition.top,
      ),
      sideAlignment: OverlaySideAlignment.values.firstWhere(
        (e) => e.name == sideStr,
        orElse: () => OverlaySideAlignment.center,
      ),
      cardSize: OverlayCardSize.values.firstWhere(
        (e) => e.name == sizeStr,
        orElse: () => OverlayCardSize.standard,
      ),
      cardScaleFactor: balancedScale,
      colorName: (prefs.getString(_colorNameKey) ?? 'ذهبي').isNotEmpty
          ? (prefs.getString(_colorNameKey) ?? 'ذهبي')
          : 'ذهبي',
      iconShapeName: (prefs.getString(_iconShapeKey) ?? 'هلال').isNotEmpty
          ? (prefs.getString(_iconShapeKey) ?? 'هلال')
          : 'هلال',
      showOrnaments: prefs.getBool(_showOrnamentsKey) ?? false,
      progressiveHighlightEnabled:
          prefs.getBool(_progressiveHighlightKey) ?? true,
      showAboveApps: prefs.getBool(_showAboveAppsKey) ?? false,
      soundEnabled: prefs.getBool(_soundEnabledKey) ?? true,
      vibrationEnabled: prefs.getBool(_vibrationEnabledKey) ?? true,
      customPrimaryColor: prefs.getInt(_customPrimaryKey) ?? 0xFF0F766E,
      customSecondaryColor: prefs.getInt(_customSecondaryKey) ?? 0xFFD97706,
      customSurfaceStartColor: prefs.getInt(_customSurfStartKey) ?? 0xFFFFFFFF,
      customSurfaceEndColor: prefs.getInt(_customSurfEndKey) ?? 0xFFF0FDFA,
      customBorderColor: prefs.getInt(_customBorderKey) ?? 0xFF2DD4BF,
      customTextColor: prefs.getInt(_customTextKey) ?? 0xFF102A27,
      customIconColor: prefs.getInt(_customIconKey) ?? 0xFF14B8A6,
      customAlignmentX:
          _safeDouble(prefs.get(_customAlignXKey), 0.0, -1.0, 1.0),
      customAlignmentY:
          _safeDouble(prefs.get(_customAlignYKey), -0.75, -1.0, 1.0),
      useCustomAlignment: prefs.getBool(_useCustomAlignKey) ?? false,
      fontFamily: () {
        final f = (prefs.getString(_fontFamilyKey) ?? 'Amiri').trim();
        return (f.isEmpty || f == 'Arial') ? 'Amiri' : f;
      }(),
      alertFontFamily: () {
        final f = (prefs.getString(_alertFontFamilyKey) ?? 'Cairo').trim();
        return (f.isEmpty || f == 'Arial') ? 'Cairo' : f;
      }(),
      appFontScale: _safeDouble(prefs.get(_appFontScaleKey), 1.0, 0.85, 1.35),
      compassAutoCalibrate: prefs.getBool(_compassCalibrateKey) ?? true,
      prayerTimesReminderEnabled: prefs.getBool(_prayerReminderKey) ?? true,
      prayerReminderMinutesBefore:
          _safeInt(prefs.get(_prayerBeforeMinKey), 10, 0, 60),
      tasbihHapticEnabled: prefs.getBool(_tasbihHapticKey) ?? true,
      tasbihDefaultTarget: _safeInt(prefs.get(_tasbihTargetKey), 33, 1, 10000),
      generalNotifications: prefs.getBool('generalNotifications') ?? true,
      morningNotifications: prefs.getBool('morningNotifications') ?? true,
      eveningNotifications: prefs.getBool('eveningNotifications') ?? true,
      wirdNotifications: prefs.getBool(_wirdEnabledKey) ?? true,
      periodicNotifications: prefs.getBool('periodicNotifications') ?? true,
      backgroundWorkEnabled: prefs.getBool('backgroundWorkEnabled') ?? true,
      morningHour: _safeInt(prefs.get('morningHour'), 8, 0, 23),
      morningMinute: _safeInt(prefs.get('morningMinute'), 0, 0, 59),
      eveningHour: _safeInt(prefs.get('eveningHour'), 17, 0, 23),
      eveningMinute: _safeInt(prefs.get('eveningMinute'), 0, 0, 59),
      wirdHour: _safeInt(prefs.get(_wirdHourKey), 20, 0, 23),
      wirdMinute: _safeInt(prefs.get(_wirdMinuteKey), 0, 0, 59),
      wirdTargetCount: _safeInt(prefs.get('wirdTargetCount'), 100, 1, 10000),
      wirdSnoozeMinutes:
          _safeInt(prefs.get(_wirdSnoozeMinutesKey), 60, 15, 180),
      intervalMinutes: _safeInt(prefs.get('intervalMinutes'), 15, 1, 240),
    );
  }

  static Future<AzkariSettingsConfig> getAppearanceConfig() =>
      getSettingsConfig();

  static Future<void> saveSettingsConfig(AzkariSettingsConfig config) async {
    final safeConfig = config.copyWith(
      cardScaleFactor: computeBalancedAlertScale(config.cardScaleFactor),
    );
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stylePresetKey, safeConfig.stylePreset.name);
    await prefs.setString(_anchorPosKey, safeConfig.anchorPosition.name);
    await prefs.setString(_sideAlignKey, safeConfig.sideAlignment.name);
    await prefs.setString(_cardSizeKey, safeConfig.cardSize.name);
    await prefs.setDouble(_cardScaleKey, safeConfig.effectiveScale);
    await prefs.setString(_colorNameKey, safeConfig.colorName);
    await prefs.setString(_iconShapeKey, safeConfig.iconShapeName);
    await prefs.setBool(_showOrnamentsKey, safeConfig.showOrnaments);
    await prefs.setBool(
      _progressiveHighlightKey,
      safeConfig.progressiveHighlightEnabled,
    );
    await prefs.setBool(_showAboveAppsKey, safeConfig.showAboveApps);
    await prefs.setBool(_soundEnabledKey, safeConfig.soundEnabled);
    await prefs.setBool(_vibrationEnabledKey, safeConfig.vibrationEnabled);
    await prefs.setInt(_customPrimaryKey, safeConfig.customPrimaryColor);
    await prefs.setInt(_customSecondaryKey, safeConfig.customSecondaryColor);
    await prefs.setInt(_customSurfStartKey, safeConfig.customSurfaceStartColor);
    await prefs.setInt(_customSurfEndKey, safeConfig.customSurfaceEndColor);
    await prefs.setInt(_customBorderKey, safeConfig.customBorderColor);
    await prefs.setInt(_customTextKey, safeConfig.customTextColor);
    await prefs.setInt(_customIconKey, safeConfig.customIconColor);
    await prefs.setDouble(_customAlignXKey, safeConfig.customAlignmentX);
    await prefs.setDouble(_customAlignYKey, safeConfig.customAlignmentY);
    await prefs.setBool(_useCustomAlignKey, safeConfig.useCustomAlignment);
    await prefs.setString(_fontFamilyKey, safeConfig.fontFamily);
    await prefs.setString(_alertFontFamilyKey, safeConfig.alertFontFamily);
    await prefs.setDouble(_appFontScaleKey, safeConfig.safeFontScale);
    await prefs.setBool(_compassCalibrateKey, safeConfig.compassAutoCalibrate);
    await prefs.setBool(
        _prayerReminderKey, safeConfig.prayerTimesReminderEnabled);
    await prefs.setInt(
        _prayerBeforeMinKey, safeConfig.prayerReminderMinutesBefore);
    await prefs.setBool(_tasbihHapticKey, safeConfig.tasbihHapticEnabled);
    await prefs.setInt(_tasbihTargetKey, safeConfig.tasbihDefaultTarget);

    await prefs.setBool(
        'generalNotifications', safeConfig.generalNotifications);
    await prefs.setBool(
        'morningNotifications', safeConfig.morningNotifications);
    await prefs.setBool(
        'eveningNotifications', safeConfig.eveningNotifications);
    await prefs.setBool(_wirdEnabledKey, safeConfig.wirdNotifications);
    await prefs.setBool(
        'periodicNotifications', safeConfig.periodicNotifications);
    await prefs.setBool(
        'backgroundWorkEnabled', safeConfig.backgroundWorkEnabled);
    await prefs.setInt('morningHour', safeConfig.morningHour);
    await prefs.setInt('morningMinute', safeConfig.morningMinute);
    await prefs.setInt('eveningHour', safeConfig.eveningHour);
    await prefs.setInt('eveningMinute', safeConfig.eveningMinute);
    await prefs.setInt(_wirdHourKey, safeConfig.wirdHour);
    await prefs.setInt(_wirdMinuteKey, safeConfig.wirdMinute);
    await prefs.setInt('wirdTargetCount', safeConfig.wirdTargetCount);
    await prefs.setInt(_wirdSnoozeMinutesKey, safeConfig.wirdSnoozeMinutes);
    await prefs.setInt('intervalMinutes', safeConfig.intervalMinutes);

    await hideBlackOverlayCompletely();
    _settingsStreamController.add(safeConfig);
    for (final listener in List.of(_settingsListeners)) {
      listener(safeConfig);
    }
    await rescheduleAll();
  }

  static Future<void> saveAppearanceConfig(AzkariSettingsConfig config) =>
      saveSettingsConfig(config);

  static Future<List<WirdItem>> _loadCombinedWirdList() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<WirdItem> list = List<WirdItem>.from(initialWirdItems);
    final String? raw = prefs.getString(_customWirdKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = json.decode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              list.add(
                WirdItem(
                  id: (item['id'] ?? 'w_custom_${list.length}').toString(),
                  title: 'ورد اليوم',
                  text: (item['text'] ?? 'سبحان الله').toString(),
                  targetCount: _safeInt(item['targetCount'], 100, 1, 10000),
                  isCustom: true,
                ),
              );
            }
          }
        }
      } catch (_) {}
    }

    final String? orderRaw = prefs.getString(_wirdCustomOrderKey);
    if (orderRaw != null && orderRaw.isNotEmpty) {
      try {
        final decodedOrder = json.decode(orderRaw);
        if (decodedOrder is List && decodedOrder.isNotEmpty) {
          final orderTexts =
              decodedOrder.map((e) => e.toString().trim()).toList();
          list.sort((a, b) {
            final idxA = orderTexts.indexOf(a.text.trim());
            final idxB = orderTexts.indexOf(b.text.trim());
            if (idxA == -1 && idxB == -1) return 0;
            if (idxA == -1) return 1;
            if (idxB == -1) return -1;
            return idxA.compareTo(idxB);
          });
        }
      } catch (_) {}
    }

    return list;
  }

  static Future<WirdCountdownState> ensureWirdCountdownInitialized({
    String? preferredItemId,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<WirdItem> items = await _loadCombinedWirdList();
    final WirdItem selected = preferredItemId != null
        ? items.firstWhere(
            (w) => w.id == preferredItemId,
            orElse: () => items.first,
          )
        : items.first;

    final String? rawState = prefs.getString(_wirdStateKey);
    if (rawState != null && rawState.isNotEmpty) {
      try {
        final decoded = json.decode(rawState);
        if (decoded is Map<String, dynamic>) {
          final state = WirdCountdownState.fromJson(decoded);
          if (preferredItemId == null || state.itemId == selected.id) {
            return state;
          }
        }
      } catch (_) {}
    }

    final initialState = WirdCountdownState(
      itemId: selected.id,
      title: 'ورد اليوم',
      text: selected.text,
      remainingCount: selected.targetCount,
      targetCount: selected.targetCount,
      updatedAt: DateTime.now(),
    );
    await _persistAndPublishWirdState(initialState, showCountdownNotif: false);
    return initialState;
  }

  static Future<void> _persistAndPublishWirdState(
    WirdCountdownState state, {
    bool showCountdownNotif = true,
  }) async {
    final safeState = state.copyWith(title: 'ورد اليوم');
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_wirdStateKey, json.encode(safeState.toJson()));
    _wirdStreamController.add(safeState);
    for (final listener in List.of(_wirdListeners)) {
      listener(safeState);
    }

    if (showCountdownNotif && _initialized) {
      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _wirdChannelId,
        'الورد اليومي',
        channelDescription: 'اشعارات الورد اليومي',
        importance: Importance.high,
        priority: Priority.high,
        onlyAlertOnce: true,
      );

      try {
        await _plugin.show(
          _wirdCountdownNotifId,
          'ورد اليوم • ${safeState.text}',
          'المتبقي: ${safeState.remainingCount}',
          const NotificationDetails(android: details),
          payload: 'route:/wird',
        );
      } catch (_) {}
    }
  }

  static Future<WirdCountdownState> decrementWirdOnTap({
    bool openAlertCard = false,
    bool updateActiveAlert = true,
  }) async {
    final WirdCountdownState current = await ensureWirdCountdownInitialized();
    WirdCountdownState updated;

    if (current.remainingCount > 1) {
      updated = current.copyWith(
        title: 'ورد اليوم',
        remainingCount: current.remainingCount - 1,
        updatedAt: DateTime.now(),
      );
    } else {
      final List<WirdItem> items = await _loadCombinedWirdList();
      if (items.isNotEmpty) {
        final int currentIdx = items.indexWhere((w) => w.id == current.itemId);
        final int nextIdx =
            currentIdx >= 0 ? (currentIdx + 1) % items.length : 0;
        final WirdItem nextItem = items[nextIdx];
        final int nextTarget = _safeInt(nextItem.targetCount, 100, 1, 10000);
        updated = WirdCountdownState(
          itemId: nextItem.id,
          title: 'ورد اليوم',
          text: nextItem.text,
          remainingCount: nextTarget,
          targetCount: nextTarget,
          updatedAt: DateTime.now(),
        );
      } else {
        updated = current.copyWith(
          title: 'ورد اليوم',
          remainingCount: 0,
          updatedAt: DateTime.now(),
        );
      }
    }

    await _persistAndPublishWirdState(updated, showCountdownNotif: false);

    if (openAlertCard) {
      await triggerWirdReminderAlert(
        customWirdText: updated.text,
        customTargetCount: updated.targetCount,
      );
    } else if (updateActiveAlert && _currentAlert != null) {
      final refreshed = _currentAlert!.copyWith(
        title: 'ورد اليوم',
        categoryTitle: 'ورد اليوم',
        body: updated.text,
        remainingWird: updated.remainingCount,
        targetWird: updated.targetCount,
        isWirdReminder: true,
        allowLater: true,
        dismissOnTap: false,
      );
      _currentAlert = refreshed;
      _alertStreamController.add(refreshed);
      for (final listener in List.of(_alertListeners)) {
        listener(refreshed);
      }
    }

    return updated;
  }

  static Future<WirdCountdownState> resetWirdCountdown() async {
    final WirdCountdownState current = await ensureWirdCountdownInitialized();
    final WirdCountdownState resetState = current.copyWith(
      title: 'ورد اليوم',
      remainingCount: current.targetCount,
      updatedAt: DateTime.now(),
    );
    await _persistAndPublishWirdState(resetState, showCountdownNotif: false);
    return resetState;
  }

  static Future<WirdCountdownState> selectWirdItem(WirdItem item) async {
    final WirdCountdownState state = WirdCountdownState(
      itemId: item.id,
      title: 'ورد اليوم',
      text: item.text,
      remainingCount: item.targetCount,
      targetCount: item.targetCount,
      updatedAt: DateTime.now(),
    );
    await _persistAndPublishWirdState(state, showCountdownNotif: false);
    return state;
  }

  static Future<void> snoozeWirdReminder({int minutes = 60}) async {
    if (!_initialized) await init();
    dismissCurrentAlert();
    await _plugin.cancel(_wirdCountdownNotifId);
    await _plugin.cancel(_wirdScheduledId);

    final int safeMinutes = minutes.clamp(15, 180);
    final WirdCountdownState state = await ensureWirdCountdownInitialized();

    bool nativeSnoozed = false;
    try {
      nativeSnoozed = await _overlayChannel.invokeMethod<bool>(
            'scheduleWirdSnooze',
            {'minutes': safeMinutes},
          ) ==
          true;
    } catch (_) {}

    if (!nativeSnoozed) {
      final tz.TZDateTime snoozeTime =
          tz.TZDateTime.now(tz.local).add(Duration(minutes: safeMinutes));

      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _wirdChannelId,
        'الورد اليومي',
        channelDescription: 'اشعارات الورد اليومي',
        importance: Importance.high,
        priority: Priority.high,
      );

      try {
        await _plugin.zonedSchedule(
          _wirdScheduledId,
          'ورد اليوم • ${state.text}',
          'المتبقي: ${state.remainingCount}',
          snoozeTime,
          const NotificationDetails(android: details),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: 'route:/wird',
        );
      } catch (_) {}
    }

    _reappearTimer?.cancel();
    _reappearTimer = Timer(Duration(minutes: safeMinutes), () {
      unawaited(triggerWirdReminderAlert());
    });
  }

  static Future<void> laterWirdReminder({int minutes = 60}) async {
    await snoozeWirdReminder(minutes: minutes);
  }

  static Future<void> showPeriodicDhikrAlertNow({
    bool showSystemNotif = true,
  }) async {
    if (!_initialized) await init();
    await triggerPeriodicDhikrAlert();

    if (showSystemNotif) {
      final String rotatedDhikr = await getNextMyNotificationDhikr();
      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _periodicChannelId,
        'الاشعارات',
        channelDescription: 'اشعارات الاذكار',
        importance: Importance.high,
        priority: Priority.high,
        autoCancel: true,
      );
      await _plugin.show(
        _periodicBaseId,
        rotatedDhikr,
        '',
        const NotificationDetails(android: details),
        payload: 'dismiss_route:/my_adhkar',
      );
    }
  }

  static Future<void> showWirdAlertNow({bool showSystemNotif = true}) async {
    if (!_initialized) await init();
    final WirdCountdownState state = await ensureWirdCountdownInitialized();
    await triggerWirdReminderAlert(
      customWirdText: state.text,
      customTargetCount: state.targetCount,
    );

    if (showSystemNotif) {
      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _wirdChannelId,
        'الورد اليومي',
        channelDescription: 'اشعارات الورد اليومي',
        importance: Importance.high,
        priority: Priority.high,
      );
      await _plugin.show(
        _wirdCountdownNotifId,
        'ورد اليوم • ${state.text}',
        'المتبقي: ${state.remainingCount}',
        const NotificationDetails(android: details),
        payload: 'route:/wird',
      );
    }
  }

  static Future<void> showMorningAdhkarCircleAlertNow({
    bool showSystemNotif = true,
  }) async {
    if (!_initialized) await init();
    final String rotatedDhikr = await getNextMyNotificationDhikr();
    final alert = ActiveDhikrAlert(
      id: 'morning_circle_alert',
      routeTarget: '/morning',
      categoryTitle: 'أذكار الصباح',
      title: 'أذكار الصباح',
      body: rotatedDhikr,
      allowLater: false,
      dismissOnTap: true,
      isMorningEveningCircle: true,
      isEvening: false,
      circleLabel: 'أذكار الصباح',
    );
    _currentAlert = alert;
    _alertStreamController.add(alert);
    for (final listener in List.of(_alertListeners)) {
      listener(alert);
    }
    if (showSystemNotif) {
      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _periodChannelId,
        'اذكار الصباح والمساء',
        channelDescription: 'تنبيهات اذكار الصباح والمساء في وقتها',
        importance: Importance.max,
        priority: Priority.max,
        autoCancel: true,
        category: AndroidNotificationCategory.reminder,
      );
      await _plugin.show(
        _morningId,
        rotatedDhikr,
        '',
        const NotificationDetails(android: details),
        payload: 'dismiss_route:/morning',
      );
    }
  }

  static Future<void> showEveningAdhkarCircleAlertNow({
    bool showSystemNotif = true,
  }) async {
    if (!_initialized) await init();
    final String rotatedDhikr = await getNextMyNotificationDhikr();
    final alert = ActiveDhikrAlert(
      id: 'evening_circle_alert',
      routeTarget: '/evening',
      categoryTitle: 'أذكار المساء',
      title: 'أذكار المساء',
      body: rotatedDhikr,
      allowLater: false,
      dismissOnTap: true,
      isMorningEveningCircle: true,
      isEvening: true,
      circleLabel: 'أذكار المساء',
    );
    _currentAlert = alert;
    _alertStreamController.add(alert);
    for (final listener in List.of(_alertListeners)) {
      listener(alert);
    }
    if (showSystemNotif) {
      const AndroidNotificationDetails details = AndroidNotificationDetails(
        _periodChannelId,
        'اذكار الصباح والمساء',
        channelDescription: 'تنبيهات اذكار الصباح والمساء في وقتها',
        importance: Importance.max,
        priority: Priority.max,
        autoCancel: true,
        category: AndroidNotificationCategory.reminder,
      );
      await _plugin.show(
        _eveningId,
        rotatedDhikr,
        '',
        const NotificationDetails(android: details),
        payload: 'dismiss_route:/evening',
      );
    }
  }

  static Future<void> showMorningAdhkarAlertNow({
    bool showSystemNotif = true,
  }) async {
    await showMorningAdhkarCircleAlertNow(showSystemNotif: showSystemNotif);
  }

  static Future<void> showEveningAdhkarAlertNow({
    bool showSystemNotif = true,
  }) async {
    await showEveningAdhkarCircleAlertNow(showSystemNotif: showSystemNotif);
  }

  static Future<void> showDismissibleRegularNotification({
    int id = _testNotifId,
    required String title,
    required String body,
    String routeTarget = '/my_adhkar',
  }) async {
    if (!_initialized) await init();
    await triggerPeriodicDhikrAlert();

    final String rotatedDhikr = await getNextMyNotificationDhikr();
    const AndroidNotificationDetails details = AndroidNotificationDetails(
      _periodicChannelId,
      'الاشعارات',
      channelDescription: 'اشعارات الاذكار',
      importance: Importance.high,
      priority: Priority.high,
      autoCancel: true,
    );

    await _plugin.show(
      id,
      rotatedDhikr,
      '',
      const NotificationDetails(android: details),
      payload: 'dismiss_route:$routeTarget',
    );
  }

  static Future<void> showImmediateTestNotification({
    String title = '',
    String body = '',
    String routeTarget = '/my_adhkar',
  }) async {
    await showDismissibleRegularNotification(
      id: _testNotifId,
      title: title,
      body: body,
      routeTarget: routeTarget,
    );
  }

  static Future<void> _syncPersistentLauncherNotification({
    required bool generalEnabled,
    required bool backgroundEnabled,
  }) async {
    if (!generalEnabled || !backgroundEnabled) {
      await _plugin.cancel(_persistentLauncherId);
      return;
    }

    const AndroidNotificationDetails details = AndroidNotificationDetails(
      _launcherChannelId,
      'تشغيل اذكارى',
      channelDescription: 'اشعار سريع لفتح التطبيق',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      showWhen: false,
    );

    await _plugin.show(
      _persistentLauncherId,
      'اذكارى',
      '',
      const NotificationDetails(android: details),
      payload: 'route:/home',
    );
  }

  static tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final safeH = _safeInt(hour, 8, 0, 23);
    final safeM = _safeInt(minute, 0, 0, 59);
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      safeH,
      safeM,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static tz.TZDateTime _nextInstanceOfWeekdayTime(
    int weekday,
    int hour,
    int minute,
  ) {
    tz.TZDateTime scheduled = _nextInstanceOfTime(hour, minute);
    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  static Future<List<String>> _buildPeriodicPoolForNative(
    SharedPreferences prefs,
  ) async {
    final List<String> pool = [];
    final Set<String> seen = {};
    void addItem(String raw) {
      final clean = raw.trim();
      if (clean.isEmpty || clean.length > 260) return;
      if (seen.add(clean)) pool.add(clean);
    }

    for (final item in myNotificationAdhkarList) {
      addItem(item.text);
    }
    final String? customRaw = prefs.getString(_tabCustomEntriesKey);
    if (customRaw != null && customRaw.isNotEmpty) {
      try {
        final decoded = json.decode(customRaw);
        if (decoded is Map && decoded['my_notifications'] is List) {
          for (final entry in decoded['my_notifications'] as List) {
            if (entry is Map) {
              addItem((entry['text'] ?? '').toString());
            }
          }
        }
      } catch (_) {}
    }
    final fromJson = await _loadAdhkarFromDataFile();
    for (final item in fromJson) {
      if (pool.length >= 120) break;
      addItem(item);
    }
    return pool;
  }

  static int _resolveAccentInt(String colorName) {
    switch (colorName) {
      case 'زمردي':
        return 0xFF10B981;
      case 'فيروزي':
        return 0xFF14B8A6;
      case 'كحلي':
        return 0xFF2563EB;
      case 'ذهبي':
      default:
        return 0xFFF59E0B;
    }
  }

  static Future<void> scheduleDailyPrayers({
    required Map<String, TimeOfDay> prayerTimes,
    int minutesBefore = 10,
  }) async {
    if (_isSchedulingPrayers) return;
    _isSchedulingPrayers = true;
    try {
      if (!_initialized) await init();
      for (int i = 0; i < 12; i++) {
        await _plugin.cancel(_prayerBaseId + i);
      }

      final AzkariSettingsConfig cfg = await getSettingsConfig();
      if (!cfg.generalNotifications || !cfg.prayerTimesReminderEnabled) {
        try {
          await _adhanChannel.invokeMethod<void>('cancelPrayerTimes');
        } catch (_) {}
        return;
      }

      final List nativePrayers = List.empty(growable: true);
      final Set<String> seenPrayers = {};

      for (final entry in prayerTimes.entries) {
        final String prayerName = entry.key.trim();
        if (prayerName.isEmpty || !seenPrayers.add(prayerName)) continue;
        final TimeOfDay tod = entry.value;

        nativePrayers.add({
          'name': prayerName,
          'hour': tod.hour,
          'minute': tod.minute,
        });
      }

      if (nativePrayers.isNotEmpty) {
        try {
          await _adhanChannel.invokeMethod<void>('cancelPrayerTimes');
          await _adhanChannel.invokeMethod<void>('schedulePrayerTimes', {
            'prayers': nativePrayers,
          });
        } catch (_) {}
      }
    } finally {
      _isSchedulingPrayers = false;
    }
  }

  static Future<Map<String, dynamic>> _loadNotificationTabOptions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('azkari_notif_tab_state_v1');
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = json.decode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Future<void> rescheduleAll() async {
    if (_isRescheduling) return;
    _isRescheduling = true;
    try {
      final AzkariSettingsConfig cfg = await getSettingsConfig();
      final tabOptions = await _loadNotificationTabOptions();
      final List<WirdItem> nativeWirdItems =
          List<WirdItem>.from(await _loadCombinedWirdList());
      final Set<String> nativeWirdTexts =
          nativeWirdItems.map((item) => item.text).toSet();
      final int customTarget = _safeInt(
        tabOptions['wirdTargetCount'],
        cfg.wirdTargetCount,
        1,
        10000,
      );
      final dynamic rawCustomWirds = tabOptions['customWirds'];
      if (rawCustomWirds is List) {
        for (var i = 0; i < rawCustomWirds.length; i++) {
          final text = rawCustomWirds[i].toString().trim();
          if (text.isNotEmpty && nativeWirdTexts.add(text)) {
            nativeWirdItems.add(WirdItem(
              id: 'tab_custom_$i',
              title: 'ورد مخصص',
              text: text,
              targetCount: customTarget,
              isCustom: true,
            ));
          }
        }
      }
      final String savedSelection =
          (tabOptions['selectedWirdText'] ?? '').toString().trim();
      if (savedSelection.isNotEmpty && nativeWirdTexts.add(savedSelection)) {
        nativeWirdItems.insert(
          0,
          WirdItem(
            id: 'tab_selected_legacy',
            title: 'الورد المختار',
            text: savedSelection,
            targetCount: customTarget,
            isCustom: true,
          ),
        );
      }
      final SharedPreferences sharedPrefs =
          await SharedPreferences.getInstance();
      await sharedPrefs.setString(
        'wird_items_sync_v1',
        json.encode(nativeWirdItems
            .map((item) => {
                  'id': item.id,
                  'text': item.text,
                  'targetCount': item.targetCount,
                })
            .toList()),
      );

      final bool periodicMasterEnabled =
          cfg.generalNotifications && cfg.periodicNotifications;
      await sharedPrefs.setBool(
        'azkari_notifications_enabled_v1',
        periodicMasterEnabled,
      );
      final List<String> periodicPool =
          await _buildPeriodicPoolForNative(sharedPrefs);
      await sharedPrefs.setString(
        'azkari_periodic_pool_v1',
        json.encode(periodicPool),
      );

      final String colorName =
          (tabOptions['colorName'] ?? cfg.colorName).toString();
      final int accentBorderInt = _resolveAccentInt(colorName);
      final int templateColorInt = (tabOptions['templateColorValue'] as int?) ??
          cfg.customSurfaceStartColor;
      final int textColorInt =
          (tabOptions['textColorValue'] as int?) ?? cfg.customTextColor;
      final int iconColorInt =
          (tabOptions['iconColorValue'] as int?) ?? accentBorderInt;
      final String sideAlignment =
          (tabOptions['sideAlignment'] ?? 'وسط').toString();
      final String resolvedAlertFont =
          (tabOptions['alertFontFamily'] ?? cfg.alertFontFamily).toString();
      final int snoozeMins = _safeInt(
        tabOptions['wirdSnoozeMinutes'],
        cfg.wirdSnoozeMinutes,
        15,
        180,
      );
      final String placement =
          (tabOptions['placement'] ?? 'أعلى الشاشة').toString();
      final int shapeIndex = _safeInt(tabOptions['shapeIndex'], 0, 0, 4);
      final String iconShapeName =
          (tabOptions['iconShapeName'] ?? cfg.iconShapeName).toString();
      final bool decoration = tabOptions['notifDecoration'] != false;
      final bool progressiveHighlight =
          (tabOptions['progressiveHighlightEnabled'] as bool?) ??
              cfg.progressiveHighlightEnabled;
      final int highlightColorInt =
          (tabOptions['highlightColorValue'] as int?) ??
              (sharedPrefs.getInt('highlightColorValue') ?? 0);
      final int highlightSpeedMs = _safeInt(
        tabOptions['highlightSpeedMs'] ??
            sharedPrefs.getInt('highlightSpeedMs'),
        220,
        100,
        450,
      );
      final int borderLineStyle = _safeInt(
        tabOptions['borderLineStyle'] ?? sharedPrefs.getInt('borderLineStyle'),
        1,
        0,
        2,
      );
      final double balancedScale = computeBalancedAlertScale(
        _safeDouble(tabOptions['notifSizeScale'], 0.72, 0.1, 1.0),
      );
      final int durationSecs =
          _safeInt(tabOptions['wirdDisplaySeconds'], 12, 4, 300);

      await _syncPersistentLauncherNotification(
        generalEnabled: cfg.generalNotifications,
        backgroundEnabled: cfg.backgroundWorkEnabled,
      );

      await _plugin.cancel(_morningId);
      await _plugin.cancel(_eveningId);
      await _plugin.cancel(_wirdScheduledId);
      try {
        await _overlayChannel.invokeMethod<void>('cancelDailyWirdOverlay');
      } catch (_) {}
      try {
        await _overlayChannel.invokeMethod<void>('cancelPeriodicOverlay');
      } catch (_) {}
      for (final id in const [8151, 8152, 8153]) {
        try {
          await _overlayChannel.invokeMethod<void>(
            'cancelCircularOverlay',
            <String, dynamic>{'id': id},
          );
        } catch (_) {}
      }
      for (int i = 0; i < 16; i++) {
        await _plugin.cancel(_periodicBaseId + i);
      }

      if (!cfg.generalNotifications) return;

      if (cfg.periodicNotifications) {
        try {
          await _overlayChannel.invokeMethod<bool>(
            'schedulePeriodicOverlay',
            <String, dynamic>{
              'intervalMinutes':
                  _safeInt(tabOptions['intervalMinutes'], cfg.intervalMinutes, 5, 180),
              'shapeIndex': shapeIndex,
              'placement': placement,
              'sideAlignment': sideAlignment,
              'colorName': colorName,
              'iconShapeName': iconShapeName,
              'fontFamily': resolvedAlertFont,
              'primaryColor': accentBorderInt,
              'templateColor': templateColorInt,
              'borderColor': accentBorderInt,
              'textColor': textColorInt,
              'iconColor': iconColorInt,
              'decoration': decoration,
              'borderLineStyle': borderLineStyle,
              'progressiveHighlight': progressiveHighlight,
              'highlightColor': highlightColorInt,
              'highlightSpeedMs': highlightSpeedMs,
              'scale': balancedScale,
              'durationSeconds': durationSecs,
            },
          );
        } catch (_) {}
      }

      if (cfg.morningNotifications) {
        final String morningText = await getNextMyNotificationDhikr();
        final tz.TZDateTime morningTime =
            _nextInstanceOfTime(cfg.morningHour, cfg.morningMinute);
        bool circleScheduled = false;
        try {
          circleScheduled = await _overlayChannel.invokeMethod<bool>(
                'scheduleCircularOverlay',
                <String, dynamic>{
                  'id': 8151,
                  'hour': cfg.morningHour,
                  'minute': cfg.morningMinute,
                  'title': 'أذكار الصباح',
                  'body': morningText,
                  'overlayType': 'circle',
                  'sectionKey': 'morning',
                  'audioAsset': 'audio/morning_adhkar.mp3',
                  'durationSeconds': 45,
                  'placement': placement,
                  'sideAlignment': sideAlignment,
                  'shapeIndex': shapeIndex,
                  'iconShapeName': iconShapeName,
                  'fontFamily': resolvedAlertFont,
                  'templateColor': templateColorInt,
                  'borderColor': accentBorderInt,
                  'textColor': textColorInt,
                  'iconColor': iconColorInt,
                  'scale': balancedScale,
                  'decoration': decoration,
                  'progressiveHighlight': progressiveHighlight,
                  'colorName': colorName,
                },
              ) ==
              true;
        } catch (_) {}
        const AndroidNotificationDetails morningDetails =
            AndroidNotificationDetails(
          _periodChannelId,
          'اذكار الصباح والمساء',
          channelDescription: 'تنبيهات اذكار الصباح والمساء في وقتها',
          importance: Importance.max,
          priority: Priority.max,
          autoCancel: true,
        );
        try {
          if (!circleScheduled) {
            await _plugin.zonedSchedule(
              _morningId,
              morningText,
              '',
              morningTime,
              const NotificationDetails(android: morningDetails),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              matchDateTimeComponents: DateTimeComponents.time,
              payload: 'dismiss_route:/morning',
            );
          }
        } catch (_) {}
      }

      if (cfg.eveningNotifications) {
        final String eveningText = await getNextMyNotificationDhikr();
        final tz.TZDateTime eveningTime =
            _nextInstanceOfTime(cfg.eveningHour, cfg.eveningMinute);
        bool circleScheduled = false;
        try {
          circleScheduled = await _overlayChannel.invokeMethod<bool>(
                'scheduleCircularOverlay',
                <String, dynamic>{
                  'id': 8152,
                  'hour': cfg.eveningHour,
                  'minute': cfg.eveningMinute,
                  'title': 'أذكار المساء',
                  'body': eveningText,
                  'overlayType': 'circle',
                  'sectionKey': 'evening',
                  'audioAsset': 'audio/evening_adhkar.mp3',
                  'durationSeconds': 45,
                  'placement': placement,
                  'sideAlignment': sideAlignment,
                  'shapeIndex': shapeIndex,
                  'iconShapeName': iconShapeName,
                  'fontFamily': resolvedAlertFont,
                  'templateColor': templateColorInt,
                  'borderColor': accentBorderInt,
                  'textColor': textColorInt,
                  'iconColor': iconColorInt,
                  'scale': balancedScale,
                  'decoration': decoration,
                  'progressiveHighlight': progressiveHighlight,
                  'colorName': colorName,
                },
              ) ==
              true;
        } catch (_) {}
        const AndroidNotificationDetails eveningDetails =
            AndroidNotificationDetails(
          _periodChannelId,
          'اذكار الصباح والمساء',
          channelDescription: 'تنبيهات اذكار الصباح والمساء في وقتها',
          importance: Importance.max,
          priority: Priority.max,
          autoCancel: true,
        );
        try {
          if (!circleScheduled) {
            await _plugin.zonedSchedule(
              _eveningId,
              eveningText,
              '',
              eveningTime,
              const NotificationDetails(android: eveningDetails),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              matchDateTimeComponents: DateTimeComponents.time,
              payload: 'dismiss_route:/evening',
            );
          }
        } catch (_) {}
      }

      final tz.TZDateTime fridayTime =
          _nextInstanceOfWeekdayTime(DateTime.friday, 8, 0);
      bool fridayCircleScheduled = false;
      try {
        fridayCircleScheduled = await _overlayChannel.invokeMethod<bool>(
              'scheduleCircularOverlay',
              <String, dynamic>{
                'id': 8153,
                'hour': 8,
                'minute': 0,
                'dayOfWeek': 6,
                'title': 'يوم الجمعة',
                'body': 'أكثروا من الصلاة على النبي ﷺ، واقرأ سورة الكهف',
                'overlayType': 'circle',
                'sectionKey': 'friday',
                'audioAsset': 'audio/kahf_dibrov.mp3',
                'durationSeconds': 60,
                'placement': placement,
                'sideAlignment': sideAlignment,
                'shapeIndex': shapeIndex,
                'iconShapeName': iconShapeName,
                'fontFamily': resolvedAlertFont,
                'templateColor': templateColorInt,
                'borderColor': accentBorderInt,
                'textColor': textColorInt,
                'iconColor': iconColorInt,
                'scale': balancedScale,
                'decoration': decoration,
                'progressiveHighlight': progressiveHighlight,
                'colorName': colorName,
              },
            ) ==
            true;
      } catch (_) {}
      if (!fridayCircleScheduled) {
        try {
          await _plugin.zonedSchedule(
            8153,
            'يوم الجمعة',
            'أكثروا من الصلاة على النبي ﷺ، واقرأ سورة الكهف',
            fridayTime,
            const NotificationDetails(
              android: AndroidNotificationDetails(
                _periodChannelId,
                'الجمعة وسورة الكهف',
                channelDescription: 'تذكير أسبوعي بسورة الكهف',
                importance: Importance.high,
                priority: Priority.high,
                autoCancel: true,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
            payload: 'route:/friday',
          );
        } catch (_) {}
      }

      if (cfg.wirdNotifications) {
        final configuredText =
            (tabOptions['selectedWirdText'] ?? '').toString().trim();
        final target = _safeInt(
          tabOptions['wirdTargetCount'],
          cfg.wirdTargetCount,
          1,
          10000,
        );
        final existingState = await ensureWirdCountdownInitialized();
        final selectedText =
            configuredText.isNotEmpty ? configuredText : existingState.text;
        WirdItem? selectedItem;
        for (final item in nativeWirdItems) {
          if (item.text == selectedText) {
            selectedItem = item;
            break;
          }
        }
        final remaining = _safeInt(
          tabOptions['wirdRemainingCount'],
          existingState.remainingCount,
          0,
          target,
        );
        final wirdState = existingState.copyWith(
          itemId: selectedItem?.id ?? existingState.itemId,
          text: selectedText,
          targetCount: target,
          remainingCount:
              selectedText == existingState.text ? remaining : target,
          updatedAt: DateTime.now(),
        );
        if (wirdState.text != existingState.text ||
            wirdState.targetCount != existingState.targetCount ||
            wirdState.remainingCount != existingState.remainingCount) {
          await _persistAndPublishWirdState(
            wirdState,
            showCountdownNotif: false,
          );
        }
        final tz.TZDateTime wirdTime =
            _nextInstanceOfTime(cfg.wirdHour, cfg.wirdMinute);
        final body =
            '${wirdState.text}\nالمتبقي: ${wirdState.remainingCount} من ${wirdState.targetCount}';
        bool floatingScheduled = false;
        try {
          floatingScheduled = await _overlayChannel.invokeMethod<bool>(
                'scheduleDailyWirdOverlay',
                <String, dynamic>{
                  'hour': cfg.wirdHour,
                  'minute': cfg.wirdMinute,
                  'body': body,
                  'shapeIndex': shapeIndex,
                  'placement': placement,
                  'sideAlignment': sideAlignment,
                  'colorName': colorName,
                  'iconShapeName': iconShapeName,
                  'fontFamily': resolvedAlertFont,
                  'primaryColor': accentBorderInt,
                  'templateColor': templateColorInt,
                  'borderColor': accentBorderInt,
                  'textColor': textColorInt,
                  'iconColor': iconColorInt,
                  'decoration': decoration,
                  'borderLineStyle': borderLineStyle,
                  'progressiveHighlight': progressiveHighlight,
                  'highlightColor': highlightColorInt,
                  'highlightSpeedMs': highlightSpeedMs,
                  'scale': balancedScale,
                  'durationSeconds': durationSecs,
                  'snoozeMinutes': snoozeMins,
                },
              ) ==
              true;
        } catch (_) {}

        if (!floatingScheduled) {
          const AndroidNotificationDetails wirdDetails =
              AndroidNotificationDetails(
            _wirdChannelId,
            'الورد اليومي',
            channelDescription: 'اشعارات الورد اليومي',
            importance: Importance.high,
            priority: Priority.high,
            autoCancel: true,
          );
          try {
            await _plugin.zonedSchedule(
              _wirdScheduledId,
              'ورد اليوم',
              body,
              wirdTime,
              const NotificationDetails(android: wirdDetails),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
              matchDateTimeComponents: DateTimeComponents.time,
              payload: 'route:/wird',
            );
          } catch (_) {}
        }
      }
    } finally {
      _isRescheduling = false;
    }
  }
}
