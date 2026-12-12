import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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
  StreamSubscription<AzkariSettingsConfig>? _settingsSub;
  StreamSubscription<ActiveDhikrAlert?>? _alertSub;

  @override
  void initState() {
    super.initState();
    _loadInitialConfig();
    _settingsSub = NotificationService.settingsStream.listen((cfg) {
      if (!mounted) return;
      setState(() => _config = cfg);
    });
    _alertSub = NotificationService.activeAlertStream.listen((alert) {
      if (!mounted) return;
      setState(() => _activeAlert = alert);
    });
  }

  Future<void> _loadInitialConfig() async {
    final cfg = await NotificationService.getSettingsConfig();
    if (!mounted) return;
    setState(() => _config = cfg);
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
        return Stack(
          children: [
            if (child != null) child,
            if (alert != null)
              StyledDhikrOverlayBanner(
                alert: alert,
                config: _config,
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
        );
      },
    );
  }
}

class StyledDhikrOverlayBanner extends StatelessWidget {
  final ActiveDhikrAlert alert;
  final AzkariSettingsConfig config;
  final VoidCallback onDismiss;
  final Future<void> Function()? onLater;
  final Future<void> Function()? onTapDecrementWird;
  final VoidCallback onOpenTarget;

  const StyledDhikrOverlayBanner({
    super.key,
    required this.alert,
    required this.config,
    required this.onDismiss,
    this.onLater,
    this.onTapDecrementWird,
    required this.onOpenTarget,
  });

  Alignment _resolveAlignment() {
    if (config.useCustomAlignment) {
      return Alignment(
        config.customAlignmentX.clamp(-1.0, 1.0),
        config.customAlignmentY.clamp(-1.0, 1.0),
      );
    }

    double y = -0.82;
    if (config.anchorPosition == OverlayAnchorPosition.center) {
      y = 0.0;
    } else if (config.anchorPosition == OverlayAnchorPosition.bottom) {
      y = 0.82;
    }

    double x = 0.0;
    if (config.sideAlignment == OverlaySideAlignment.right) {
      x = 0.75;
    } else if (config.sideAlignment == OverlaySideAlignment.left) {
      x = -0.75;
    }

    return Alignment(x, y);
  }

  IconData _resolveIcon() {
    switch (config.iconShapeName) {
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

  @override
  Widget build(BuildContext context) {
    final palette = NotificationPalette.fromConfig(config);
    final scale = config.effectiveScale;

    double maxWidth = 420;
    double padding = 14;
    if (config.cardSize == OverlayCardSize.compact) {
      maxWidth = 340;
      padding = 11;
    } else if (config.cardSize == OverlayCardSize.large) {
      maxWidth = 480;
      padding = 18;
    }

    return SafeArea(
      child: Align(
        alignment: _resolveAlignment(),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Material(
              elevation: 10,
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                constraints: BoxConstraints(maxWidth: maxWidth * scale),
                padding: EdgeInsets.all(padding * scale),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [palette.surfaceStart, palette.surfaceEnd],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: palette.borderColor,
                    width: config.showOrnaments ? 2.0 : 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primaryColor.withOpacity(0.18),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34 * scale,
                          height: 34 * scale,
                          decoration: BoxDecoration(
                            color: palette.badgeBg,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _resolveIcon(),
                            color: palette.primaryColor,
                            size: 18 * scale,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            alert.title,
                            style: AppTheme.resolveFontStyle(
                              config.alertFontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5 * scale * config.appFontScale,
                              color: palette.primaryColor,
                            ),
                          ),
                        ),
                        if (config.showOrnaments)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              palette.ornamentGlyph,
                              style: TextStyle(
                                color: palette.secondaryColor,
                                fontSize: 11 * scale,
                              ),
                            ),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: onDismiss,
                          icon: Icon(
                            Icons.close_rounded,
                            color: palette.mutedTextColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: onTapDecrementWird != null
                          ? () => onTapDecrementWird!()
                          : (alert.dismissOnTap ? onDismiss : null),
                      child: Text(
                        alert.body,
                        textAlign: TextAlign.center,
                        style: AppTheme.resolveFontStyle(
                          config.alertFontFamily,
                          fontSize: 16 * scale * config.appFontScale,
                          height: 1.55,
                          fontWeight: FontWeight.w600,
                          color: palette.textColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.end,
                      children: [
                        if (onTapDecrementWird != null)
                          OutlinedButton.icon(
                            onPressed: () => onTapDecrementWird!(),
                            icon: const Icon(Icons.exposure_minus_1_rounded,
                                size: 17),
                            label: Text(
                              'تسبيح (${alert.remainingWird ?? 0})',
                              style: AppTheme.resolveFontStyle(
                                  config.alertFontFamily),
                            ),
                          ),
                        if (onLater != null)
                          TextButton.icon(
                            onPressed: () => onLater!(),
                            icon: const Icon(Icons.snooze_rounded, size: 17),
                            label: Text(
                              'لاحقاً',
                              style: AppTheme.resolveFontStyle(
                                  config.alertFontFamily),
                            ),
                          ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: palette.primaryColor,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: onOpenTarget,
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: Text(
                            'فتح',
                            style: AppTheme.resolveFontStyle(
                                config.alertFontFamily),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
