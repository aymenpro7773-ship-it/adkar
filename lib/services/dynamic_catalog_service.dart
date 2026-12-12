import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

class AudioReciterOption {
  final String id;
  final String reciterName;
  final String title;
  final String source;
  final bool isCustom;

  const AudioReciterOption({
    required this.id,
    required this.reciterName,
    required this.title,
    required this.source,
    this.isCustom = false,
  });

  bool get isOnline =>
      source.trim().startsWith('http://') ||
      source.trim().startsWith('https://');

  bool get isOfflineAsset => !isOnline && source.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'id': id,
        'reciterName': reciterName,
        'title': title,
        'source': source,
        'isCustom': isCustom,
      };

  factory AudioReciterOption.fromJson(
    Map<String, dynamic> map, {
    bool defaultCustom = false,
  }) {
    final source = (map['source'] ?? map['url'] ?? map['asset'] ?? '')
        .toString()
        .trim();
    final reciterName = (map['reciterName'] ?? map['reciter'] ?? 'قارئ')
        .toString()
        .trim();
    final title = (map['title'] ?? reciterName).toString().trim();
    final rawId = (map['id'] ?? '').toString().trim();
    return AudioReciterOption(
      id: rawId.isNotEmpty
          ? rawId
          : 'rec_${reciterName.hashCode}_${source.hashCode}',
      reciterName: reciterName.isNotEmpty ? reciterName : 'قارئ',
      title: title.isNotEmpty ? title : 'تلاوة',
      source: source,
      isCustom: (map['isCustom'] as bool?) ?? defaultCustom,
    );
  }
}

class DynamicCategorySpec {
  final String key;
  final String title;
  final String audioTitle;
  final List<AudioReciterOption> audioOptions;

  const DynamicCategorySpec({
    required this.key,
    required this.title,
    required this.audioTitle,
    this.audioOptions = const [],
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'audioTitle': audioTitle,
        'audioOptions': audioOptions.map((e) => e.toJson()).toList(),
      };

  factory DynamicCategorySpec.fromJson(Map<String, dynamic> map) {
    final rawKey = (map['key'] ?? '').toString().trim();
    final title = (map['title'] ?? 'قسم جديد').toString().trim();
    final audioTitle = (map['audioTitle'] ?? title).toString().trim();
    final options = <AudioReciterOption>[];
    final rawAudioList = map['audioOptions'];
    if (rawAudioList is List) {
      for (final item in rawAudioList) {
        if (item is Map) {
          final parsed = AudioReciterOption.fromJson(
            Map<String, dynamic>.from(item),
            defaultCustom: true,
          );
          if (parsed.source.isNotEmpty) {
            options.add(parsed);
          }
        }
      }
    }
    final singleUrl = (map['audioUrl'] ?? '').toString().trim();
    if (singleUrl.isNotEmpty && options.isEmpty) {
      options.add(
        AudioReciterOption(
          id: 'cat_opt_${rawKey.hashCode}',
          reciterName: (map['reciterName'] ?? 'استماع بالنت').toString().trim(),
          title: audioTitle,
          source: singleUrl,
          isCustom: true,
        ),
      );
    }
    return DynamicCategorySpec(
      key: rawKey.isNotEmpty
          ? rawKey
          : 'open_${DateTime.now().millisecondsSinceEpoch}',
      title: title.isNotEmpty ? title : 'قسم جديد',
      audioTitle: audioTitle.isNotEmpty ? audioTitle : title,
      audioOptions: options,
    );
  }
}

class DynamicEntryRecord {
  final String id;
  final String categoryKey;
  final String text;
  final int count;
  final String reward;

  const DynamicEntryRecord({
    required this.id,
    required this.categoryKey,
    required this.text,
    required this.count,
    required this.reward,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'categoryKey': categoryKey,
        'text': text,
        'count': count,
        'reward': reward,
      };

  factory DynamicEntryRecord.fromJson(Map<String, dynamic> map) {
    final catKey = (map['categoryKey'] ?? map['fileKey'] ?? '').toString().trim();
    final text = (map['text'] ?? '').toString().trim();
    final rawId = (map['id'] ?? '').toString().trim();
    return DynamicEntryRecord(
      id: rawId.isNotEmpty
          ? rawId
          : 'open_entry_${catKey.hashCode}_${text.hashCode}',
      categoryKey: catKey,
      text: text,
      count: ((map['count'] as num?)?.toInt() ?? 1).clamp(1, 9999),
      reward: (map['reward'] ?? '').toString().trim(),
    );
  }
}

class DynamicCatalogData {
  final String remoteUrl;
  final List<DynamicCategorySpec> extraCategories;
  final Map<String, List<AudioReciterOption>> extraRecitersByKey;
  final List<DynamicEntryRecord> extraEntries;
  final String? lastSyncedAt;

