import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/adhkar/adhkar_bundle.dart'; // عدّل المسار حسب مكان الملف
import '../theme/app_theme.dart';

class SimpleWirdView extends StatefulWidget {
  final String fontFamily;
  final double appFontScale;
  final double largeTextScale;
  final bool showOrnamentation;
  final VoidCallback? onWirdFinished;

  const SimpleWirdView({
    super.key,
    this.fontFamily = 'Cairo',
    this.appFontScale = 1.0,
    this.largeTextScale = 1.0,
    this.showOrnamentation = true,
    this.onWirdFinished,
  });

  @override
  State<SimpleWirdView> createState() => _SimpleWirdViewState();
}

class _SimpleWirdViewState extends State<SimpleWirdView> {
  List<DhikrRecord> _items = <DhikrRecord>[];
  int _index = 0;
  int _remaining = 1;
  bool _loading = true;
  bool _flash = false;
  Timer? _flashTimer;

  @override
  void initState() {
    super.initState();
    _loadWirdItems();
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadWirdItems() async {
    try {
      final all = await AdhkarBundleRepository.loadAll();
      final wirdOnly = all.where((e) => e.category == 'الورد').toList();

      final list = wirdOnly.isNotEmpty
          ? wirdOnly
          : [
              const DhikrRecord(
                id: 'wird_fallback_1',
                category: 'الورد',
                text: 'أستغفر الله وأتوب إليه.',
                count: 100,
                reward: 'الاستغفار والتوبة',
                audioUrl: 'audio/morning_adhkar.mp3',
              ),
              const DhikrRecord(
                id: 'wird_fallback_2',
                category: 'الورد',
                text: 'سبحان الله وبحمده.',
                count: 100,
                reward: 'التسبيح والتحميد',
                audioUrl: 'audio/morning_adhkar.mp3',
              ),
            ];

      if (!mounted) return;
      setState(() {
        _items = list;
        _index = 0;
        _remaining = list.first.count > 0 ? list.first.count : 1;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = const [
          DhikrRecord(
            id: 'wird_safe_1',
            category: 'الورد',
            text: 'لا إله إلا الله وحده لا شريك له.',
            count: 10,
            reward: 'ذكر وتسبيح',
            audioUrl: 'audio/morning_adhkar.mp3',
          ),
        ];
        _index = 0;
        _remaining = 10;
        _loading = false;
      });
    }
  }

  void _triggerSoftFlash() {
    _flashTimer?.cancel();
    setState(() => _flash = true);
    _flashTimer = Timer(const Duration(milliseconds: 170), () {
      if (mounted) {
        setState(() => _flash = false);
      }
    });
  }

  void _goNextItem() {
    if (_items.isEmpty) return;
    final next = (_index + 1) % _items.length;
    final nextCount = _items[next].count > 0 ? _items[next].count : 1;
    setState(() {
      _index = next;
      _remaining = nextCount;
    });
  }

  void _onTapDecrement() {
    if (_items.isEmpty) return;
    _triggerSoftFlash();

    if (_remaining > 1) {
      setState(() => _remaining--);
    } else {
      setState(() => _remaining = 0);
      widget.onWirdFinished?.call();
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        if (mounted) _goNextItem();
      });
    }
  }

  void _onLater() {
    _goNextItem();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم الانتقال للورد التالي، ويمكنك العودة لهذا الورد لاحقاً'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final current = _items[_index];
    final target = current.count > 0 ? current.count : 1;
    final progress = ((target - _remaining) / target).clamp(0.0, 1.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: _flash ? 0.78 : 1.0,
            child: Card(
              color: _flash ? primary.withOpacity(0.12) : cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: _flash ? primary : gold.withOpacity(0.45),
                  width: _flash ? 2.2 : 1.2,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_stories_rounded, color: gold),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            current.reward.isNotEmpty
                                ? current.reward
                                : 'ورد اليوم (${_index + 1} من ${_items.length})',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5 * widget.appFontScale,
                              color: gold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primary.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'المتبقي: $_remaining',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontWeight: FontWeight.bold,
                              fontSize: 13 * widget.appFontScale,
                              color: primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: primary.withOpacity(0.14),
                        valueColor: AlwaysStoppedAnimation<Color>(primary),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _onTapDecrement,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          current.text,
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
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: _onTapDecrement,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.touch_app_rounded),
                      label: Text(
                        _remaining > 0
                            ? 'تسبيح / إنقاص ($_remaining)'
                            : 'الورد التالي',
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5 * widget.appFontScale,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _onLater,
                            icon: const Icon(Icons.schedule_rounded, size: 18),
                            label: Text(
                              'لاحقاً',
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
                            onPressed: () {
                              setState(() {
                                _remaining = target;
                              });
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: Text(
                              'إعادة العدد',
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
          ),
          const SizedBox(height: 12),
          ...List.generate(_items.length, (i) {
            final item = _items[i];
            final active = i == _index;
            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: active ? primary : primary.withOpacity(0.15),
                  width: active ? 1.6 : 1,
                ),
              ),
              child: ListTile(
                onTap: () {
                  setState(() {
                    _index = i;
                    _remaining = item.count > 0 ? item.count : 1;
                  });
                },
                title: Text(
                  item.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13 * widget.appFontScale,
                    color: textColor,
                  ),
                ),
                subtitle: Text(
                  'العدد: ${item.count}',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontSize: 11.5 * widget.appFontScale,
                    color: subColor,
                  ),
                ),
                trailing: active
                    ? Icon(Icons.play_circle_fill_rounded, color: primary)
                    : Icon(Icons.chevron_left_rounded, color: subColor),
              ),
            );
          }),
        ],
      ),
    );
  }
}
