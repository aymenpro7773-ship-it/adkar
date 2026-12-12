import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/adhkar/adhkar_my_notifications.dart';
import '../data/adhkar/wird_items.dart';
import '../data/stories_data.dart' as stories_mod;

class DhikrRecord {
  final String id;
  final String category;
  final String text;
  final int count;
  final String reward;
  final String audioUrl;
  final bool isCustom;

  const DhikrRecord({
    required this.id,
    required this.category,
    required this.text,
    this.count = 1,
    this.reward = '',
    this.audioUrl = '',
    this.isCustom = false,
  });

  bool get isLocalAsset =>
      audioUrl.trim().isNotEmpty && !audioUrl.trim().startsWith('http');

  String get normalizedAssetPath {
    final trimmed = audioUrl.trim();
    if (trimmed.startsWith('assets/')) {
      return trimmed.substring('assets/'.length);
    }
    return trimmed;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'category': category,
      'text': text,
      'count': count,
      'reward': reward,
      'audioUrl': audioUrl,
      'isCustom': isCustom,
    };
  }

  factory DhikrRecord.fromMap(Map<dynamic, dynamic> map) {
    return DhikrRecord(
      id: (map['id'] ?? '').toString(),
      category: (map['category'] ?? 'أذكار الصباح').toString(),
      text: (map['text'] ?? '').toString(),
      count: (map['count'] as num?)?.toInt() ?? 1,
      reward: (map['reward'] ?? '').toString(),
      audioUrl: (map['audioUrl'] ?? '').toString(),
      isCustom: map['isCustom'] == true,
    );
  }
}

class AdhkarBundleRepository {
  static const List<String> categories = [
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار بعد الصلاة',
    'أدعية مأثورة',
    'الرقية الشرعية',
    'الجمعة',
    'الاستخارة',
    'دعاء السفر',
    'الأوراد',
    'تنبيهات الأذكار',
    'القصص والعبر',
    'أذكار مخصصة',
  ];

  static Future<List<DhikrRecord>> loadAll() async {
    return AdhkarRegistryAndLoader.loadAllDhikrRecords();
  }

  static Future<void> saveAll(List<DhikrRecord> records) async {
    await AdhkarRegistryAndLoader.saveCustomRecords(records);
  }
}

class AdhkarCategoryMetadata {
  final String id;
  final String title;
  final String route;
  final bool hasAudio;
  final IconData icon;

  const AdhkarCategoryMetadata({
    required this.id,
    required this.title,
    required this.route,
    required this.hasAudio,
    required this.icon,
  });
}

class AdhkarRegistryAndLoader {
  static const String _customAdhkarKey = 'azkari_custom_adhkar_v1';

  static const List<String> audioEnabledCategories = [
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار بعد الصلاة',
    'أدعية مأثورة',
    'الرقية الشرعية',
    'الجمعة',
    'الاستخارة',
    'دعاء السفر',
  ];

  static const List<String> textOnlyCategories = [
    'الأوراد',
    'تنبيهات الأذكار',
    'القصص والعبر',
    'أذكار مخصصة',
  ];

  static const List<AdhkarCategoryMetadata> allCategories = [
    AdhkarCategoryMetadata(
      id: 'morning',
      title: 'أذكار الصباح',
      route: '/morning_adhkar',
      hasAudio: true,
      icon: Icons.wb_sunny_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'evening',
      title: 'أذكار المساء',
      route: '/evening_adhkar',
      hasAudio: true,
      icon: Icons.nights_stay_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'after_prayer',
      title: 'أذكار بعد الصلاة',
      route: '/after_prayer_adhkar',
      hasAudio: true,
      icon: Icons.mosque_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'duas',
      title: 'أدعية مأثورة',
      route: '/duas',
      hasAudio: true,
      icon: Icons.volunteer_activism_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'ruqyah',
      title: 'الرقية الشرعية',
      route: '/ruqyah',
      hasAudio: true,
      icon: Icons.healing_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'friday',
      title: 'الجمعة',
      route: '/friday',
      hasAudio: true,
      icon: Icons.auto_awesome_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'istikhara',
      title: 'الاستخارة',
      route: '/istikhara',
      hasAudio: true,
      icon: Icons.explore_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'travel',
      title: 'دعاء السفر',
      route: '/travel_dua',
      hasAudio: true,
      icon: Icons.flight_takeoff_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'wird',
      title: 'الأوراد',
      route: '/wird',
      hasAudio: false,
      icon: Icons.timer_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'my_notifications',
      title: 'تنبيهات الأذكار',
      route: '/my_adhkar',
      hasAudio: false,
      icon: Icons.notifications_active_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'stories',
      title: 'القصص والعبر',
      route: '/stories',
      hasAudio: false,
      icon: Icons.menu_book_rounded,
    ),
    AdhkarCategoryMetadata(
      id: 'custom',
      title: 'أذكار مخصصة',
      route: '/custom_adhkar',
      hasAudio: false,
      icon: Icons.edit_note_rounded,
    ),
  ];

  static bool isAudioSupportedForCategory(String categoryTitle) {
    return audioEnabledCategories.contains(categoryTitle.trim());
  }

