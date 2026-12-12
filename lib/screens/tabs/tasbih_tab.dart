import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/azkari_hub_service.dart';

class TasbihTab extends StatefulWidget {
  final String fontFamily;
  final double appFontScale;
  final ValueChanged<int>? onTasbihUpdated;

  const TasbihTab({
    super.key,
    this.fontFamily = 'Cairo',
    this.appFontScale = 1.0,
    this.onTasbihUpdated,
  });

  @override
  State<TasbihTab> createState() => _TasbihTabState();
}

class _TasbihTabState extends State<TasbihTab> {
  static const List<String> _phrases = <String>[
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
    'سُبْحَانَ اللَّهِ الْعَظِيمِ',
    'الْحَمْدُ لِلَّهِ',
    'اللَّهُ أَكْبَرُ',
    'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ وَأَتُوبُ إِلَيْهِ',
    'لَا إِلَهَ إِلَّا اللَّهُ',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    'سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
    'لَا إِلَهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّي كُنْتُ مِنَ الظَّالِمِينَ',
    'حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ',
    'رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الْغَفُورُ',
    'سُبْحَانَ اللَّهِ عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ',
    'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
  ];

  static const List<int> _targets = <int>[33, 100, 1000];

  int _selectedPhraseIndex = 0;
  int _targetCount = 33;
  int _cycleCount = 0;
  int _totalCount = 0;
  bool _soundEnabled = true;
  bool _vibrateEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadInitialState();
  }

  Future<void> _loadInitialState() async {
    final total = await AzkariHubService.getTasbihCount();
    final phrase = await AzkariHubService.getTasbihPhrase();
    if (!mounted) return;
    final int safeTotal = total is int ? total : 0;
    final int phraseIdx = phrase is String ? _phrases.indexOf(phrase) : -1;
    setState(() {
      _totalCount = safeTotal;
      _cycleCount = _targetCount > 0 ? safeTotal % _targetCount : safeTotal;
      if (phraseIdx >= 0) {
        _selectedPhraseIndex = phraseIdx;
      }
    });
  }

  Future<void> _onTapTasbih() async {
    if (_vibrateEnabled) {
      HapticFeedback.lightImpact();
    }
    if (_soundEnabled) {
      SystemSound.play(SystemSoundType.click);
    }

    final currentPhrase = _phrases[_selectedPhraseIndex];
    final nextTotal = await AzkariHubService.incrementTasbih(
      phrase: currentPhrase,
    );
    final int safeTotal = nextTotal is int ? nextTotal : _totalCount + 1;

    if (!mounted) return;
    setState(() {
      _totalCount = safeTotal;
      _cycleCount = _targetCount > 0 ? safeTotal % _targetCount : safeTotal;
    });

    widget.onTasbihUpdated?.call(safeTotal);
  }

  Future<void> _onResetCycle() async {
    if (!mounted) return;
    setState(() {
      _cycleCount = 0;
    });
  }

  Future<void> _onResetAll() async {
    await AzkariHubService.resetTasbih();
    if (!mounted) return;
    setState(() {
      _cycleCount = 0;
      _totalCount = 0;
    });
    widget.onTasbihUpdated?.call(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final lightAccent = Color.lerp(primary, Colors.white, 0.28) ?? primary;
    final darkAccent = Color.lerp(primary, Colors.black, 0.18) ?? primary;
    final scale = widget.appFontScale.clamp(0.85, 1.35);

    const int beadsCount = 33;
    final int activeBeads = _targetCount > 0
        ? (((_cycleCount % _targetCount) / _targetCount) * beadsCount)
            .floor()
            .clamp(0, beadsCount)
        : 0;
    final int progressPercent = _targetCount > 0
        ? (((_cycleCount / _targetCount) * 100).round()).clamp(0, 100)
        : 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141E30) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: primary.withOpacity(0.25)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedPhraseIndex,
                  isExpanded: true,
                  icon: Icon(Icons.keyboard_arrow_down_rounded, color: primary),
                  items: List.generate(_phrases.length, (i) {
                    return DropdownMenuItem<int>(
                      value: i,
                      child: Text(
                        _phrases[i],
                        style: TextStyle(
                          fontFamily: widget.fontFamily,
                          fontSize: 14.5 * scale,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }),
                  onChanged: (val) async {
                    if (val == null) return;
                    setState(() => _selectedPhraseIndex = val);
                    await AzkariHubService.setTasbihPhrase(_phrases[val]);
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SmallToggleChip(
                    label: 'طقة خفيفة',
                    icon: Icons.volume_up_rounded,
                    active: _soundEnabled,
                    primary: primary,
                    isDark: isDark,
                    fontFamily: widget.fontFamily,
                    scale: scale,
                    onTap: () => setState(() => _soundEnabled = !_soundEnabled),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SmallToggleChip(
                    label: 'اهتزاز خفيف',
                    icon: Icons.vibration_rounded,
                    active: _vibrateEnabled,
                    primary: primary,
                    isDark: isDark,
                    fontFamily: widget.fontFamily,
                    scale: scale,
                    onTap: () =>
                        setState(() => _vibrateEnabled = !_vibrateEnabled),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: _targets.map((t) {
                final selected = _targetCount == t;
                return ChoiceChip(
                  label: Text(
                    'الهدف: $t',
                    style: TextStyle(
                      fontFamily: widget.fontFamily,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5 * scale,
                      color: selected ? Colors.white : null,
                    ),
                  ),
                  selected: selected,
                  selectedColor: primary,
                  onSelected: (_) {
                    setState(() {
                      _targetCount = t;
                      _cycleCount = _totalCount % t;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              onTap: _onTapTasbih,
              child: SizedBox(
                width: 292,
                height: 292,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(292, 292),
                      painter: _HeroRosaryPainter(
                        beadsCount: beadsCount,
                        activeBeads: activeBeads,
                        activeColor: primary,
                        highlightColor: lightAccent,
                        inactiveColor: isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                    Container(
                      width: 156,
                      height: 156,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            lightAccent,
                            darkAccent,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withOpacity(0.35),
                            blurRadius: 24,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$_cycleCount',
                            style: TextStyle(
                              fontFamily: widget.fontFamily,
                              fontSize: 40 * scale,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.22),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$_targetCount /',
                              style: TextStyle(
                                fontFamily: widget.fontFamily,
                                fontSize: 13 * scale,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141E30) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: primary.withOpacity(0.18),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _BottomMetricItem(
                      icon: Icons.flag_rounded,
                      value: '$_targetCount',
                      label: 'الهدف',
                      accentColor: primary,
                      fontFamily: widget.fontFamily,
                      scale: scale,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 44,
                    color: Colors.grey.withOpacity(0.25),
                  ),
                  Expanded(
                    child: _BottomMetricItem(
                      icon: Icons.show_chart_rounded,
                      value: '$progressPercent%',
                      label: 'التقدم',
                      accentColor: primary,
                      fontFamily: widget.fontFamily,
                      scale: scale,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 44,
                    color: Colors.grey.withOpacity(0.25),
                  ),
                  Expanded(
                    child: _BottomMetricItem(
                      icon: Icons.sync_rounded,
                      value: '$_totalCount',
                      label: 'الإجمالي',
                      accentColor: primary,
                      fontFamily: widget.fontFamily,
                      scale: scale,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _onResetCycle,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(
                      'تصفير الدورة',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5 * scale,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _onResetAll,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.restart_alt_rounded),
                    label: Text(
                      'إعادة ضبط الكل',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5 * scale,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroRosaryPainter extends CustomPainter {
  final int beadsCount;
  final int activeBeads;
  final Color activeColor;
  final Color highlightColor;
  final Color inactiveColor;

  _HeroRosaryPainter({
    required this.beadsCount,
    required this.activeBeads,
    required this.activeColor,
    required this.highlightColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2 + 6);
    final radius = math.min(size.width, size.height) / 2 - 22;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = inactiveColor.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    final topBead = Offset(center.dx, center.dy - radius - 2);
    final imamHead = Offset(center.dx, center.dy - radius - 14);
    canvas.drawLine(
      topBead,
      imamHead,
      Paint()
        ..color = activeColor
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: imamHead, width: 14, height: 18),
        const Radius.circular(6),
      ),
      Paint()..color = activeColor,
    );

    for (int i = 0; i < beadsCount; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i / beadsCount);
      final beadCenter = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );

      final bool isCurrent = activeBeads > 0 && i == (activeBeads - 1);
      final bool isDone = i < activeBeads;

      final linkAngle = angle - (math.pi / beadsCount);
      final linkCenter = Offset(
        center.dx + radius * math.cos(linkAngle),
        center.dy + radius * math.sin(linkAngle),
      );
      canvas.drawCircle(
        linkCenter,
        2.1,
        Paint()..color = isDone ? activeColor.withOpacity(0.7) : inactiveColor,
      );

      final beadRadius = isCurrent ? 8.8 : 7.6;
      final paint = Paint()
        ..color = isCurrent
            ? highlightColor
            : (isDone ? activeColor : inactiveColor);
      canvas.drawCircle(beadCenter, beadRadius, paint);

      canvas.drawCircle(
        Offset(beadCenter.dx - 2.2, beadCenter.dy - 2.2),
        2.0,
        Paint()..color = Colors.white.withOpacity(0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HeroRosaryPainter oldDelegate) {
    return oldDelegate.beadsCount != beadsCount ||
        oldDelegate.activeBeads != activeBeads ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.highlightColor != highlightColor ||
        oldDelegate.inactiveColor != inactiveColor;
  }
}

class _SmallToggleChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final Color primary;
  final bool isDark;
  final String fontFamily;
  final double scale;
  final VoidCallback onTap;

  const _SmallToggleChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.primary,
    required this.isDark,
    required this.fontFamily,
    required this.scale,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? primary.withOpacity(0.14)
              : (isDark ? const Color(0xFF141E30) : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? primary : Colors.grey.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: active ? primary : Colors.grey,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 12 * scale,
                fontWeight: FontWeight.w600,
                color: active ? primary : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomMetricItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color accentColor;
  final String fontFamily;
  final double scale;

  const _BottomMetricItem({
    required this.icon,
    required this.value,
    required this.label,
    required this.accentColor,
    required this.fontFamily,
    required this.scale,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          size: 18,
          color: accentColor,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 17 * scale,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 12 * scale,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
