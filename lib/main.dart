import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('PlatformDispatcher error: $error');
    debugPrintStack(stackTrace: stack);
    return true;
  };
  runApp(const MuslimAdhkarApp());
  unawaited(_initializeNotificationsSafely());
}

Future<void> _initializeNotificationsSafely() async {
  try {
    await NotificationService.init(
      onNavigate: (routeName) {
        final nav = appNavigatorKey.currentState;
        if (nav == null) return;
        if (routeName == '/settings') {
          nav.pushNamed('/settings');
        } else {
          nav.pushNamedAndRemoveUntil('/', (route) => false);
        }
      },
    );
  } catch (error, stackTrace) {
    debugPrint('Notification initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

class MuslimAdhkarApp extends StatefulWidget {
  const MuslimAdhkarApp({super.key});

  @override
  State<MuslimAdhkarApp> createState() => _MuslimAdhkarAppState();
}

class _MuslimAdhkarAppState extends State<MuslimAdhkarApp> {
  AzkariSettingsConfig _config = const AzkariSettingsConfig();
  ActiveDhikrAlert? _activeAlert;
  int _highlightColorValue = 0xFFE11D48;
  int _highlightSpeedMs = 220;
  int _borderLineStyle = 1;
  StreamSubscription<AzkariSettingsConfig>? _settingsSub;
  StreamSubscription<ActiveDhikrAlert?>? _alertSub;

  @override
  void initState() {
    super.initState();
    _loadInitialConfig();
    _settingsSub = NotificationService.settingsStream.listen((cfg) {
      unawaited(_refreshExtraDisplayPrefs(cfg));
    });
    _alertSub = NotificationService.activeAlertStream.listen((alert) async {
      await _refreshExtraDisplayPrefs(_config);
      if (!mounted) return;
      setState(() => _activeAlert = alert);
    });
  }

  Future<void> _refreshExtraDisplayPrefs(AzkariSettingsConfig cfg) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final hlColor = prefs.getInt('highlightColorValue') ?? 0xFFE11D48;
      final hlSpeed = prefs.getInt('highlightSpeedMs') ?? 220;
      final borderStyle = prefs.getInt('borderLineStyle') ?? 1;
      if (!mounted) return;
      setState(() {
        _config = cfg;
        _highlightColorValue = hlColor;
        _highlightSpeedMs = hlSpeed;
        _borderLineStyle = borderStyle;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _config = cfg);
    }
  }

  Future<void> _loadInitialConfig() async {
    final cfg = await NotificationService.getSettingsConfig();
    await _refreshExtraDisplayPrefs(cfg);
  }

  ThemeMode _resolveThemeMode(AzkariSettingsConfig cfg) {
    try {
      final dynamic dynCfg = cfg;
      final dynamic modeVal = dynCfg.themeMode ?? dynCfg.isDarkMode;
      if (modeVal is ThemeMode) return modeVal;
      if (modeVal is bool) {
        return modeVal ? ThemeMode.dark : ThemeMode.light;
      }
      if (modeVal is String) {
        final lower = modeVal.toLowerCase();
        if (lower.contains('dark') ||
            lower.contains('داكن') ||
            lower.contains('ليل')) {
          return ThemeMode.dark;
        }
        if (lower.contains('light') ||
            lower.contains('نهار') ||
            lower.contains('أبيض')) {
          return ThemeMode.light;
        }
      }
    } catch (_) {}
    return ThemeMode.system;
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    _alertSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'أذكاري',
      theme: AppTheme.lightTheme(
        _config.appFontScale,
        fontFamily: _config.fontFamily,
      ),
      darkTheme: AppTheme.darkTheme(
        _config.appFontScale,
        fontFamily: _config.fontFamily,
      ),
      themeMode: _resolveThemeMode(_config),
      routes: {
        '/': (context) => const HomeScreen(),
        '/home': (context) => const HomeScreen(),
        '/settings': (context) => const SettingsScreen(),
      },
      initialRoute: '/',
      builder: (context, child) {
        final alert = _activeAlert;
        final media = MediaQuery.of(context);
        final scaledMedia = media.copyWith(
          textScaler: TextScaler.linear(_config.safeFontScale),
        );
        return MediaQuery(
          data: scaledMedia,
          child: Stack(
            children: [
              if (child != null) child,
              if (alert != null)
                StyledDhikrOverlayBanner(
                  key: ValueKey(alert.id),
                  alert: alert,
                  config: _config,
                  highlightColorValue: _highlightColorValue,
                  highlightSpeedMs: _highlightSpeedMs,
                  borderLineStyle: _borderLineStyle,
                  onDismiss: NotificationService.dismissCurrentAlert,
                  onLater: alert.allowLater
                      ? () async {
                          await NotificationService.snoozeWirdReminder(
                            minutes: _config.wirdSnoozeMinutes,
                          );
                        }
                      : null,
                  onTapDecrementWird: alert.remainingWird != null
                      ? () async {
                          await NotificationService.decrementWirdOnTap(
                            openAlertCard: false,
                            updateActiveAlert: true,
                          );
                        }
                      : null,
                  onOpenTarget: () {
                    final target = alert.routeTarget;
                    NotificationService.dismissCurrentAlert();
                    if (target == '/settings') {
                      appNavigatorKey.currentState?.pushNamed('/settings');
                    } else {
                      appNavigatorKey.currentState
                          ?.pushNamedAndRemoveUntil('/', (route) => false);
                    }
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class StyledDhikrOverlayBanner extends StatefulWidget {
  final ActiveDhikrAlert alert;
  final AzkariSettingsConfig config;
  final int highlightColorValue;
  final int highlightSpeedMs;
  final int borderLineStyle;
  final VoidCallback onDismiss;
  final Future<void> Function()? onLater;
  final Future<void> Function()? onTapDecrementWird;
  final VoidCallback onOpenTarget;

  const StyledDhikrOverlayBanner({
    super.key,
    required this.alert,
    required this.config,
    this.highlightColorValue = 0xFFE11D48,
    this.highlightSpeedMs = 220,
    this.borderLineStyle = 1,
    required this.onDismiss,
    this.onLater,
    this.onTapDecrementWird,
    required this.onOpenTarget,
  });

  @override
  State<StyledDhikrOverlayBanner> createState() =>
      _StyledDhikrOverlayBannerState();
}

class _StyledDhikrOverlayBannerState extends State<StyledDhikrOverlayBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  Timer? _wordTimer;
  List<RegExpMatch> _words = const [];
  int _activeWordIndex = -1;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _startWordByWordHighlight();
  }

  @override
  void didUpdateWidget(covariant StyledDhikrOverlayBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.alert.body != widget.alert.body ||
        oldWidget.config.progressiveHighlightEnabled !=
            widget.config.progressiveHighlightEnabled ||
        oldWidget.highlightSpeedMs != widget.highlightSpeedMs) {
      _startWordByWordHighlight();
    }
  }

  void _startWordByWordHighlight() {
    _wordTimer?.cancel();
    _activeWordIndex = -1;
    final body = widget.alert.body;
    _words = RegExp(r'\S+').allMatches(body).toList();
    if (!widget.config.progressiveHighlightEnabled || _words.isEmpty) return;

    final ms = widget.highlightSpeedMs.clamp(95, 650);
    int idx = 0;
    _wordTimer = Timer.periodic(Duration(milliseconds: ms), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (idx < _words.length) {
        setState(() => _activeWordIndex = idx);
        idx++;
      } else {
        timer.cancel();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) setState(() => _activeWordIndex = -1);
        });
      }
    });
  }

  @override
  void dispose() {
    _wordTimer?.cancel();
    _animCtrl.dispose();
    super.dispose();
  }

  Color _accentFromName(String name) {
    switch (name) {
      case 'زمردي':
        return const Color(0xFF10B981);
      case 'فيروزي':
        return const Color(0xFF14B8A6);
      case 'كحلي':
        return const Color(0xFF3B82F6);
      case 'ذهبي':
      default:
        return const Color(0xFFF59E0B);
    }
  }

  Alignment _resolveAlignment({required bool forceTop}) {
    double x = 0.0;
    if (widget.config.sideAlignment == OverlaySideAlignment.right) {
      x = 0.85;
    } else if (widget.config.sideAlignment == OverlaySideAlignment.left) {
      x = -0.85;
    }
    if (forceTop) return Alignment(x, -1.0);

    double y = -0.85;
    if (widget.config.anchorPosition == OverlayAnchorPosition.center) {
      y = 0.0;
    } else if (widget.config.anchorPosition == OverlayAnchorPosition.bottom) {
      y = 0.85;
    }
    return Alignment(x, y);
  }

  IconData _resolveIcon() {
    switch (widget.config.iconShapeName) {
      case 'نجمة':
        return Icons.star_rounded;
      case 'مسبحة':
        return Icons.fingerprint_rounded;
      case 'جرس':
        return Icons.notifications_active_rounded;
      case 'مسجد':
        return Icons.mosque_rounded;
      case 'هلال':
      default:
        return Icons.nights_stay_rounded;
    }
  }

  Widget _buildWordHighlightText({
    required TextAlign textAlign,
    required TextStyle baseStyle,
    required Color highlightColor,
    int? maxLines,
  }) {
    final body = widget.alert.body;
    if (_activeWordIndex < 0 ||
        _activeWordIndex >= _words.length ||
        !widget.config.progressiveHighlightEnabled) {
      return Text(
        body,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: maxLines != null ? TextOverflow.ellipsis : null,
        style: baseStyle,
      );
    }
    final match = _words[_activeWordIndex];
    final before = body.substring(0, match.start);
    final currentWord = body.substring(match.start, match.end);
    final after = body.substring(match.end);
    return RichText(
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines != null ? TextOverflow.ellipsis : TextOverflow.clip,
      text: TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(
            text: currentWord,
            style: baseStyle.copyWith(
              color: highlightColor,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final shapeIdx = cfg.stylePreset.index.clamp(0, 4);
    final isCircleMedallion = shapeIdx == 3;
    final isHangingThread = shapeIdx == 4;
    final scale = cfg.effectiveScale;

    final accent = _accentFromName(cfg.colorName);
    final surfaceColor = Color(cfg.customSurfaceStartColor);
    final textColor = Color(cfg.customTextColor);
    final iconColor = Color(cfg.customIconColor);
    final hlColor = widget.highlightColorValue == 0
        ? const Color(0xFFE11D48)
        : Color(widget.highlightColorValue);

    final baseTextStyle = AppTheme.resolveFontStyle(
      cfg.alertFontFamily,
      fontSize: (14.5 * scale).clamp(11.5, 20.0),
      height: 1.38,
      fontWeight: FontWeight.w700,
      color: textColor,
    );

    final BorderRadius cardRadius = switch (shapeIdx) {
      0 => BorderRadius.circular(999),
      1 => BorderRadius.circular(18),
      2 => BorderRadius.circular(10),
      _ => BorderRadius.circular(20),
    };

    Widget cardWidget;
    if (isCircleMedallion) {
      final diameter = (138.0 * scale).clamp(114.0, 185.0);
      cardWidget = ScaleTransition(
        scale: CurvedAnimation(
          parent: _animCtrl,
          curve: const Interval(0.0, 0.35, curve: Curves.easeOutBack),
        ),
        child: Container(
          width: diameter,
          height: diameter,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: surfaceColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: accent,
              width: widget.borderLineStyle == 2 ? 2.8 : 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withOpacity(0.32),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Container(
            decoration: widget.borderLineStyle == 1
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
                  child: Icon(_resolveIcon(), color: Colors.white, size: 13),
                ),
                const SizedBox(height: 5),
                Flexible(
                  child: _buildWordHighlightText(
                    textAlign: TextAlign.center,
                    baseStyle: baseTextStyle.copyWith(
                      fontSize: (12.0 * scale).clamp(10.0, 16.0),
                    ),
                    highlightColor: hlColor,
                    maxLines: 3,
                  ),
                ),
                if (widget.alert.remainingWird != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    '${widget.alert.remainingWird}',
                    style: baseTextStyle.copyWith(
                      fontSize: 11,
                      color: accent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    } else {
      cardWidget = Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.90,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: (13 * scale).clamp(10.0, 18.0),
          vertical: (7 * scale).clamp(6.0, 12.0),
        ),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: cardRadius,
          border: Border.all(
            color: accent,
            width: widget.borderLineStyle == 2
                ? 2.6
                : (cfg.showOrnaments ? 1.8 : 1.2),
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withOpacity(
                widget.borderLineStyle == 2 ? 0.36 : 0.20,
              ),
              blurRadius: widget.borderLineStyle == 2 ? 14 : 9,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: (26 * scale).clamp(22.0, 32.0),
              height: (26 * scale).clamp(22.0, 32.0),
              decoration: BoxDecoration(
                color: iconColor,
                shape: shapeIdx == 2 ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: shapeIdx == 2 ? BorderRadius.circular(7) : null,
              ),
              child: Icon(_resolveIcon(), color: Colors.white, size: 14),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: _buildWordHighlightText(
                textAlign: TextAlign.right,
                baseStyle: baseTextStyle,
                highlightColor: hlColor,
              ),
            ),
            if (widget.alert.remainingWird != null) ...[
              const SizedBox(width: 8),
              CircleAvatar(
                radius: 15,
                backgroundColor: accent.withOpacity(0.16),
                child: Text(
                  '${widget.alert.remainingWird}',
                  style: baseTextStyle.copyWith(
                    fontSize: 11.5,
                    color: accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    Widget interactiveCard = GestureDetector(
      onTap: widget.onTapDecrementWird != null
          ? () => widget.onTapDecrementWird!()
          : (widget.alert.dismissOnTap ? widget.onDismiss : widget.onOpenTarget),
      child: cardWidget,
    );

    if (widget.alert.isWirdReminder) {
      interactiveCard = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: interactiveCard),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onLater != null)
                InkWell(
                  onTap: () => widget.onLater!(),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: accent, width: 1.4),
                    ),
                    child: Text(
                      'لاحقاً',
                      style: baseTextStyle.copyWith(
                        fontSize: 11.5,
                        color: accent,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 5),
              InkWell(
                onTap: widget.onDismiss,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: accent.withOpacity(0.5)),
                  ),
                  child: Icon(Icons.close_rounded, size: 14, color: textColor),
                ),
              ),
            ],
          ),
        ],
      );
    }

    Widget finalOverlay = interactiveCard;
    if (isHangingThread) {
      final screenH = MediaQuery.of(context).size.height;
      final cordLen = switch (cfg.anchorPosition) {
        OverlayAnchorPosition.center => screenH * 0.24,
        OverlayAnchorPosition.bottom => screenH * 0.48,
        OverlayAnchorPosition.top => 24.0,
      };
      finalOverlay = AnimatedBuilder(
        animation: _animCtrl,
        builder: (context, child) {
          final t = _animCtrl.value;
          final angle = math.sin(t * math.pi * 4) * (1.0 - t) * 0.065;
          return Transform.rotate(
            angle: angle,
            alignment: Alignment.topCenter,
            child: child,
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 4,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Container(
              width: 2.5,
              height: cordLen,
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
            interactiveCard,
          ],
        ),
      );
    }

    return SafeArea(
      child: Align(
        alignment: _resolveAlignment(forceTop: isHangingThread),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            10,
            isHangingThread ? 0 : 10,
            10,
            10,
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(
              color: Colors.transparent,
              child: finalOverlay,
            ),
          ),
        ),
      ),
    );
  }
}