  static List<DhikrRecord> _builtInRecords() {
    return const [
      DhikrRecord(
        id: 'm_1',
        category: 'أذكار الصباح',
        text:
            'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
        count: 1,
        reward: 'من قالها حين يصبح وحين يمسي خير له مما يجتمعان عليه.',
        audioUrl: 'audio/morning_adhkar.mp3',
      ),
      DhikrRecord(
        id: 'm_2',
        category: 'أذكار الصباح',
        text:
            'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ النُّشُورُ.',
        count: 1,
        reward: 'ذكر جامع للاستعانة بالله في بداية اليوم.',
        audioUrl: 'audio/morning_adhkar.mp3',
      ),
      DhikrRecord(
        id: 'm_3',
        category: 'أذكار الصباح',
        text:
            'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ: عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ.',
        count: 3,
        reward: 'ثلاث مرات في الصباح.',
        audioUrl: 'audio/morning_adhkar.mp3',
      ),
      DhikrRecord(
        id: 'e_1',
        category: 'أذكار المساء',
        text:
            'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ.',
        count: 1,
        reward: 'من أذكار المساء المأثورة.',
        audioUrl: 'audio/evening_adhkar.mp3',
      ),
      DhikrRecord(
        id: 'e_2',
        category: 'أذكار المساء',
        text:
            'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
        count: 3,
        reward: 'لم يضره شيء بإذن الله.',
        audioUrl: 'audio/evening_adhkar.mp3',
      ),
      DhikrRecord(
        id: 'p_1',
        category: 'أذكار بعد الصلاة',
        text:
            'أَسْتَغْفِرُ اللَّهَ (ثلاثاً)، اللَّهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ.',
        count: 1,
        reward: 'عقب السلام من الصلاة المكتوبة.',
      ),
      DhikrRecord(
        id: 'p_2',
        category: 'أذكار بعد الصلاة',
        text:
            'سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَاللَّهُ أَكْبَرُ.',
        count: 33,
        reward: 'دبر كل صلاة مكتوبة.',
      ),
      DhikrRecord(
        id: 'd_1',
        category: 'أدعية مأثورة',
        text:
            'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ.',
        count: 3,
        reward: 'من أكثر دعاء النبي ﷺ.',
      ),
      DhikrRecord(
        id: 'r_1',
        category: 'الرقية الشرعية',
        text:
            'اللَّهُمَّ رَبَّ النَّاسِ أَذْهِبِ الْبَأْسَ، اشْفِ أَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَماً.',
        count: 3,
        reward: 'من أدعية الرقية والشفاء.',
      ),
      DhikrRecord(
        id: 'f_1',
        category: 'الجمعة',
        text:
            'اللَّهُمَّ صَلِّ وَسَلِّمْ وَبَارِكْ عَلَى نَبِيِّنَا مُحَمَّدٍ وَعَلَى آلِهِ وَصَحْبِهِ أَجْمَعِينَ.',
        count: 100,
        reward: 'الإكثار من الصلاة على النبي ﷺ يوم الجمعة وليلتها.',
      ),
      DhikrRecord(
        id: 'i_1',
        category: 'الاستخارة',
        text:
            'اللَّهُمَّ إِنِّي أَسْتَخِيرُكَ بِعِلْمِكَ وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ، وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيمِ.',
        count: 1,
        reward: 'دعاء الاستخارة عند همّ بالأمر.',
      ),
      DhikrRecord(
        id: 't_1',
        category: 'دعاء السفر',
        text:
            'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ.',
        count: 1,
        reward: 'دعاء الركوب والسفر.',
      ),
    ];
  }

  static Future<List<DhikrRecord>> loadCustomRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_customAdhkarKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((m) => DhikrRecord.fromMap(m))
            .where((r) => r.text.trim().isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  static Future<void> saveCustomRecords(List<DhikrRecord> allRecords) async {
    final prefs = await SharedPreferences.getInstance();
    final customOnly = allRecords.where((r) => r.isCustom).toList();
    final encoded = jsonEncode(customOnly.map((e) => e.toMap()).toList());
    await prefs.setString(_customAdhkarKey, encoded);
  }

  static Future<List<DhikrRecord>> loadAllDhikrRecords() async {
    final custom = await loadCustomRecords();
    final fromWird = initialWirdItems.map(
      (w) => DhikrRecord(
        id: 'wird_${w.id}',
        category: 'الأوراد',
        text: w.text,
        count: w.targetCount,
        reward: w.title,
      ),
    );
    final fromNotif = myNotificationAdhkarList.map(
      (n) => DhikrRecord(
        id: 'notif_${n.id}',
        category: 'تنبيهات الأذكار',
        text: n.text,
        count: n.repeatCount,
        reward: n.title,
      ),
    );
    return [
      ...custom,
      ..._builtInRecords(),
      ...fromWird,
      ...fromNotif,
    ];
  }

  static List<dynamic> loadItemsForCategory(String categoryIdOrTitle) {
    final normalized = categoryIdOrTitle.trim();
    if (normalized == 'wird' || normalized == 'الأوراد') {
      return List<dynamic>.from(initialWirdItems);
    }
    if (normalized == 'my_notifications' || normalized == 'تنبيهات الأذكار') {
      return List<dynamic>.from(myNotificationAdhkarList);
    }
    if (normalized == 'stories' || normalized == 'القصص والعبر') {
      return List<dynamic>.from(stories_mod.storiesDataList);
    }

    final matched = allCategories.where(
      (c) => c.id == normalized || c.title == normalized,
    );
    final targetTitle = matched.isNotEmpty ? matched.first.title : normalized;
    return _builtInRecords()
        .where((item) => item.category == targetTitle)
        .toList();
  }
}
