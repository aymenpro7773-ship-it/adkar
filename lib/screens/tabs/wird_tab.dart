import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../data/adhkar/wird_items.dart';

class WirdTab extends StatefulWidget {
  final String fontFamily;
  final double appFontScale;
  final double largeTextScale;
  final double smallTextScale;
  final bool showOrnamentation;
  final VoidCallback? onWirdCompleted;

  const WirdTab({
    super.key,
    this.fontFamily = 'Cairo',
    this.appFontScale = 1.0,
    this.largeTextScale = 1.0,
    this.smallTextScale = 1.0,
    this.showOrnamentation = true,
    this.onWirdCompleted,
  });

  @override
  State<WirdTab> createState() => _WirdTabState();
}

class _WirdTabState extends State<WirdTab> {
  WirdCountdownState? _state;
  WirdItem _selectedItem = initialWirdItems.first;
  int _remaining = initialWirdItems.first.targetCount;
  bool _isLoading = true;
  StreamSubscription<WirdCountdownState>? _sub;

  @override
  void initState() {
    super.initState();
    WirdListenerHub.attach();
    _sub = WirdListenerHub.stream.listen((nextState) {
      if (!mounted) return;
      _applyState(nextState);
    });
    _initWird();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _applyState(WirdCountdownState s) {
    final matched = initialWirdItems.firstWhere(
      (item) => item.id == s.itemId,
      orElse: () => _selectedItem,
    );
    setState(() {
      _state = s;
      _selectedItem = matched;
      _remaining = s.remainingCount < 0 ? 0 : s.remainingCount;
      _isLoading = false;
    });
  }

  Future<void> _initWird() async {
    try {
      final s = await WirdListenerHub.loadCurrentState();
      if (!mounted) return;
      _applyState(s);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _remaining = _selectedItem.targetCount;
        _isLoading = false;
      });
    }
  }

  Future<void> _onSelectItem(WirdItem item) async {
    setState(() {
      _selectedItem = item;
      _remaining = item.targetCount;
    });
    try {
      final s = await WirdListenerHub.selectItem(item);
      if (!mounted) return;
      _applyState(s);
    } catch (_) {}
  }

  Future<void> _onTapCount() async {
    try {
      final prevRemaining = _remaining;
      final s = await WirdListenerHub.tapCountdown();
      if (!mounted) return;
      _applyState(s);
      if (prevRemaining > 0 && _remaining == 0) {
        widget.onWirdCompleted?.call();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        if (_remaining > 0) {
          _remaining--;
          if (_remaining == 0) {
            widget.onWirdCompleted?.call();
          }
        }
      });
    }
  }

  Future<void> _onReset() async {
    try {
      final s = await WirdListenerHub.resetCountdown();
      if (!mounted) return;
      _applyState(s);
    } catch (_) {
      if (!mounted) return;
      setState(() => _remaining = _selectedItem.targetCount);
    }
  }

  Future<void> _onSnooze() async {
    try {
      await WirdListenerHub.snoozeReminder(minutes: 15);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تأجيل تذكير الورد 15 دقيقة')),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    final target = _selectedItem.targetCount <= 0 ? 1 : _selectedItem.targetCount;
    final completed = (target - _remaining).clamp(0, target);
    final progress = (completed / target).clamp(0.0, 1.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primary, gold.withOpacity(0.85)],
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_stories_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'الورد اليومي',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
                                fontSize: 18 *
                                    widget.appFontScale *
                                    widget.largeTextScale,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'المتبقي: $_remaining / $target',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5 * widget.appFontScale,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.white.withOpacity(0.25),
                          valueColor:
                              const AlwaysStoppedAnimation<Color>(Colors.white),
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
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _selectedItem.title,
                          style: TextStyle(
                            fontFamily: widget.fontFamily,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5 * widget.appFontScale,
                            color: gold,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _selectedItem.text,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.amiri(
                            fontSize: 22 *
                                widget.appFontScale *
                                widget.largeTextScale,
                            height: 1.75,
                            color: textColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _onTapCount,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          icon: const Icon(Icons.fingerprint_rounded, size: 24),
                          label: Text(
                            _remaining > 0
                                ? 'تسبيح / قراءة (المتبقي $_remaining)'
                                : 'اكتمل هذا البند — اضغط لإعادة البدء',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 15 * widget.appFontScale,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _onReset,
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                label: Text(
                                  'إعادة ضبط',
                                  style: TextStyle(
                                    fontFamily: widget.fontFamily,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _onSnooze,
                                icon: const Icon(Icons.snooze_rounded, size: 18),
                                label: Text(
                                  'تأجيل 15د',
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
                const SizedBox(height: 12),
                Text(
                  'بنود الورد (${initialWirdItems.length})',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 15 * widget.appFontScale * widget.largeTextScale,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                ...initialWirdItems.map((item) {
                  final selected = item.id == _selectedItem.id;
                  return Card(
                    color: cardColor,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: selected
                            ? primary
                            : primary.withOpacity(0.15),
                        width: selected ? 1.8 : 1.0,
                      ),
                    ),
                    child: ListTile(
                      onTap: () => _onSelectItem(item),
                      title: Text(
                        item.text,
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5 * widget.appFontScale,
                          color: textColor,
                        ),
                      ),
                      subtitle: Text(
                        '${item.title} • العدد: ${item.targetCount}',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: 11.5 * widget.appFontScale,
                          color: subColor,
                        ),
                      ),
                      trailing: selected
                          ? Icon(Icons.check_circle_rounded, color: primary)
                          : Icon(Icons.chevron_left_rounded, color: subColor),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
