import 'dart:async';
import '../../services/notification_service.dart';

class WirdItem {
  final String id;
  final String title;
  final String text;
  final int targetCount;
  final bool isCustom;

  const WirdItem({
    required this.id,
    required this.title,
    required this.text,
    required this.targetCount,
    this.isCustom = false,
  });
}

class WirdListenerHub {
  WirdListenerHub._();

  static final StreamController<WirdCountdownState> _controller =
      StreamController<WirdCountdownState>.broadcast();
  static StreamSubscription<WirdCountdownState>? _serviceSub;
  static bool _attached = false;

  static Stream<WirdCountdownState> get stream => _controller.stream;

  static void attach() {
    if (_attached) return;
    _attached = true;
    _serviceSub = NotificationService.wirdStateStream.listen((state) {
      _controller.add(state);
    });
  }

  static void detach() {
    _serviceSub?.cancel();
    _serviceSub = null;
    _attached = false;
  }

  static Future<WirdCountdownState> loadCurrentState() {
    attach();
    return NotificationService.ensureWirdCountdownInitialized();
  }

  static Future<WirdCountdownState> selectItem(WirdItem item) {
    attach();
    return NotificationService.selectWirdItem(item);
  }

  static Future<WirdCountdownState> tapCountdown({bool openAlertCard = false}) {
    attach();
    return NotificationService.decrementWirdOnTap(openAlertCard: openAlertCard);
  }

  static Future<WirdCountdownState> resetCountdown() {
    attach();
    return NotificationService.resetWirdCountdown();
  }

  static Future<void> snoozeReminder({int minutes = 15}) {
    attach();
    return NotificationService.snoozeWirdReminder(minutes: minutes);
  }

  static void openWirdScreen() {
    NotificationService.navigateTo('/wird');
  }
}

