import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HijriDateInfo {
  final int year;
  final int month;
  final int day;
  final String monthName;
  final int dayOffset;

  const HijriDateInfo({
    required this.year,
    required this.month,
    required this.day,
    required this.monthName,
    required this.dayOffset,
  });

  String get fullArabic => '$day $monthName $year هـ';

  String get shortNumeric =>
      '$year/${month.toString().padLeft(2, '0')}/${day.toString().padLeft(2, '0')} هـ';
}

class HijriDateHelper {
  HijriDateHelper._();

  static const String _offsetPrefKey = 'azkari_hijri_day_offset_v1';

  static const List<String> _arabicMonths = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static Future<int> loadSavedOffset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_offsetPrefKey);
      return (saved ?? 0).clamp(-2, 2);
    } catch (_) {
      return 0;
    }
  }

  static Future<int> saveOffset(int offset) async {
    final clamped = offset.clamp(-2, 2);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_offsetPrefKey, clamped);
    } catch (_) {}
    return clamped;
  }

  static HijriDateInfo computeForDate({
    DateTime? gregorianDate,
    int dayOffset = 0,
  }) {
    final clampedOffset = dayOffset.clamp(-2, 2);
    final base = DateUtils.dateOnly(gregorianDate ?? DateTime.now()).add(
      Duration(days: clampedOffset),
    );

    final a = ((14 - base.month) / 12).floor();
    final y = base.year + 4800 - a;
    final m = base.month + 12 * a - 3;

    final jd = base.day +
        ((153 * m + 2) / 5).floor() +
        365 * y +
        (y / 4).floor() -
        (y / 100).floor() +
        (y / 400).floor() -
        32045;

    final l = jd - 1948440 + 10632;
    final n = ((l - 1) / 10631).floor();
    final remL = l - 10631 * n + 354;

    final j = (((10985 - remL) / 5316).floor()) *
            (((50 * remL) / 17719).floor()) +
        ((remL / 5670).floor()) *
            (((43 * remL) / 15238).floor());

    final nextL = remL -
        (((30 - j) / 15).floor()) *
            (((17719 * j) / 50).floor()) -
        ((j / 16).floor()) *
            (((15238 * j) / 43).floor()) +
        29;

    final hMonth = ((24 * nextL) / 709).floor().clamp(1, 12);
    final hDay = nextL - ((709 * hMonth) / 24).floor();
    final hYear = 30 * n + j - 30;
    final monthName = _arabicMonths[hMonth - 1];

    return HijriDateInfo(
      year: hYear,
      month: hMonth,
      day: hDay,
      monthName: monthName,
      dayOffset: clampedOffset,
    );
  }
}
