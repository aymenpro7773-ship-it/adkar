import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/adhkar/adhkar_bundle.dart';
import '../../services/dynamic_catalog_service.dart';
import '../../services/notification_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/open_catalog_sheet.dart';

class AdhkarTextFileSpec {
  final String key;
  final String title;
  final String fileName;
  final String category;
  final String? audioTitle;
  final List<AudioReciterOption> audioOptions;
  final bool isDynamic;

  const AdhkarTextFileSpec({
    required this.key,
    required this.title,
    required this.fileName,
    required this.category,
    this.audioTitle,
    this.audioOptions = const [],
    this.isDynamic = false,
  });

  bool get hasDedicatedTopAudio =>
      audioTitle != null && audioOptions.isNotEmpty;
}

class AdhkarEntryRecord {
  final String id;
  final String fileKey;
  final String text;
  final int count;
  final String reward;
  final String? customAudioUrl;

  const AdhkarEntryRecord({
    required this.id,
    required this.fileKey,
    required this.text,
    required this.count,
    required this.reward,
    this.customAudioUrl,
  });

  AdhkarEntryRecord copyWith({
    String? id,
    String? fileKey,
    String? text,
    int? count,
    String? reward,
    String? customAudioUrl,
  }) {
    return AdhkarEntryRecord(
      id: id ?? this.id,
      fileKey: fileKey ?? this.fileKey,
      text: text ?? this.text,
      count: count ?? this.count,
      reward: reward ?? this.reward,
      customAudioUrl: customAudioUrl ?? this.customAudioUrl,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileKey': fileKey,
        'text': text,
        'count': count,
        'reward': reward,
        'customAudioUrl': customAudioUrl,
      };

  factory AdhkarEntryRecord.fromJson(
    Map<String, dynamic> map,
    String fileKey,
  ) {
    return AdhkarEntryRecord(
      id: (map['id'] ?? '').toString(),
      fileKey: (map['fileKey'] ?? fileKey).toString(),
      text: (map['text'] ?? '').toString(),
      count: (map['count'] as num?)?.toInt() ?? 1,
      reward: (map['reward'] ?? '').toString(),
      customAudioUrl: map['customAudioUrl'] as String?,
    );
  }
}

class AdhkarTab extends StatefulWidget {
  final int initialCategoryIndex;
  final String fontFamily;
  final double appFontScale;
  final Future<void> Function() onDhikrDone;

  const AdhkarTab({
    super.key,
    required this.initialCategoryIndex,
    required this.fontFamily,
    required this.appFontScale,
    required this.onDhikrDone,
  });

  @override
  State<AdhkarTab> createState() => _AdhkarTabState();
}

class _AdhkarTabState extends State<AdhkarTab> {
  static const String _customEntriesKey = 'azkari_custom_adhkar_entries_v1';
  static const String _customAudiosKey = 'azkari_custom_adhkar_audios_v1';
  static const String _replacedEntriesKey = 'azkari_replaced_adhkar_entries_v1';
  static const String _selectedRecitersKey = 'azkari_selected_reciters_v1';
  static const String _cachedSurahPrefix = 'azkari_cached_surah_v1_';