  const DynamicCatalogData({
    required this.remoteUrl,
    required this.extraCategories,
    required this.extraRecitersByKey,
    required this.extraEntries,
    this.lastSyncedAt,
  });

  factory DynamicCatalogData.empty({String? remoteUrl}) => DynamicCatalogData(
        remoteUrl: remoteUrl ?? DynamicCatalogService.defaultRemoteUrl,
        extraCategories: const [],
        extraRecitersByKey: const {},
        extraEntries: const [],
        lastSyncedAt: null,
      );

  Map<String, dynamic> toJson() => {
        'remoteUrl': remoteUrl,
        'categories': extraCategories.map((c) => c.toJson()).toList(),
        'reciters': extraRecitersByKey.map(
          (k, v) => MapEntry(k, v.map((o) => o.toJson()).toList()),
        ),
        'items': extraEntries.map((e) => e.toJson()).toList(),
        'lastSyncedAt': lastSyncedAt,
      };
}

class DynamicCatalogService {
  DynamicCatalogService._();

  static const String defaultRemoteUrl =
      'https://raw.githubusercontent.com/aymenpro7773-ship-it/adkar/main/remote_catalog.json';

  static const String _catalogStorageKey = 'azkari_open_dynamic_catalog_v1';
  static const String _remoteUrlStorageKey = 'azkari_open_catalog_url_v1';

  static final StreamController<void> _updateController =
      StreamController<void>.broadcast();
  static Stream<void> get catalogUpdatedStream => _updateController.stream;

  static Future<String> getRemoteUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_remoteUrlStorageKey)?.trim() ?? '';
    return saved.isNotEmpty ? saved : defaultRemoteUrl;
  }

