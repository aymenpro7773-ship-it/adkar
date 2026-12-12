import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../services/dynamic_catalog_service.dart';
import '../theme/app_theme.dart';

Future<bool?> showOpenCatalogManagerSheet(
  BuildContext context, {
  required String fontFamily,
  double fontScale = 1.0,
  List<({String key, String title})> categories = const [],
  String? activeCategoryKey,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _OpenCatalogManagerSheet(
      fontFamily: fontFamily,
      fontScale: fontScale,
      categories: categories,
      activeCategoryKey: activeCategoryKey,
    ),
  );
}

class _OpenCatalogManagerSheet extends StatefulWidget {
  final String fontFamily;
  final double fontScale;
  final List<({String key, String title})> categories;
  final String? activeCategoryKey;

  const _OpenCatalogManagerSheet({
    required this.fontFamily,
    required this.fontScale,
    required this.categories,
    this.activeCategoryKey,
  });

  @override
  State<_OpenCatalogManagerSheet> createState() =>
      _OpenCatalogManagerSheetState();
}

class _OpenCatalogManagerSheetState extends State<_OpenCatalogManagerSheet> {
  final TextEditingController _remoteUrlCtrl = TextEditingController();
  bool _busy = false;
  DynamicCatalogData? _catalog;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _remoteUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final data = await DynamicCatalogService.loadCatalog();
    if (!mounted) return;
    setState(() {
      _catalog = data;
      _remoteUrlCtrl.text = data.remoteUrl;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(fontFamily: widget.fontFamily),
        ),
      ),
    );
  }

  Future<void> _syncRemote() async {
    final url = _remoteUrlCtrl.text.trim();
    setState(() => _busy = true);
    try {
      final updated = await DynamicCatalogService.fetchRemoteCatalog(
        urlOverride: url,
      );
      if (!mounted) return;
      setState(() {
        _catalog = updated;
        _busy = false;
      });
      _snack(
        'تم التحديث بنجاح (${updated.extraCategories.length} اقسام، ${updated.extraEntries.length} ذكر)',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack('تعذر التحديث من الرابط: $e');
    }
  }

  Future<void> _openAddCategoryDialog() async {
    final titleCtrl = TextEditingController();
    final audioTitleCtrl = TextEditingController();
    final reciterCtrl = TextEditingController(text: 'قارئ بالنت');
    final audioUrlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            'إضافة قسم أذكار جديد',
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(fontFamily: widget.fontFamily),
                  decoration: InputDecoration(
                    labelText: 'اسم القسم / التبويب الجديد',
                    labelStyle: TextStyle(fontFamily: widget.fontFamily),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: audioTitleCtrl,
                  style: TextStyle(fontFamily: widget.fontFamily),
                  decoration: InputDecoration(
                    labelText: 'عنوان الصوت (اختياري)',
                    labelStyle: TextStyle(fontFamily: widget.fontFamily),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reciterCtrl,
                  style: TextStyle(fontFamily: widget.fontFamily),
                  decoration: InputDecoration(
                    labelText: 'اسم القارئ (اختياري)',
                    labelStyle: TextStyle(fontFamily: widget.fontFamily),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: audioUrlCtrl,
                  keyboardType: TextInputType.url,
                  style: TextStyle(fontFamily: widget.fontFamily),
                  decoration: InputDecoration(
                    labelText: 'رابط صوت MP3 بالنت (اختياري)',
                    hintText: 'https://...',
                    labelStyle: TextStyle(fontFamily: widget.fontFamily),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('إلغاء', style: TextStyle(fontFamily: widget.fontFamily)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('إضافة', style: TextStyle(fontFamily: widget.fontFamily)),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    final cleanTitle = titleCtrl.text.trim();
    if (cleanTitle.isEmpty) return;

    final cleanUrl = audioUrlCtrl.text.trim();
    if (cleanUrl.isNotEmpty) {
      final uri = Uri.tryParse(cleanUrl);
      if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
        _snack('رابط الصوت غير صالح (يجب ان يبدأ بـ http أو https)');
        return;
      }
    }

    final updated = await DynamicCatalogService.addLocalCategory(
      title: cleanTitle,
      audioTitle: audioTitleCtrl.text.trim(),
      reciterName: reciterCtrl.text.trim(),
      audioUrl: cleanUrl,
    );
    if (!mounted) return;
    setState(() => _catalog = updated);
    _snack('تمت إضافة القسم "$cleanTitle" بنجاح');
  }

  Future<void> _openAddReciterDialog() async {
    final allCats = <({String key, String title})>[
      ...widget.categories,
      for (final c in (_catalog?.extraCategories ?? const <DynamicCategorySpec>[]))
        if (!widget.categories.any((e) => e.key == c.key))
          (key: c.key, title: c.title),
    ];
    if (allCats.isEmpty) {
      _snack('افتح شاشة الأذكار لإضافة قارئ لقسم محدد');
      return;
    }

    String selectedKey = widget.activeCategoryKey != null &&
            allCats.any((e) => e.key == widget.activeCategoryKey)
        ? widget.activeCategoryKey!
        : allCats.first.key;
    final reciterCtrl = TextEditingController();
    final urlCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: Text(
              'إضافة قارئ / رابط صوتي بالنت',
              style: TextStyle(
                fontFamily: widget.fontFamily,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedKey,
                    decoration: InputDecoration(
                      labelText: 'القسم',
                      labelStyle: TextStyle(fontFamily: widget.fontFamily),
                      border: const OutlineInputBorder(),
                    ),
                    items: allCats
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.key,
                            child: Text(
                              c.title,
                              style: TextStyle(fontFamily: widget.fontFamily),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedKey = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reciterCtrl,
                    style: TextStyle(fontFamily: widget.fontFamily),
                    decoration: InputDecoration(
                      labelText: 'اسم القارئ',
                      hintText: 'مثال: فارس عباد',
                      labelStyle: TextStyle(fontFamily: widget.fontFamily),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    keyboardType: TextInputType.url,
                    style: TextStyle(fontFamily: widget.fontFamily),
                    decoration: InputDecoration(
                      labelText: 'رابط الصوت MP3',
                      hintText: 'https://...',
                      labelStyle: TextStyle(fontFamily: widget.fontFamily),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child:
                    Text('إلغاء', style: TextStyle(fontFamily: widget.fontFamily)),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child:
                    Text('حفظ', style: TextStyle(fontFamily: widget.fontFamily)),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok != true) return;
    final cleanUrl = urlCtrl.text.trim();
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      _snack('رابط الصوت غير صالح (يجب ان يبدأ بـ http أو https)');
      return;
    }

    final catTitle = allCats.firstWhere((c) => c.key == selectedKey).title;
    final updated = await DynamicCatalogService.addReciterOption(
      categoryKey: selectedKey,
      reciterName: reciterCtrl.text.trim(),
      url: cleanUrl,
      title: catTitle,
    );
    if (!mounted) return;
    setState(() => _catalog = updated);
    _snack('تمت إضافة القارئ إلى "$catTitle"');
  }

  Future<void> _openImportJsonDialog() async {
    final jsonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(
            'استيراد تحديث JSON مباشرة',
            style: TextStyle(
              fontFamily: widget.fontFamily,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: TextField(
            controller: jsonCtrl,
            maxLines: 7,
            style: const TextStyle(fontSize: 12),
            decoration: const InputDecoration(
              hintText: '{"categories": [...], "reciters": {...}, "items": [...]}',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('إلغاء', style: TextStyle(fontFamily: widget.fontFamily)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('استيراد', style: TextStyle(fontFamily: widget.fontFamily)),
            ),
          ],
        ),
      ),
    );

    if (ok != true) return;
    try {
      final updated =
          await DynamicCatalogService.importFromJsonString(jsonCtrl.text);
      if (!mounted) return;
      setState(() => _catalog = updated);
      _snack('تم استيراد التحديث بنجاح');
    } catch (e) {
      _snack('فشل استيراد JSON: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final gold = isDark ? AppColors.darkGold : AppColors.warmGold;
    final textColor = isDark ? AppColors.darkText : AppColors.lightText;
    final subColor = isDark ? AppColors.darkSubtext : AppColors.lightSubtext;

    final cat = _catalog;
    final extraCats = cat?.extraCategories ?? const <DynamicCategorySpec>[];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: subColor.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              Text(
                'المحتوى المفتوح والإضافات المستقبلية',
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontWeight: FontWeight.bold,
                  fontSize: 17 * widget.fontScale,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'أضف أقساماً جديدة وأذكاراً وقراء بالنت في أي وقت بدون إعادة بناء التطبيق.',
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontSize: 12 * widget.fontScale,
                  color: subColor,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _openAddCategoryDialog,
                      icon: const Icon(Icons.create_new_folder_rounded, size: 18),
                      label: Text(
                        'قسم جديد',
                        style: TextStyle(fontFamily: widget.fontFamily),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: Colors.black87,
                      ),
                      onPressed: _openAddReciterDialog,
                      icon: const Icon(Icons.record_voice_over_rounded, size: 18),
                      label: Text(
                        'إضافة قارئ بالنت',
                        style: TextStyle(fontFamily: widget.fontFamily),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _remoteUrlCtrl,
                keyboardType: TextInputType.url,
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  fontSize: 12 * widget.fontScale,
                ),
                decoration: InputDecoration(
                  labelText: 'رابط ملف التحديث المفتوح (remote_catalog.json)',
                  labelStyle: TextStyle(fontFamily: widget.fontFamily),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: _busy ? null : _syncRemote,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_download_rounded),
                label: Text(
                  _busy ? 'جاري التحديث...' : 'تحديث المحتوى من النت الآن',
                  style: TextStyle(fontFamily: widget.fontFamily),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: _openImportJsonDialog,
                    icon: const Icon(Icons.data_object_rounded, size: 18),
                    label: Text(
                      'استيراد JSON',
                      style: TextStyle(fontFamily: widget.fontFamily),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final tpl = DynamicCatalogService.buildJsonTemplate();
                      await Clipboard.setData(ClipboardData(text: tpl));
                      _snack('تم نسخ قالب JSON بنجاح (يمكنك رفعه باسم remote_catalog.json)');
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(
                      'نسخ قالب JSON',
                      style: TextStyle(fontFamily: widget.fontFamily),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Share.share(
                        DynamicCatalogService.buildJsonTemplate(),
                        subject: 'remote_catalog.json',
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(
                      'مشاركة القالب',
                      style: TextStyle(fontFamily: widget.fontFamily),
                    ),
                  ),
                ],
              ),
              if (extraCats.isNotEmpty) ...[
                const Divider(height: 22),
                Text(
                  'الأقسام المضافة (${extraCats.length}):',
                  style: TextStyle(
                    fontFamily: widget.fontFamily,
                    fontWeight: FontWeight.bold,
                    fontSize: 13 * widget.fontScale,
                  ),
                ),
                const SizedBox(height: 6),
                for (final c in extraCats)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.folder_open_rounded, color: gold),
                    title: Text(
                      c.title,
                      style: TextStyle(fontFamily: widget.fontFamily),
                    ),
                    subtitle: Text(
                      'عدد الصوتيات: ${c.audioOptions.length}',
                      style: TextStyle(
                        fontFamily: widget.fontFamily,
                        fontSize: 11.5,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        final updated =
                            await DynamicCatalogService.removeLocalCategory(c.key);
                        if (!mounted) return;
                        setState(() => _catalog = updated);
                      },
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