  static const List<AdhkarTextFileSpec> _defaultAdhkarFiles = [
    AdhkarTextFileSpec(
      key: 'my_notifications',
      title: 'أذكاري',
      category: 'أذكاري',
      fileName: 'adhkar_my_notifications.dart',
      audioTitle: 'أذكاري والتسبيح',
      audioOptions: [
        AudioReciterOption(
          id: 'my_notif_istighfar',
          reciterName: 'سيد الاستغفار — حصن المسلم',
          title: 'سيد الاستغفار',
          source: 'https://www.hisnmuslim.com/audio/ar/79.mp3',
        ),
        AudioReciterOption(
          id: 'my_notif_kursi',
          reciterName: 'آية الكرسي — حصن المسلم',
          title: 'آية الكرسي',
          source: 'https://www.hisnmuslim.com/audio/ar/75.mp3',
        ),
        AudioReciterOption(
          id: 'my_notif_sakeenah',
          reciterName: 'إذاعة آيات السكينة',
          title: 'تلاوات السكينة والذكر',
          source: 'https://qurango.net/radio/sakeenah',
        ),
        AudioReciterOption(
          id: 'my_notif_tarateel',
          reciterName: 'تراتيل قصيرة',
          title: 'تراتيل قصيرة متميزة',
          source: 'https://qurango.net/radio/tarateel',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'morning',
      title: 'أذكار الصباح',
      category: 'أذكار الصباح',
      fileName: 'morning_adhkar.dart',
      audioTitle: 'أذكار الصباح',
      audioOptions: [
        AudioReciterOption(
          id: 'morning_afasy_offline',
          reciterName: 'مشاري العفاسي',
          title: 'أذكار الصباح',
          source: 'audio/morning_adhkar.mp3',
        ),
        AudioReciterOption(
          id: 'morning_radio_online',
          reciterName: 'إذاعة أذكار الصباح',
          title: 'بث أذكار الصباح',
          source: 'https://qurango.net/radio/athkar_sabah',
        ),
        AudioReciterOption(
          id: 'morning_istighfar_online',
          reciterName: 'سيد الاستغفار — حصن المسلم',
          title: 'سيد الاستغفار',
          source: 'https://www.hisnmuslim.com/audio/ar/79.mp3',
        ),
        AudioReciterOption(
          id: 'morning_kursi_online',
          reciterName: 'آية الكرسي — حصن المسلم',
          title: 'آية الكرسي',
          source: 'https://www.hisnmuslim.com/audio/ar/75.mp3',
        ),
        AudioReciterOption(
          id: 'morning_ikhlas_online',
          reciterName: 'سورة الإخلاص — العفاسي',
          title: 'سورة الإخلاص',
          source: 'https://server8.mp3quran.net/afs/112.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'evening',
      title: 'أذكار المساء',
      category: 'أذكار المساء',
      fileName: 'evening_adhkar.dart',
      audioTitle: 'أذكار المساء',
      audioOptions: [
        AudioReciterOption(
          id: 'evening_afasy_offline',
          reciterName: 'مشاري العفاسي',
          title: 'أذكار المساء',
          source: 'audio/evening_adhkar.mp3',
        ),
        AudioReciterOption(
          id: 'evening_radio_online',
          reciterName: 'إذاعة أذكار المساء',
          title: 'بث أذكار المساء',
          source: 'https://qurango.net/radio/athkar_masa',
        ),
        AudioReciterOption(
          id: 'evening_kursi_online',
          reciterName: 'آية الكرسي — حصن المسلم',
          title: 'آية الكرسي',
          source: 'https://www.hisnmuslim.com/audio/ar/75.mp3',
        ),
        AudioReciterOption(
          id: 'evening_falaq_online',
          reciterName: 'سورة الفلق — العفاسي',
          title: 'سورة الفلق',
          source: 'https://server8.mp3quran.net/afs/113.mp3',
        ),
        AudioReciterOption(
          id: 'evening_nas_online',
          reciterName: 'سورة الناس — العفاسي',
          title: 'سورة الناس',
          source: 'https://server8.mp3quran.net/afs/114.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'ruqyah',
      title: 'الرقية الشرعية',
      category: 'الرقية الشرعية',
      fileName: 'ruqyah_adhkar.dart',
      audioTitle: 'الرقية الشرعية',
      audioOptions: [
        AudioReciterOption(
          id: 'ruqyah_tariq_offline',
          reciterName: 'طارق محمد',
          title: 'الرقية الشرعية',
          source: 'audio/ruqyah.mp3',
        ),
        AudioReciterOption(
          id: 'ruqyah_baqarah_afasy',
          reciterName: 'سورة البقرة — العفاسي',
          title: 'سورة البقرة كاملة',
          source: 'https://server8.mp3quran.net/afs/002.mp3',
        ),
        AudioReciterOption(
          id: 'ruqyah_baqarah_maher',
          reciterName: 'سورة البقرة — المعيقلي',
          title: 'سورة البقرة - ماهر المعيقلي',
          source: 'https://server12.mp3quran.net/maher/002.mp3',
        ),
        AudioReciterOption(
          id: 'ruqyah_baqarah_dosari',
          reciterName: 'سورة البقرة — الدوسري',
          title: 'سورة البقرة - ياسر الدوسري',
          source: 'https://server11.mp3quran.net/yasser/002.mp3',
        ),
        AudioReciterOption(
          id: 'ruqyah_sakeenah',
          reciterName: 'آيات السكينة',
          title: 'إذاعة آيات السكينة',
          source: 'https://qurango.net/radio/sakeenah',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'maathura',
      title: 'أدعية مأثورة',
      category: 'أدعية مأثورة',
      fileName: 'maathura_supplications.dart',
      audioTitle: 'أدعية مأثورة مختارة',
      audioOptions: [
        AudioReciterOption(
          id: 'maathura_hamm_online',
          reciterName: 'دعاء الهم والحزن — حصن المسلم',
          title: 'دعاء الهم والحزن',
          source: 'https://www.hisnmuslim.com/audio/ar/121.mp3',
        ),
        AudioReciterOption(
          id: 'maathura_istighfar_online',
          reciterName: 'سيد الاستغفار — حصن المسلم',
          title: 'سيد الاستغفار',
          source: 'https://www.hisnmuslim.com/audio/ar/79.mp3',
        ),
        AudioReciterOption(
          id: 'maathura_fatiha_afasy',
          reciterName: 'الفاتحة — مشاري العفاسي',
          title: 'سورة الفاتحة',
          source: 'https://server8.mp3quran.net/afs/001.mp3',
        ),
        AudioReciterOption(
          id: 'maathura_sakeenah',
          reciterName: 'إذاعة آيات السكينة',
          title: 'آيات السكينة والدعاء',
          source: 'https://qurango.net/radio/sakeenah',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'friday_kahf',
      title: 'الجمعة',
      category: 'الكهف والجمعة',
      fileName: 'kahf_friday_adhkar.dart',
      audioTitle: 'الكهف • الدخان • تبارك',
      audioOptions: [
        AudioReciterOption(
          id: 'kahf_dibrov_offline',
          reciterName: 'الكهف — محمد ديبروف',
          title: 'سورة الكهف',
          source: 'audio/kahf_dibrov.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_afasy_online',
          reciterName: 'الكهف — مشاري العفاسي',
          title: 'سورة الكهف - مشاري العفاسي',
          source: 'https://server8.mp3quran.net/afs/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_muaiqly_online',
          reciterName: 'الكهف — ماهر المعيقلي',
          title: 'سورة الكهف - ماهر المعيقلي',
          source: 'https://server12.mp3quran.net/maher/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_dosari_online',
          reciterName: 'الكهف — ياسر الدوسري',
          title: 'سورة الكهف - ياسر الدوسري',
          source: 'https://server11.mp3quran.net/yasser/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_ghamdi_online',
          reciterName: 'الكهف — سعد الغامدي',
          title: 'سورة الكهف - سعد الغامدي',
          source: 'https://server7.mp3quran.net/s_gmd/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_qatami_online',
          reciterName: 'الكهف — ناصر القطامي',
          title: 'سورة الكهف - ناصر القطامي',
          source: 'https://server6.mp3quran.net/qtm/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_ajmi_online',
          reciterName: 'الكهف — أحمد العجمي',
          title: 'سورة الكهف - أحمد العجمي',
          source: 'https://server10.mp3quran.net/ajm/128/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_husary_online',
          reciterName: 'الكهف — الحصري',
          title: 'سورة الكهف - محمود خليل الحصري',
          source: 'https://server13.mp3quran.net/husr/018.mp3',
        ),
        AudioReciterOption(
          id: 'kahf_abkar_online',
          reciterName: 'الكهف — إدريس أبكر',
          title: 'سورة الكهف - إدريس أبكر',
          source: 'https://server6.mp3quran.net/abkr/018.mp3',
        ),
        AudioReciterOption(
          id: 'dukhan_afasy_online',
          reciterName: 'الدخان — مشاري العفاسي',
          title: 'سورة الدخان - مشاري العفاسي',
          source: 'https://server8.mp3quran.net/afs/044.mp3',
        ),
        AudioReciterOption(
          id: 'dukhan_muaiqly_online',
          reciterName: 'الدخان — ماهر المعيقلي',
          title: 'سورة الدخان - ماهر المعيقلي',
          source: 'https://server12.mp3quran.net/maher/044.mp3',
        ),
        AudioReciterOption(
          id: 'dukhan_dosari_online',
          reciterName: 'الدخان — ياسر الدوسري',
          title: 'سورة الدخان - ياسر الدوسري',
          source: 'https://server11.mp3quran.net/yasser/044.mp3',
        ),
        AudioReciterOption(
          id: 'dukhan_ghamdi_online',
          reciterName: 'الدخان — سعد الغامدي',
          title: 'سورة الدخان - سعد الغامدي',
          source: 'https://server7.mp3quran.net/s_gmd/044.mp3',
        ),
        AudioReciterOption(
          id: 'dukhan_minshawi_online',
          reciterName: 'الدخان — المنشاوي',
          title: 'سورة الدخان - المنشاوي',
          source: 'https://server10.mp3quran.net/minsh/044.mp3',
        ),
        AudioReciterOption(
          id: 'mulk_afasy_online',
          reciterName: 'تبارك (الملك) — العفاسي',
          title: 'سورة تبارك (الملك) - مشاري العفاسي',
          source: 'https://server8.mp3quran.net/afs/067.mp3',
        ),
        AudioReciterOption(
          id: 'mulk_muaiqly_online',
          reciterName: 'تبارك (الملك) — المعيقلي',
          title: 'سورة تبارك (الملك) - ماهر المعيقلي',
          source: 'https://server12.mp3quran.net/maher/067.mp3',
        ),
        AudioReciterOption(
          id: 'mulk_dosari_online',
          reciterName: 'تبارك (الملك) — الدوسري',
          title: 'سورة تبارك (الملك) - ياسر الدوسري',
          source: 'https://server11.mp3quran.net/yasser/067.mp3',
        ),
        AudioReciterOption(
          id: 'mulk_ghamdi_online',
          reciterName: 'تبارك (الملك) — الغامدي',
          title: 'سورة تبارك (الملك) - سعد الغامدي',
          source: 'https://server7.mp3quran.net/s_gmd/067.mp3',
        ),
        AudioReciterOption(
          id: 'mulk_minshawi_online',
          reciterName: 'تبارك (الملك) — المنشاوي',
          title: 'سورة تبارك (الملك) - المنشاوي',
          source: 'https://server10.mp3quran.net/minsh/067.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'after_prayer',
      title: 'أذكار بعد الصلاة',
      category: 'أذكار بعد الصلاة',
      fileName: 'after_prayer_adhkar.dart',
      audioTitle: 'أذكار بعد الصلاة',
      audioOptions: [
        AudioReciterOption(
          id: 'after_prayer_kursi',
          reciterName: 'آية الكرسي — حصن المسلم',
          title: 'آية الكرسي بعد الصلاة',
          source: 'https://www.hisnmuslim.com/audio/ar/75.mp3',
        ),
        AudioReciterOption(
          id: 'after_prayer_ikhlas',
          reciterName: 'المعوذات — العفاسي',
          title: 'الإخلاص بعد الصلاة',
          source: 'https://server8.mp3quran.net/afs/112.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'istikhara',
      title: 'الاستخارة',
      category: 'الاستخارة',
      fileName: 'istikhara_adhkar.dart',
      audioTitle: 'دعاء الاستخارة',
      audioOptions: [
        AudioReciterOption(
          id: 'istikhara_hamm',
          reciterName: 'حصن المسلم — دعاء الفرج',
          title: 'دعاء الكرب والهم',
          source: 'https://www.hisnmuslim.com/audio/ar/121.mp3',
        ),
        AudioReciterOption(
          id: 'istikhara_fatiha',
          reciterName: 'الفاتحة — العفاسي',
          title: 'سورة الفاتحة',
          source: 'https://server8.mp3quran.net/afs/001.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'travel',
      title: 'السفر',
      category: 'دعاء السفر',
      fileName: 'travel_adhkar.dart',
      audioTitle: 'دعاء السفر',
      audioOptions: [
        AudioReciterOption(
          id: 'travel_exit',
          reciterName: 'حصن المسلم — الخروج من المنزل',
          title: 'دعاء الخروج من المنزل',
          source: 'https://www.hisnmuslim.com/audio/ar/16.mp3',
        ),
        AudioReciterOption(
          id: 'travel_kursi',
          reciterName: 'آية الكرسي — حصن المسلم',
          title: 'آية الكرسي للحفظ في السفر',
          source: 'https://www.hisnmuslim.com/audio/ar/75.mp3',
        ),
      ],
    ),
    AdhkarTextFileSpec(
      key: 'wird',
      title: 'الورد',
      category: 'الورد',
      fileName: 'wird_items.dart',
      audioTitle: 'الورد والذكر',
      audioOptions: [
        AudioReciterOption(
          id: 'wird_istighfar',
          reciterName: 'سيد الاستغفار — حصن المسلم',
          title: 'سيد الاستغفار',
          source: 'https://www.hisnmuslim.com/audio/ar/79.mp3',
        ),
        AudioReciterOption(
          id: 'wird_tarateel',
          reciterName: 'تراتيل قصيرة',
          title: 'تراتيل قرآنية',
          source: 'https://qurango.net/radio/tarateel',
        ),
      ],
    ),
  ];

  StreamSubscription<ExternalAudioSession?>? _audioSessionSub;
  StreamSubscription<void>? _catalogSub;
  Timer? _audioProgressTimer;

  int _selectedIndex = 0;
  int _audioPositionMs = 0;
  int _audioDurationMs = 0;

  bool _loading = true;
  bool _audioLoading = false;
  bool _isPaused = false;

  DynamicCatalogData _dynamicCatalog = DynamicCatalogData.empty();
  List<AdhkarTextFileSpec> _allSpecs = _defaultAdhkarFiles;

  Map<String, bool> _fileLinkedStatus = {};
  Map<String, String> _resolvedFilePaths = {};
  Map<String, List<AdhkarEntryRecord>> _entriesByFileKey = {};
  Map<String, String> _customAudioUrlsByFileKey = {};
  Map<String, String> _selectedReciterIdByFileKey = {};
  Map<String, List<AdhkarEntryRecord>> _unmappedLegacyEntries = {};
  Map<String, List<String>> _replacedBaseIds = {};

  String? _playingKey;
  int _audioPlayReqToken = 0;

  String get _activeFont => widget.fontFamily;

  List<AudioReciterOption> _audioOptionsFor(AdhkarTextFileSpec spec) {
    final options = <AudioReciterOption>[...spec.audioOptions];
    final extra = _dynamicCatalog.extraRecitersByKey[spec.key] ?? const [];
    final existingSources = options.map((e) => e.source).toSet();
    for (final opt in extra) {
      if (!existingSources.contains(opt.source)) {
        options.add(opt);
        existingSources.add(opt.source);
      }
    }
    final customUrl = _customAudioUrlsByFileKey[spec.key];
    if (customUrl != null &&
        customUrl.trim().isNotEmpty &&
        !existingSources.contains(customUrl.trim())) {
      options.add(
        AudioReciterOption(
          id: 'custom_url_${spec.key}',
          reciterName: 'رابط مخصص',
          title: spec.audioTitle ?? spec.title,
          source: customUrl.trim(),
          isCustom: true,
        ),
      );
    }
    return options;
  }

  AudioReciterOption? _activeReciterOption(AdhkarTextFileSpec spec) {
    final options = _audioOptionsFor(spec);
    if (options.isEmpty) return null;
    final selectedId = _selectedReciterIdByFileKey[spec.key];
    if (selectedId != null) {
      for (final opt in options) {
        if (opt.id == selectedId) return opt;
      }
    }
    final customUrl = _customAudioUrlsByFileKey[spec.key];
    if (customUrl != null && customUrl.trim().isNotEmpty) {
      for (final opt in options) {
        if (opt.source == customUrl.trim()) return opt;
      }
    }
    return options.first;
  }

  void _syncFromExternalSession(ExternalAudioSession? session) {
    if (!mounted) return;
    if (session == null) {
      _audioProgressTimer?.cancel();
      setState(() {
        _playingKey = null;
        _isPaused = false;
        _audioLoading = false;
        _audioPositionMs = 0;
        _audioDurationMs = 0;
      });
      return;
    }

    AdhkarTextFileSpec? matched;
    for (final s in _allSpecs) {
      if (session.id == 'top_${s.key}') {
        matched = s;
        break;
      }
    }
    if (matched == null) {
      for (final s in _allSpecs) {
        if (s.audioTitle != null && s.audioTitle == session.title) {
          matched = s;
          break;
        }
      }
    }

    if (matched != null) {
      setState(() {
        _playingKey = 'top_${matched!.key}';
        _isPaused = !session.isPlaying;
        _audioLoading = false;
      });
      _startAudioProgressPolling();
    }
  }

  void _startAudioProgressPolling() {
    _audioProgressTimer?.cancel();
    Future<void> refresh() async {
      final progress = await NotificationService.getAudioProgress();
      if (!mounted || progress == null) return;
      setState(() {
        _audioPositionMs = progress['positionMs'] ?? 0;
        _audioDurationMs = progress['durationMs'] ?? 0;
        _isPaused = (progress['isPlaying'] ?? 0) == 0;
      });
    }

    unawaited(refresh());
    _audioProgressTimer = Timer.periodic(
      const Duration(milliseconds: 700),
      (_) => unawaited(refresh()),
    );
  }

  String _formatAudioTime(int milliseconds) {
    final seconds = (milliseconds ~/ 1000).clamp(0, 86400);
    final minutes = seconds ~/ 60;
    return '${minutes.toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();

    _selectedIndex =
        widget.initialCategoryIndex.clamp(0, _allSpecs.length - 1).toInt();

    _loadAllAdhkar();
    _syncFromExternalSession(NotificationService.currentAudioSession);

    _audioSessionSub = NotificationService.audioSessionStream.listen(
      _syncFromExternalSession,
    );
    _catalogSub = DynamicCatalogService.catalogUpdatedStream.listen((_) {
      unawaited(_loadAllAdhkar());
    });
  }

  @override
  void didUpdateWidget(covariant AdhkarTab oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.initialCategoryIndex != widget.initialCategoryIndex) {
      setState(() {
        _selectedIndex = widget.initialCategoryIndex
            .clamp(0, _allSpecs.length - 1)
            .toInt();
      });
    }
  }

  @override
  void dispose() {
    _audioSessionSub?.cancel();
    _catalogSub?.cancel();
    _audioProgressTimer?.cancel();
    super.dispose();
  }

  String _keyForCategory(String category) {
    for (final spec in _defaultAdhkarFiles) {
      if (spec.category == category) {
        return spec.key;
      }
    }
    return '';
  }

  Future<void> _loadAllAdhkar() async {
    if (mounted) {
      setState(() => _loading = true);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final dynamicCatalog = await DynamicCatalogService.loadCatalog();

      final combinedSpecs = <AdhkarTextFileSpec>[
        ..._defaultAdhkarFiles,
        for (final dynCat in dynamicCatalog.extraCategories)
          if (!_defaultAdhkarFiles.any((d) => d.key == dynCat.key))
            AdhkarTextFileSpec(
              key: dynCat.key,
              title: dynCat.title,
              category: dynCat.title,
              fileName: 'محتوى مفتوح',
              audioTitle: dynCat.audioTitle,
              audioOptions: dynCat.audioOptions,
              isDynamic: true,
            ),
      ];

      final defaultBundle = AdhkarBundleRepository.buildDefaultBundle();
      final entriesMap = <String, List<AdhkarEntryRecord>>{};

      for (final spec in combinedSpecs) {
        entriesMap[spec.key] = [];
      }

      for (final item in defaultBundle) {
        final key = _keyForCategory(item.category);
        if (key.isEmpty || !entriesMap.containsKey(key)) continue;

        final cachedSurahText = item.id == 'jf_kahf_full'
            ? prefs.getString('${_cachedSurahPrefix}18')
            : item.id == 'jf_dukhan_full'
                ? prefs.getString('${_cachedSurahPrefix}44')
                : item.id == 'jf_mulk'
                    ? prefs.getString('${_cachedSurahPrefix}67')
                    : null;

        entriesMap[key]!.add(
          AdhkarEntryRecord(
            id: item.id,
            fileKey: key,
            text: (cachedSurahText != null && cachedSurahText.trim().isNotEmpty)
                ? cachedSurahText
                : item.text,
            count: item.count,
            reward: item.reward,
          ),
        );
      }

      for (final dynEntry in dynamicCatalog.extraEntries) {
        final list = entriesMap[dynEntry.categoryKey];
        if (list != null && !list.any((e) => e.id == dynEntry.id)) {
          list.add(
            AdhkarEntryRecord(
              id: dynEntry.id,
              fileKey: dynEntry.categoryKey,
              text: dynEntry.text,
              count: dynEntry.count,
              reward: dynEntry.reward,
            ),
          );
        }
      }

      final customEntriesByKey = <String, List<AdhkarEntryRecord>>{};
      final customEntriesRaw = prefs.getString(_customEntriesKey);

      if (customEntriesRaw != null && customEntriesRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(customEntriesRaw);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (value is! List) return;
              final list = <AdhkarEntryRecord>[];
              for (final item in value) {
                if (item is Map) {
                  list.add(
                    AdhkarEntryRecord.fromJson(
                      Map<String, dynamic>.from(item),
                      key.toString(),
                    ),
                  );
                }
              }
              customEntriesByKey[key.toString()] = list;
            });
          }
        } catch (_) {}
      }

      final unmapped = <String, List<AdhkarEntryRecord>>{};
      for (final entry in customEntriesByKey.entries) {
        final isKnown = combinedSpecs.any((spec) => spec.key == entry.key);
        if (!isKnown) {
          unmapped[entry.key] = entry.value;
        }
      }

      for (final spec in combinedSpecs) {
        final customItems = customEntriesByKey[spec.key] ?? [];
        entriesMap[spec.key]!.addAll(customItems);
      }

      final replaced = <String, List<String>>{};
      final replacedRaw = prefs.getString(_replacedEntriesKey);

      if (replacedRaw != null) {
        try {
          final decoded = jsonDecode(replacedRaw);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (value is List) {
                replaced[key.toString()] =
                    value.map((e) => e.toString()).toList();
              }
            });
          }
        } catch (_) {}
      }

      for (final spec in combinedSpecs) {
        final hiddenIds = replaced[spec.key] ?? [];
        entriesMap[spec.key]!.removeWhere(
          (entry) =>
              hiddenIds.contains(entry.id) && !entry.id.startsWith('custom_'),
        );
      }

      final customAudios = <String, String>{};
      final customAudiosRaw = prefs.getString(_customAudiosKey);

      if (customAudiosRaw != null && customAudiosRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(customAudiosRaw);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (value != null && value.toString().trim().isNotEmpty) {
                customAudios[key.toString()] = value.toString().trim();
              }
            });
          }
        } catch (_) {}
      }

      final selectedReciters = <String, String>{};
      final selectedRecitersRaw = prefs.getString(_selectedRecitersKey);
      if (selectedRecitersRaw != null && selectedRecitersRaw.isNotEmpty) {
        try {
          final decoded = jsonDecode(selectedRecitersRaw);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (value != null && value.toString().trim().isNotEmpty) {
                selectedReciters[key.toString()] = value.toString().trim();
              }
            });
          }
        } catch (_) {}
      }

      final statusMap = <String, bool>{};
      final pathMap = <String, String>{};

      for (final spec in combinedSpecs) {
        statusMap[spec.key] = true;
        pathMap[spec.key] = spec.isDynamic
            ? 'قسم مفتوح (${spec.title})'
            : 'lib/data/adhkar/${spec.fileName}';
      }

      if (!mounted) return;

      setState(() {
        _dynamicCatalog = dynamicCatalog;
        _allSpecs = combinedSpecs;
        _selectedIndex =
            _selectedIndex.clamp(0, combinedSpecs.length - 1).toInt();
        _entriesByFileKey = entriesMap;
        _customAudioUrlsByFileKey = customAudios;
        _selectedReciterIdByFileKey = selectedReciters;
        _unmappedLegacyEntries = unmapped;
        _replacedBaseIds = replaced;
        _fileLinkedStatus = statusMap;
        _resolvedFilePaths = pathMap;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر تحميل الاذكار: $e',
            style: TextStyle(fontFamily: _activeFont),
          ),
        ),
      );
    }
  }