const List<WirdItem> initialWirdItems = [
  // أولاً: الاستغفار والتوبة
  WirdItem(
    id: 'w_01_istighfar_1',
    title: 'أولاً: الاستغفار والتوبة',
    text: 'أستغفر الله وأتوب إليه.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_02_istighfar_2',
    title: 'أولاً: الاستغفار والتوبة',
    text: 'أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_03_istighfar_3',
    title: 'أولاً: الاستغفار والتوبة',
    text: 'رب اغفر لي وتب علي، إنك أنت التواب الرحيم.',
    targetCount: 100,
  ),

  // ثانياً: التسبيح والتحميد والتهليل
  WirdItem(
    id: 'w_04_subhanallah_bihamdih',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'سبحان الله وبحمده.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_05_subhanallah_azim',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'سبحان الله العظيم.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_06_alhamdulillah',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'الحمد لله رب العالمين.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_07_la_ilaha_illa_allah',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'لا إله إلا الله.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_08_allahu_akbar',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'الله أكبر.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_09_hawqala',
    title: 'ثانياً: التسبيح والتحميد والتهليل',
    text: 'لا حول ولا قوة إلا بالله.',
    targetCount: 100,
  ),

  // ثالثاً: أذكار عظيمة الأجر
  WirdItem(
    id: 'w_10_adad_khalqih',
    title: 'ثالثاً: أذكار عظيمة الأجر (3 مرات صباحا)',
    text: 'سبحان الله وبحمده، عدد خلقه، ورضا نفسه، وزنة عرشه، ومداد كلماته.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_11_tahlil_100',
    title: 'ثالثاً: أذكار عظيمة الأجر (100 مرة يوميا)',
    text: 'لا إله إلا الله وحده لا شريك له، له الملك وله الحمد، وهو على كل شيء قدير.',
    targetCount: 100,
  ),
  WirdItem(
    id: 'w_12_baqiyat_salihat',
    title: 'ثالثاً: أذكار عظيمة الأجر',
    text: 'سبحان الله، والحمد لله، ولا إله إلا الله، والله أكبر.',
    targetCount: 100,
  ),

  // رابعاً: الصلاة على النبي ﷺ
  WirdItem(
    id: 'w_13_salawat',
    title: 'رابعاً: الصلاة على النبي ﷺ (100 مرة يوميا أو أكثر)',
    text: 'اللهم صل وسلم وبارك على نبينا محمد.',
    targetCount: 100,
  ),

  // خامساً: أذكار الحفظ والطمأنينة
  WirdItem(
    id: 'w_14_hasbiya_allah',
    title: 'خامساً: أذكار الحفظ والطمأنينة (7 مرات صباحا ومساء)',
    text: 'حسبي الله لا إله إلا هو، عليه توكلت، وهو رب العرش العظيم.',
    targetCount: 7,
  ),
  WirdItem(
    id: 'w_15_bismillah_alladhi',
    title: 'خامساً: أذكار الحفظ والطمأنينة (3 مرات صباحا ومساء)',
    text: 'بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء، وهو السميع العليم.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_16_kalimat_tammat',
    title: 'خامساً: أذكار الحفظ والطمأنينة',
    text: 'أعوذ بكلمات الله التامات من شر ما خلق.',
    targetCount: 3,
  ),

  // سادساً: أدعية الرزق والتوفيق
  WirdItem(
    id: 'w_17_rizq_1',
    title: 'سادساً: أدعية الرزق والتوفيق',
    text: 'اللهم إني أسألك رزقا طيبا، وعلما نافعا، وعملا متقبلا.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_18_rizq_2',
    title: 'سادساً: أدعية الرزق والتوفيق',
    text: 'اللهم اكفني بحلالك عن حرامك، وأغنني بفضلك عمن سواك.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_19_rizq_3',
    title: 'سادساً: أدعية الرزق والتوفيق',
    text: 'رب إني لما أنزلت إلي من خير فقير.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_20_rizq_4',
    title: 'سادساً: أدعية الرزق والتوفيق',
    text: 'اللهم افتح لي أبواب رحمتك ورزقك وفضلك.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_21_rizq_5',
    title: 'سادساً: أدعية الرزق والتوفيق',
    text: 'اللهم بارك لي في رزقي وعملي ووقتي.',
    targetCount: 1,
  ),

  // سابعاً: أدعية المغفرة والرحمة
  WirdItem(
    id: 'w_22_maghfirah_1',
    title: 'سابعاً: أدعية المغفرة والرحمة',
    text: 'ربنا ظلمنا أنفسنا، وإن لم تغفر لنا وترحمنا لنكونن من الخاسرين.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_23_maghfirah_2',
    title: 'سابعاً: أدعية المغفرة والرحمة',
    text: 'ربنا اغفر لنا ولوالدينا وللمؤمنين يوم يقوم الحساب.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_24_maghfirah_3',
    title: 'سابعاً: أدعية المغفرة والرحمة',
    text: 'اللهم إنك عفو تحب العفو فاعف عني.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_25_maghfirah_4',
    title: 'سابعاً: أدعية المغفرة والرحمة',
    text: 'اللهم اغفر لي ذنبي كله، دقه وجله، وأوله وآخره، وعلانيته وسره.',
    targetCount: 1,
  ),

  // ثامناً: أدعية للأهل والأولاد
  WirdItem(
    id: 'w_26_ahl_1',
    title: 'ثامناً: أدعية للأهل والأولاد',
    text: 'ربنا هب لنا من أزواجنا وذرياتنا قرة أعين، واجعلنا للمتقين إماما.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_27_ahl_2',
    title: 'ثامناً: أدعية للأهل والأولاد',
    text: 'اللهم احفظ أهلي وأولادي، وبارك لي فيهم، وأصلحهم واهدهم.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_28_ahl_3',
    title: 'ثامناً: أدعية للأهل والأولاد',
    text: 'اللهم أنبت أولادنا نباتا حسنا، واجعلهم من الصالحين.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_29_ahl_4',
    title: 'ثامناً: أدعية للأهل والأولاد',
    text: 'اللهم ألف بين قلوبنا، وأصلح ذات بيننا، واجعل بيوتنا مملوءة بالسكينة والرحمة.',
    targetCount: 1,
  ),

  // تاسعاً: أدعية جامعة
  WirdItem(
    id: 'w_30_jami_1',
    title: 'تاسعاً: أدعية جامعة',
    text: 'ربنا آتنا في الدنيا حسنة، وفي الآخرة حسنة، وقنا عذاب النار.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_31_jami_2',
    title: 'تاسعاً: أدعية جامعة',
    text: 'يا مقلب القلوب، ثبت قلبي على دينك.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_32_jami_3',
    title: 'تاسعاً: أدعية جامعة',
    text: 'اللهم أعني على ذكرك وشكرك وحسن عبادتك.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_33_jami_4',
    title: 'تاسعاً: أدعية جامعة',
    text: 'اللهم إني أسألك الهدى والتقى والعفاف والغنى.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_34_jami_5',
    title: 'تاسعاً: أدعية جامعة',
    text: 'اللهم أصلح لي ديني الذي هو عصمة أمري، وأصلح لي دنياي التي فيها معاشي، وأصلح لي آخرتي التي فيها معادي.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_35_jami_6',
    title: 'تاسعاً: أدعية جامعة',
    text: 'اللهم إني أسألك العفو والعافية في الدنيا والآخرة.',
    targetCount: 3,
  ),
  WirdItem(
    id: 'w_36_jami_7',
    title: 'تاسعاً: أدعية جامعة',
    text: 'اللهم اختم لنا بالخير، واجعل آخر كلامنا من الدنيا لا إله إلا الله.',
    targetCount: 1,
  ),

  // ختام الورد
  WirdItem(
    id: 'w_37_khitam_1',
    title: 'ختام الورد',
    text: 'سبحانك اللهم وبحمدك، أشهد أن لا إله إلا أنت، أستغفرك وأتوب إليك.',
    targetCount: 1,
  ),
  WirdItem(
    id: 'w_38_khitam_2',
    title: 'ختام الورد',
    text: 'الحمد لله رب العالمين.',
    targetCount: 1,
  ),
];
