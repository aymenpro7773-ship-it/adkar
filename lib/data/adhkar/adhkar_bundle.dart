import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_my_notifications.dart' as notif_data;
import 'after_prayer_adhkar.dart' as after_prayer_data;
import 'evening_adhkar.dart' as evening_data;
import 'istikhara_adhkar.dart' as istikhara_data;
import 'kahf_friday_adhkar.dart' as kahf_data;
import 'maathura_supplications.dart' as maathura_data;
import 'morning_adhkar.dart' as morning_data;
import 'ruqyah_adhkar.dart' as ruqyah_data;
import 'travel_adhkar.dart' as travel_data;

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
    required this.count,
    required this.reward,
    required this.audioUrl,
    this.isCustom = false,
  });

  bool get isLocalAsset =>
      !audioUrl.startsWith('http://') && !audioUrl.startsWith('https://');

  String get normalizedAssetPath {
    String path = audioUrl.trim();
    if (path.startsWith('assets/')) {
      path = path.substring('assets/'.length);
    }
    return path;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'text': text,
        'count': count,
        'reward': reward,
        'audioUrl': audioUrl,
        'isCustom': isCustom,
      };

  factory DhikrRecord.fromJson(Map<String, dynamic> map, int index) {
    final String cat = (map['category'] ?? 'أذكاري').toString();
    final String parsedId =
        (map['id'] ?? 'dhikr_${index}_${cat.hashCode}').toString();
    return DhikrRecord(
      id: parsedId,
      category: cat,
      text: (map['text'] ?? '').toString(),
      count: int.tryParse((map['count'] ?? 1).toString()) ?? 1,
      reward: (map['reward'] ?? '').toString(),
      audioUrl: (map['audioUrl'] ?? 'audio/morning_adhkar.mp3').toString(),
      isCustom: map['isCustom'] == true || parsedId.startsWith('custom_'),
    );
  }
}

class AdhkarBundleRepository {
  static const String _storageKey = 'custom_adhkar_bundle_v1';
  static const String _initializedKey = 'custom_adhkar_bundle_initialized_v1';

  static const List<String> categories = [
    'أذكاري',
    'أذكار الصباح',
    'أذكار المساء',
    'أذكار بعد الصلاة',
    'الرقية الشرعية',
    'الكهف والجمعة',
    'الاستخارة',
    'دعاء السفر',
    'أدعية مأثورة',
    'الورد',
  ];

  static const List _defaultWirdSeeds = [
    {
      'id': 'w_01_istighfar_1',
      'text': 'أستغفر الله وأتوب إليه.',
      'count': 100,
      'reward': 'الاستغفار والتوبة',
    },
    {
      'id': 'w_04_subhanallah_bihamdih',
      'text': 'سبحان الله وبحمده.',
      'count': 100,
      'reward': 'التسبيح والتحميد والتهليل',
    },
    {
      'id': 'w_11_tahlil_100',
      'text':
          'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير.',
      'count': 100,
      'reward': 'أذكار عظيمة الأجر',
    },
    {
      'id': 'w_13_salawat',
      'text': 'اللهم صل وسلم وبارك على نبينا محمد.',
      'count': 100,
      'reward': 'الصلاة على النبي ﷺ',
    },
    {
      'id': 'w_14_hasbiya_allah',
      'text':
          'حسبي الله لا إله إلا هو، عليه توكلت، وهو رب العرش العظيم.',
      'count': 7,
      'reward': 'أذكار الحفظ والطمأنينة',
    },
  ];

  static List<DhikrRecord> buildDefaultBundle() {
    final List<DhikrRecord> all = [];

    for (final item in notif_data.myNotificationAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'أذكاري',
        text: item.text,
        count: 1,
        reward: item.reward,
        audioUrl: item.audioUrl,
        isCustom: item.isCustom,
      ));
    }

    for (final item in morning_data.morningAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'أذكار الصباح',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: 'audio/morning_adhkar.mp3',
        isCustom: item.isCustom,
      ));
    }

    for (final item in evening_data.eveningAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'أذكار المساء',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: 'audio/evening_adhkar.mp3',
        isCustom: item.isCustom,
      ));
    }

    for (final item in after_prayer_data.afterPrayerAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'أذكار بعد الصلاة',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: item.audioUrl,
        isCustom: item.isCustom,
      ));
    }

    for (final item in ruqyah_data.ruqyahAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'الرقية الشرعية',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: 'audio/ruqyah.mp3',
        isCustom: item.isCustom,
      ));
    }

    for (final item in kahf_data.kahfFridayAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'الكهف والجمعة',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: 'audio/kahf_dibrov.mp3',
        isCustom: item.isCustom,
      ));
    }

    for (final item in istikhara_data.istikharaAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'الاستخارة',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: item.audioUrl,
        isCustom: item.isCustom,
      ));
    }

    for (final item in travel_data.travelAdhkarList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'دعاء السفر',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: item.audioUrl,
        isCustom: item.isCustom,
      ));
    }

    for (final item in maathura_data.maathuraSupplicationsList) {
      all.add(DhikrRecord(
        id: item.id,
        category: 'أدعية مأثورة',
        text: item.text,
        count: item.count,
        reward: item.reward,
        audioUrl: item.audioUrl,
        isCustom: item.isCustom,
      ));
    }

    for (final seed in _defaultWirdSeeds) {
      all.add(DhikrRecord(
        id: seed['id'] as String,
        category: 'الورد',
        text: seed['text'] as String,
        count: seed['count'] as int,
        reward: seed['reward'] as String,
        audioUrl: 'audio/morning_adhkar.mp3',
        isCustom: false,
      ));
    }

    return all;
  }

  static Future<List<DhikrRecord>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final bool initialized = prefs.getBool(_initializedKey) ?? false;
    final String? storedJson = prefs.getString(_storageKey);

    if (initialized && storedJson != null) {
      try {
        final decoded = json.decode(storedJson);
        if (decoded is List && decoded.isNotEmpty) {
          return List<DhikrRecord>.generate(
            decoded.length,
            (i) => DhikrRecord.fromJson(
              Map<String, dynamic>.from(decoded[i] as Map),
              i,
            ),
          );
        }
      } catch (_) {}
    }

    final seeded = buildDefaultBundle();
    await saveAll(seeded);
    return seeded;
  }

  static Future<void> saveAll(List<DhikrRecord> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      json.encode(items.map((e) => e.toJson()).toList()),
    );
    await prefs.setBool(_initializedKey, true);
  }

  static Future<List<DhikrRecord>> restoreDefaults() async {
    final seeded = buildDefaultBundle();
    await saveAll(seeded);
    return seeded;
  }
}