  Future<void> _persistCustomEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final savedMap = <String, dynamic>{};

    for (final entry in _unmappedLegacyEntries.entries) {
      savedMap[entry.key] = entry.value.map((e) => e.toJson()).toList();
    }

    _entriesByFileKey.forEach((key, list) {
      final serializedItems = <dynamic>[];
      for (final entry in list) {
        if (entry.id.startsWith('custom_')) {
          serializedItems.add(entry.toJson());
        }
      }
      if (serializedItems.isNotEmpty) {
        savedMap[key] = serializedItems;
      }
    });

    await prefs.setString(_customEntriesKey, jsonEncode(savedMap));
    await prefs.setString(_replacedEntriesKey, jsonEncode(_replacedBaseIds));
  }

  Future<void> _persistCustomAudios() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _customAudiosKey, jsonEncode(_customAudioUrlsByFileKey));
  }

  Future<void> _persistSelectedReciters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _selectedRecitersKey,
      jsonEncode(_selectedReciterIdByFileKey),
    );
  }
  Future<void> _stopAudio() async {
    _audioPlayReqToken++;
    await NotificationService.stopAudioTrack();
    if (!mounted) return;
    setState(() {
      _playingKey = null;
      _isPaused = false;
      _audioLoading = false;
      _audioPositionMs = 0;
      _audioDurationMs = 0;
    });
  }

  Future<void> _playAudioOption(
    AdhkarTextFileSpec spec,
    AudioReciterOption option,
  ) async {
    final int reqToken = ++_audioPlayReqToken;
    final key = 'top_${spec.key}';
    if (mounted) {
      setState(() {
        _playingKey = key;
        _audioLoading = true;
        _audioPositionMs = 0;
        _audioDurationMs = 0;
      });
    }

    try {
      await NotificationService.playAudioTrack(
        id: key,
        title: '${option.title} (${option.reciterName})',
        assetPath: option.isOnline ? '' : option.source,
        url: option.isOnline ? option.source : '',
      );

      if (!mounted || reqToken != _audioPlayReqToken) return;
      setState(() {
        _playingKey = key;
        _isPaused = false;
        _audioLoading = false;
      });
      _startAudioProgressPolling();
    } catch (_) {
      if (!mounted || reqToken != _audioPlayReqToken) return;
      setState(() {
        _playingKey = null;
        _isPaused = false;
        _audioLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            option.isOnline
                ? 'تعذر تشغيل صوت ${option.reciterName}. تأكد من اتصال الإنترنت أو اختر قارئاً آخر.'
                : 'تعذر تشغيل صوت ${spec.title}. تأكد من توفر الملف الصوتي.',
            style: TextStyle(fontFamily: _activeFont),
          ),
        ),
      );
    }
  }

  Future<void> _toggleDedicatedTopAudio(AdhkarTextFileSpec spec) async {
    final activeOption = _activeReciterOption(spec);
    if (activeOption == null) return;

    final key = 'top_${spec.key}';

    if (_playingKey == key) {
      await NotificationService.pauseOrResumeAudioTrack();
      return;
    }

    await _playAudioOption(spec, activeOption);
  }

  Future<void> _selectReciter(
    AdhkarTextFileSpec spec,
    AudioReciterOption option,
  ) async {
    final previousId = _selectedReciterIdByFileKey[spec.key];
    setState(() {
      _selectedReciterIdByFileKey[spec.key] = option.id;
    });
    await _persistSelectedReciters();

    if (_playingKey == 'top_${spec.key}' && previousId != option.id) {
      await _playAudioOption(spec, option);
    }
  }

  Future<void> _openAddOrEditDhikrDialog(
    AdhkarTextFileSpec spec, {
    AdhkarEntryRecord? existing,
  }) async {
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final countCtrl =
        TextEditingController(text: (existing?.count ?? 1).toString());
    final rewardCtrl = TextEditingController(text: existing?.reward ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            existing == null
                ? 'اضافة ذكر الى (${spec.title})'
                : 'تعديل الذكر في (${spec.title})',
            style: TextStyle(
              fontFamily: _activeFont,
              fontWeight: FontWeight.bold,
              fontSize: 16 * widget.appFontScale,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: textCtrl,
                  maxLines: 4,
                  style: TextStyle(fontFamily: _activeFont),
                  decoration: InputDecoration(
                    labelText: 'نص الذكر',
                    labelStyle: TextStyle(fontFamily: _activeFont),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: countCtrl,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontFamily: _activeFont),
                  decoration: InputDecoration(
                    labelText: 'عدد التكرار',
                    labelStyle: TextStyle(fontFamily: _activeFont),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rewardCtrl,
                  maxLines: 2,
                  style: TextStyle(fontFamily: _activeFont),
                  decoration: InputDecoration(
                    labelText: 'الفضل او المصدر (اختياري)',
                    labelStyle: TextStyle(fontFamily: _activeFont),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('الغاء', style: TextStyle(fontFamily: _activeFont)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('حفظ', style: TextStyle(fontFamily: _activeFont)),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;

    final cleanText = textCtrl.text.trim();
    if (cleanText.isEmpty) return;

    final parsedCount = int.tryParse(countCtrl.text.trim()) ?? 1;
    final safeCount = parsedCount < 1 ? 1 : parsedCount;
    final cleanReward = rewardCtrl.text.trim();

    final currentList = List<AdhkarEntryRecord>.from(
      _entriesByFileKey[spec.key] ?? const [],
    );

    if (existing == null) {
      currentList.add(
        AdhkarEntryRecord(
          id: 'custom_${spec.key}_${DateTime.now().microsecondsSinceEpoch}',
          fileKey: spec.key,
          text: cleanText,
          count: safeCount,
          reward: cleanReward,
        ),
      );
    } else {
      final idx = currentList.indexWhere((e) => e.id == existing.id);
      if (idx != -1) {
        final target = currentList[idx];
        final newId = target.id.startsWith('custom_')
            ? target.id
            : 'custom_${target.id}_${DateTime.now().microsecondsSinceEpoch}';

        if (!target.id.startsWith('custom_')) {
          final hidden = List<String>.from(_replacedBaseIds[spec.key] ?? []);
          if (!hidden.contains(target.id)) {
            hidden.add(target.id);
          }
          _replacedBaseIds[spec.key] = hidden;
        }

        currentList[idx] = target.copyWith(
          id: newId,
          text: cleanText,
          count: safeCount,
          reward: cleanReward,
        );
      }
    }

    setState(() {
      _entriesByFileKey[spec.key] = currentList;
    });

    await _persistCustomEntries();
  }

  Future<void> _openAudioUrlDialog(AdhkarTextFileSpec spec) async {
    final urlCtrl = TextEditingController(
      text: _customAudioUrlsByFileKey[spec.key] ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            'ربط او تعديل صوت (${spec.title})',
            style: TextStyle(fontFamily: _activeFont),
          ),
          content: TextField(
            controller: urlCtrl,
            keyboardType: TextInputType.url,
            style: TextStyle(fontFamily: _activeFont),
            decoration: InputDecoration(
              labelText: 'رابط الصوت MP3',
              labelStyle: TextStyle(fontFamily: _activeFont),
              hintText: 'https://example.com/audio.mp3',
              hintStyle: TextStyle(fontFamily: _activeFont),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('الغاء', style: TextStyle(fontFamily: _activeFont)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('حفظ', style: TextStyle(fontFamily: _activeFont)),
            ),
          ],
        ),
      ),
    );

    if (saved != true) return;

    final val = urlCtrl.text.trim();

    if (val.isNotEmpty) {
      final uri = Uri.tryParse(val);
      if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'الرابط غير صالح. ادخل رابط HTTP او HTTPS.',
              style: TextStyle(fontFamily: _activeFont),
            ),
          ),
        );
        return;
      }
    }

    setState(() {
      if (val.isEmpty) {
        _customAudioUrlsByFileKey.remove(spec.key);
        if (_selectedReciterIdByFileKey[spec.key] == 'custom_url_${spec.key}') {
          _selectedReciterIdByFileKey.remove(spec.key);
        }
      } else {
        _customAudioUrlsByFileKey[spec.key] = val;
        _selectedReciterIdByFileKey[spec.key] = 'custom_url_${spec.key}';
      }
    });

    await _persistCustomAudios();
    await _persistSelectedReciters();
  }

  Future<void> _openCatalogManager(AdhkarTextFileSpec activeSpec) async {
    await showOpenCatalogManagerSheet(
      context,
      fontFamily: _activeFont,
      fontScale: widget.appFontScale,
      categories: [
        for (final s in _allSpecs) (key: s.key, title: s.title),
      ],
      activeCategoryKey: activeSpec.key,
    );
  }

  Future<String> _fetchSurahTextFromApis(
    int surahNumber,
    String surahTitle,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      // المصدر الأول: api.alquran.cloud
      try {
        final uri = Uri.parse(
          'https://api.alquran.cloud/v1/surah/$surahNumber/quran-simple',
        );
        final req = await client.getUrl(uri);
        final resp = await req.close().timeout(const Duration(seconds: 12));
        if (resp.statusCode >= 200 && resp.statusCode < 300) {
          final raw = await resp.transform(utf8.decoder).join();
          final decoded = jsonDecode(raw);
          final ayahs = decoded['data']?['ayahs'];
          if (ayahs is List && ayahs.isNotEmpty) {
            final buffer = StringBuffer(
              '$surahTitle كاملة:\nبِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n\n﴿',
            );
            for (int i = 0; i < ayahs.length; i++) {
              final item = ayahs[i];
              var txt = (item['text'] ?? '').toString().trim();
              final num = (item['numberInSurah'] ?? (i + 1)).toString();
              if (i == 0 && surahNumber != 1) {
                txt = txt
                    .replaceFirst('بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ', '')
                    .replaceFirst('بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ ', '')
                    .trim();
              }
              if (i > 0) buffer.write('\n');
              buffer.write('$txt ($num)');
            }
            buffer.write('﴾');
            return buffer.toString();
          }
        }
      } catch (_) {}

      // المصدر الاحتياطي: api.quran.com بالرسم العثماني
      final qUri = Uri.parse(
        'https://api.quran.com/api/v4/verses/by_chapter/$surahNumber?fields=text_uthmani&per_page=300',
      );
      final qReq = await client.getUrl(qUri);
      final qResp = await qReq.close().timeout(const Duration(seconds: 12));
      if (qResp.statusCode < 200 || qResp.statusCode >= 300) {
        throw HttpException('HTTP ${qResp.statusCode}');
      }
      final qRaw = await qResp.transform(utf8.decoder).join();
      final qDecoded = jsonDecode(qRaw);
      final verses = qDecoded['verses'];
      if (verses is! List || verses.isEmpty) {
        throw const FormatException('بيانات السورة غير مكتملة');
      }
      final buffer = StringBuffer(
        '$surahTitle كاملة:\nبِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n\n﴿',
      );
      for (int i = 0; i < verses.length; i++) {
        final item = verses[i];
        final txt = (item['text_uthmani'] ?? '').toString().trim();
        final verseKey = (item['verse_key'] ?? '').toString();
        final num = verseKey.contains(':')
            ? verseKey.split(':').last
            : (i + 1).toString();
        if (i > 0) buffer.write('\n');
        buffer.write('$txt ($num)');
      }
      buffer.write('﴾');
      return buffer.toString();
    } finally {
      client.close(force: true);
    }
  }

  Future<void> _refreshFridaySurahFromNet(
    AdhkarTextFileSpec spec,
    AdhkarEntryRecord entry,
    int surahNumber,
    String surahTitle,
  ) async {
    try {
      final freshText = await _fetchSurahTextFromApis(surahNumber, surahTitle);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_cachedSurahPrefix$surahNumber', freshText);

      final list =
          List<AdhkarEntryRecord>.from(_entriesByFileKey[spec.key] ?? const []);
      final idx = list.indexWhere((e) => e.id == entry.id);
      if (idx != -1 && mounted) {
        setState(() {
          list[idx] = list[idx].copyWith(text: freshText);
          _entriesByFileKey[spec.key] = list;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'تم تحديث وحفظ نص $surahTitle بدقة من الإنترنت.',
              style: TextStyle(fontFamily: _activeFont),
            ),
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'تعذر التحديث من الإنترنت، يتم عرض النص المحفوظ الموثّق محلياً.',
            style: TextStyle(fontFamily: _activeFont),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final cardColor = Theme.of(context).cardColor;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    final safeIdx = _selectedIndex.clamp(0, _allSpecs.length - 1).toInt();
    final activeSpec = _allSpecs[safeIdx];
    final entries = _entriesByFileKey[activeSpec.key] ?? const [];
    final isFileLinked = _fileLinkedStatus[activeSpec.key] ?? false;
    final resolvedPath =
        _resolvedFilePaths[activeSpec.key] ?? activeSpec.fileName;
    final audioOptions = _audioOptionsFor(activeSpec);
    final activeReciter = _activeReciterOption(activeSpec);
    final topAudioKey = 'top_${activeSpec.key}';
    final isTopPlaying = _playingKey == topAudioKey;

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            scrollDirection: Axis.horizontal,
            itemCount: _allSpecs.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              if (i == _allSpecs.length) {
                return ActionChip(
                  avatar: Icon(Icons.add_circle_outline_rounded,
                      size: 17, color: primary),
                  label: Text(
                    'قسم جديد',
                    style: TextStyle(
                      fontFamily: _activeFont,
                      fontSize: 12 * widget.appFontScale,
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  ),
                  onPressed: () => _openCatalogManager(activeSpec),
                );
              }
              final spec = _allSpecs[i];
              return ChoiceChip(
                label: Text(
                  '${i + 1}. ${spec.title}',
                  style: TextStyle(
                    fontFamily: _activeFont,
                    fontSize: 12 * widget.appFontScale,
                  ),
                ),
                selected: i == safeIdx,
                onSelected: (_) {
                  setState(() => _selectedIndex = i);
                },
              );
            },
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: primary.withOpacity(0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    isFileLinked ? Icons.link_rounded : Icons.link_off_rounded,
                    size: 18,
                    color: isFileLinked ? Colors.green : gold,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      resolvedPath,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _activeFont,
                        fontSize: 11.5 * widget.appFontScale,
                        color: subColor,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'قسم جديد / تحديث من النت',
                    onPressed: () => _openCatalogManager(activeSpec),
                    icon: Icon(Icons.library_add_rounded, color: gold, size: 22),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _openAddOrEditDhikrDialog(activeSpec),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: Text(
                      'اضافة',
                      style: TextStyle(fontFamily: _activeFont),
                    ),
                  ),
                ],
              ),
              if (audioOptions.isNotEmpty) ...[
                const Divider(height: 14),
                Row(
                  children: [
                    Icon(Icons.headphones_rounded, color: gold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تشغيل صوت ${activeSpec.audioTitle ?? activeSpec.title}',
                            style: TextStyle(
                              fontFamily: _activeFont,
                              fontWeight: FontWeight.bold,
                              fontSize: 13 * widget.appFontScale,
                              color: textColor,
                            ),
                          ),
                          if (activeReciter != null)
                            Text(
                              'القارئ: ${activeReciter.reciterName} (${activeReciter.isOnline ? 'بالنت' : 'بدون نت'})',
                              style: TextStyle(
                                fontFamily: _activeFont,
                                fontSize: 11.5 * widget.appFontScale,
                                color: activeReciter.isOnline
                                    ? primary
                                    : gold,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تعديل او اضافة رابط صوت',
                      icon: Icon(Icons.edit_note_rounded, color: primary),
                      onPressed: () => _openAudioUrlDialog(activeSpec),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            isTopPlaying ? Colors.orange.shade800 : primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _audioLoading
                          ? null
                          : () => _toggleDedicatedTopAudio(activeSpec),
                      icon: _audioLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(
                              isTopPlaying && !_isPaused
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                      label: Text(
                        _audioLoading
                            ? 'تحميل...'
                            : isTopPlaying && !_isPaused
                                ? 'ايقاف مؤقت'
                                : isTopPlaying && _isPaused
                                    ? 'استئناف'
                                    : 'تشغيل',
                        style: TextStyle(fontFamily: _activeFont),
                      ),
                    ),
                    if (isTopPlaying)
                      IconButton(
                        tooltip: 'ايقاف الصوت',
                        onPressed: _stopAudio,
                        icon: const Icon(
                          Icons.stop_circle_outlined,
                          color: Colors.red,
                        ),
                      ),
                  ],
                ),
                if (audioOptions.length > 1 ||
                    (audioOptions.length == 1 && audioOptions.first.isOnline)) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final opt in audioOptions) ...[
                          ChoiceChip(
                            avatar: Icon(
                              opt.isOnline
                                  ? Icons.wifi_rounded
                                  : Icons.offline_pin_rounded,
                              size: 15,
                              color: activeReciter?.id == opt.id
                                  ? Colors.white
                                  : (opt.isOnline ? primary : gold),
                            ),
                            label: Text(
                              '${opt.reciterName} • ${opt.isOnline ? 'نت' : 'بدون نت'}',
                              style: TextStyle(
                                fontFamily: _activeFont,
                                fontSize: 11 * widget.appFontScale,
                              ),
                            ),
                            selected: activeReciter?.id == opt.id,
                            onSelected: (_) => _selectReciter(activeSpec, opt),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                ],
                if (isTopPlaying && _audioDurationMs > 0) ...[
                  Row(
                    children: [
                      Text(
                        _formatAudioTime(_audioPositionMs),
                        style: TextStyle(fontSize: 11 * widget.appFontScale),
                      ),
                      Expanded(
                        child: Slider(
                          min: 0,
                          max: _audioDurationMs.toDouble(),
                          value: _audioPositionMs
                              .clamp(0, _audioDurationMs)
                              .toDouble(),
                          onChanged: (value) => setState(
                            () => _audioPositionMs = value.round(),
                          ),
                          onChangeEnd: (value) =>
                              NotificationService.seekAudioTrackTo(
                            Duration(milliseconds: value.round()),
                          ),
                        ),
                      ),
                      Text(
                        _formatAudioTime(_audioDurationMs),
                        style: TextStyle(fontSize: 11 * widget.appFontScale),
                      ),
                    ],
                  ),
                ],
              ] else ...[
                const Divider(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _openAudioUrlDialog(activeSpec),
                    icon: Icon(Icons.add_link_rounded, color: primary),
                    label: Text(
                      'إضافة رابط صوتي بالنت لهذا القسم',
                      style: TextStyle(fontFamily: _activeFont),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : entries.isEmpty
                  ? Center(
                      child: Text(
                        'لا توجد اذكار مسجلة في هذا القسم حاليا، يمكنك الضغط على «اضافة».',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: _activeFont,
                          color: subColor,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                      itemCount: entries.length,
                      itemBuilder: (_, idx) {
                        final item = entries[idx];

                        return Card(
                          color: cardColor,
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  item.text,
                                  style: TextStyle(
                                    fontFamily: _activeFont,
                                    fontSize: 19.5 * widget.appFontScale,
                                    height: 1.75,
                                    color: textColor,
                                  ),
                                ),
                                if (item.reward.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    item.reward,
                                    style: TextStyle(
                                      fontFamily: _activeFont,
                                      fontSize: 12 * widget.appFontScale,
                                      color: subColor,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'التكرار: ${item.count}',
                                      style: TextStyle(
                                        fontFamily: _activeFont,
                                        fontWeight: FontWeight.bold,
                                        color: primary,
                                      ),
                                    ),
                                    Row(
                                      children: [
                                        if (activeSpec.key == 'friday_kahf' &&
                                            (item.id == 'jf_kahf_full' ||
                                                item.id == 'jf_dukhan_full' ||
                                                item.id == 'jf_mulk')) ...[
                                          IconButton(
                                            tooltip: 'استماع للسورة من الإنترنت',
                                            icon: Icon(
                                              Icons.headphones_rounded,
                                              size: 19,
                                              color: primary,
                                            ),
                                            onPressed: () {
                                              final optId = item.id == 'jf_dukhan_full'
                                                  ? 'dukhan_afasy_online'
                                                  : item.id == 'jf_mulk'
                                                      ? 'mulk_afasy_online'
                                                      : 'kahf_afasy_online';
                                              final opts = _audioOptionsFor(activeSpec);
                                              AudioReciterOption? match;
                                              for (final o in opts) {
                                                if (o.id == optId) {
                                                  match = o;
                                                  break;
                                                }
                                              }
                                              if (match != null) {
                                                setState(() {
                                                  _selectedReciterIdByFileKey[activeSpec.key] =
                                                      match!.id;
                                                });
                                                unawaited(_persistSelectedReciters());
                                                unawaited(_playAudioOption(activeSpec, match));
                                              }
                                            },
                                          ),
                                          IconButton(
                                            tooltip: 'تحديث آيات السورة من الإنترنت',
                                            icon: Icon(
                                              Icons.cloud_sync_outlined,
                                              size: 19,
                                              color: gold,
                                            ),
                                            onPressed: () {
                                              final surahNum = item.id == 'jf_dukhan_full'
                                                  ? 44
                                                  : item.id == 'jf_mulk'
                                                      ? 67
                                                      : 18;
                                              final surahTitle = item.id == 'jf_dukhan_full'
                                                  ? 'سورة الدخان'
                                                  : item.id == 'jf_mulk'
                                                      ? 'سورة تبارك (الملك)'
                                                      : 'سورة الكهف';
                                              unawaited(
                                                _refreshFridaySurahFromNet(
                                                  activeSpec,
                                                  item,
                                                  surahNum,
                                                  surahTitle,
                                                ),
                                              );
                                            },
                                          ),
                                        ],
                                        TextButton.icon(
                                          onPressed: () =>
                                              _openAddOrEditDhikrDialog(
                                            activeSpec,
                                            existing: item,
                                          ),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                          ),
                                          label: Text(
                                            'تعديل',
                                            style: TextStyle(
                                              fontFamily: _activeFont,
                                            ),
                                          ),
                                        ),
                                        TextButton.icon(
                                          onPressed: widget.onDhikrDone,
                                          icon: const Icon(
                                            Icons.check_circle_outline,
                                            size: 18,
                                          ),
                                          label: Text(
                                            'تم',
                                            style: TextStyle(
                                              fontFamily: _activeFont,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