  static Future<void> setRemoteUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final clean = url.trim();
    if (clean.isEmpty) {
      await prefs.remove(_remoteUrlStorageKey);
    } else {
      await prefs.setString(_remoteUrlStorageKey, clean);
    }
  }

  static Future<DynamicCatalogData> loadCatalog() async {
    final prefs = await SharedPreferences.getInstance();
    final remoteUrl = await getRemoteUrl();
    final raw = prefs.getString(_catalogStorageKey);
    if (raw == null || raw.trim().isEmpty) {
      return DynamicCatalogData.empty(remoteUrl: remoteUrl);
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return _parseCatalogMap(
          Map<String, dynamic>.from(decoded),
          fallbackRemoteUrl: remoteUrl,
        );
      }
    } catch (_) {}
    return DynamicCatalogData.empty(remoteUrl: remoteUrl);
  }

  static DynamicCatalogData _parseCatalogMap(
    Map<String, dynamic> map, {
    required String fallbackRemoteUrl,
  }) {
    final categories = <DynamicCategorySpec>[];
    final seenCatKeys = <String>{};
    final rawCats = map['categories'];
    if (rawCats is List) {
      for (final item in rawCats) {
        if (item is Map) {
          final parsed =
              DynamicCategorySpec.fromJson(Map<String, dynamic>.from(item));
          if (seenCatKeys.add(parsed.key)) {
            categories.add(parsed);
          }
        }
      }
    }

    final recitersByKey = <String, List<AudioReciterOption>>{};
    final rawReciters = map['reciters'];
    if (rawReciters is Map) {
      rawReciters.forEach((key, value) {
        if (value is List) {
          final list = <AudioReciterOption>[];
          for (final item in value) {
            if (item is Map) {
              final opt = AudioReciterOption.fromJson(
                Map<String, dynamic>.from(item),
                defaultCustom: true,
              );
              if (opt.source.isNotEmpty) list.add(opt);
            }
          }
          if (list.isNotEmpty) {
            recitersByKey[key.toString()] = list;
          }
        }
      });
    }

    final entries = <DynamicEntryRecord>[];
    final rawItems = map['items'] ?? map['entries'];
    if (rawItems is List) {
      for (final item in rawItems) {
        if (item is Map) {
          final parsed =
              DynamicEntryRecord.fromJson(Map<String, dynamic>.from(item));
          if (parsed.categoryKey.isNotEmpty && parsed.text.isNotEmpty) {
            entries.add(parsed);
          }
        }
      }
    }

    final remoteUrl = (map['remoteUrl'] ?? '').toString().trim();
    return DynamicCatalogData(
      remoteUrl: remoteUrl.isNotEmpty ? remoteUrl : fallbackRemoteUrl,
      extraCategories: categories,
      extraRecitersByKey: recitersByKey,
      extraEntries: entries,
      lastSyncedAt: map['lastSyncedAt']?.toString(),
    );
  }

  static Future<void> saveCatalog(DynamicCatalogData data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_catalogStorageKey, jsonEncode(data.toJson()));
    _updateController.add(null);
  }

  static Future<DynamicCatalogData> addLocalCategory({
    required String title,
    String? audioTitle,
    String? reciterName,
    String? audioUrl,
  }) async {
    final current = await loadCatalog();
    final key = 'open_${DateTime.now().millisecondsSinceEpoch}';
    final cleanTitle = title.trim();
    final cleanUrl = (audioUrl ?? '').trim();
    final options = <AudioReciterOption>[];
    if (cleanUrl.isNotEmpty) {
      options.add(
        AudioReciterOption(
          id: 'opt_${DateTime.now().millisecondsSinceEpoch}',
          reciterName:
              (reciterName ?? '').trim().isNotEmpty ? reciterName!.trim() : 'قارئ بالنت',
          title:
              (audioTitle ?? '').trim().isNotEmpty ? audioTitle!.trim() : cleanTitle,
          source: cleanUrl,
          isCustom: true,
        ),
      );
    }

    final nextCategories = List<DynamicCategorySpec>.from(current.extraCategories)
      ..add(
        DynamicCategorySpec(
          key: key,
          title: cleanTitle,
          audioTitle:
              (audioTitle ?? '').trim().isNotEmpty ? audioTitle!.trim() : cleanTitle,
          audioOptions: options,
        ),
      );

    final updated = DynamicCatalogData(
      remoteUrl: current.remoteUrl,
      extraCategories: nextCategories,
      extraRecitersByKey: current.extraRecitersByKey,
      extraEntries: current.extraEntries,
      lastSyncedAt: current.lastSyncedAt,
    );
    await saveCatalog(updated);
    return updated;
  }

  static Future<DynamicCatalogData> removeLocalCategory(String key) async {
    final current = await loadCatalog();
    final nextCategories =
        current.extraCategories.where((c) => c.key != key).toList();
    final nextReciters = Map<String, List<AudioReciterOption>>.from(
      current.extraRecitersByKey,
    )..remove(key);
    final nextEntries =
        current.extraEntries.where((e) => e.categoryKey != key).toList();

    final updated = DynamicCatalogData(
      remoteUrl: current.remoteUrl,
      extraCategories: nextCategories,
      extraRecitersByKey: nextReciters,
      extraEntries: nextEntries,
      lastSyncedAt: current.lastSyncedAt,
    );
    await saveCatalog(updated);
    return updated;
  }

  static Future<DynamicCatalogData> addReciterOption({
    required String categoryKey,
    required String reciterName,
    required String url,
    String? title,
  }) async {
    final current = await loadCatalog();
    final nextReciters = Map<String, List<AudioReciterOption>>.from(
      current.extraRecitersByKey,
    );
    final list = List<AudioReciterOption>.from(nextReciters[categoryKey] ?? []);
    list.add(
      AudioReciterOption(
        id: 'custom_rec_${DateTime.now().microsecondsSinceEpoch}',
        reciterName: reciterName.trim().isNotEmpty ? reciterName.trim() : 'قارئ مضاف',
        title: (title ?? '').trim().isNotEmpty ? title!.trim() : 'تلاوة مضافة',
        source: url.trim(),
        isCustom: true,
      ),
    );
    nextReciters[categoryKey] = list;

    final updated = DynamicCatalogData(
      remoteUrl: current.remoteUrl,
      extraCategories: current.extraCategories,
      extraRecitersByKey: nextReciters,
      extraEntries: current.extraEntries,
      lastSyncedAt: current.lastSyncedAt,
    );
    await saveCatalog(updated);
    return updated;
  }

  static Future<DynamicCatalogData> importFromJsonString(String jsonStr) async {
    final decoded = jsonDecode(jsonStr.trim());
    if (decoded is! Map) {
      throw const FormatException('صيغة JSON غير صحيحة: يجب ان تبدأ بكائن {}');
    }
    final incoming = _parseCatalogMap(
      Map<String, dynamic>.from(decoded),
      fallbackRemoteUrl: await getRemoteUrl(),
    );
    final merged = await _mergeCatalog(incoming, markSyncedNow: true);
    return merged;
  }

  static Future<DynamicCatalogData> fetchRemoteCatalog({String? urlOverride}) async {
    final targetUrl = (urlOverride ?? await getRemoteUrl()).trim();
    final uri = Uri.tryParse(targetUrl);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw const FormatException('رابط التحديث غير صالح');
    }
    if (urlOverride != null && urlOverride.trim().isNotEmpty) {
      await setRemoteUrl(targetUrl);
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(const Duration(seconds: 14));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('تعذر التحميل (${response.statusCode})');
      }
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const FormatException('ملف التحديث ليس JSON صالحا');
      }
      final incoming = _parseCatalogMap(
        Map<String, dynamic>.from(decoded),
        fallbackRemoteUrl: targetUrl,
      );
      return await _mergeCatalog(incoming, markSyncedNow: true);
    } finally {
      client.close(force: true);
    }
  }

  static Future<DynamicCatalogData> _mergeCatalog(
    DynamicCatalogData incoming, {
    bool markSyncedNow = false,
  }) async {
    final existing = await loadCatalog();

    final catMap = <String, DynamicCategorySpec>{
      for (final c in existing.extraCategories) c.key: c,
    };
    for (final c in incoming.extraCategories) {
      catMap[c.key] = c;
    }

    final recitersMap = <String, List<AudioReciterOption>>{};
    existing.extraRecitersByKey.forEach((k, v) {
      recitersMap[k] = List<AudioReciterOption>.from(v);
    });
    incoming.extraRecitersByKey.forEach((k, v) {
      final list = recitersMap[k] ?? <AudioReciterOption>[];
      final existingSources = list.map((o) => o.source).toSet();
      for (final opt in v) {
        if (!existingSources.contains(opt.source)) {
          list.add(opt);
          existingSources.add(opt.source);
        }
      }
      recitersMap[k] = list;
    });

    final entryMap = <String, DynamicEntryRecord>{
      for (final e in existing.extraEntries) e.id: e,
    };
    for (final e in incoming.extraEntries) {
      entryMap[e.id] = e;
    }

    final merged = DynamicCatalogData(
      remoteUrl: incoming.remoteUrl,
      extraCategories: catMap.values.toList(),
      extraRecitersByKey: recitersMap,
      extraEntries: entryMap.values.toList(),
      lastSyncedAt:
          markSyncedNow ? DateTime.now().toIso8601String() : existing.lastSyncedAt,
    );
    await saveCatalog(merged);
    return merged;
  }

  static Future<void> clearRemoteAdditions() async {
    final url = await getRemoteUrl();
    await saveCatalog(DynamicCatalogData.empty(remoteUrl: url));
  }

  static String buildJsonTemplate() {
    const template = {
      'categories': [
        {
          'key': 'quran_duas',
          'title': 'أدعية قرآنية',
          'audioTitle': 'تلاوة أدعية قرآنية',
          'audioOptions': [
            {
              'id': 'quran_duas_r1',
              'reciterName': 'القارئ الأول (بالنت)',
              'title': 'أدعية قرآنية مختارة',
              'source': 'https://www.hisnmuslim.com/audio/ar/ar_7esn_AlMoslem_by_Doors_036.mp3',
            }
          ],
        }
      ],
      'reciters': {
        'morning': [
          {
            'id': 'morning_custom_extra',
            'reciterName': 'قارئ إضافي بالنت',
            'title': 'أذكار الصباح',
            'source': 'https://archive.org/download/way2sona_20160320_2316/athkar_11.mp3',
          }
        ]
      },
      'items': [
        {
          'id': 'open_q_1',
          'categoryKey': 'quran_duas',
          'text': 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ.',
          'count': 3,
          'reward': 'من جوامع الدعاء في القرآن الكريم',
        }
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(template);
  }
}
