class AdhkarEntry {
  final String id;
  final String category;
  final String text;
  final int count;
  final String reward;
  final String audioUrl;
  final bool isCustom;

  const AdhkarEntry({
    required this.id,
    required this.category,
    required this.text,
    required this.count,
    required this.reward,
    required this.audioUrl,
    this.isCustom = false,
  });
}

const String _eveningAudioAsset = 'audio/evening_adhkar.mp3';
const String _eveningAudioReward = 'تلاوة مشاري العفاسي (مضمّن في صفحة أذكار المساء)';

const List<AdhkarEntry> eveningAdhkarList = [
  AdhkarEntry(
    id: 'e_01',
    category: 'أذكار المساء',
    text: '1- آية الكرسي:\nأَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ.\n﴿اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ إِلَّا بِإِذْنِهِ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ وَلَا يُحِيطُونَ بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ وَلَا يَئُودُهُ حِفْظُهُمَا وَهُوَ الْعَلِيُّ الْعَظِيمُ﴾.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_02',
    category: 'أذكار المساء',
    text: '2- سورة الإخلاص:\n﴿قُلْ هُوَ اللَّهُ أَحَدٌ ۝ اللَّهُ الصَّمَدُ ۝ لَمْ يَلِدْ وَلَمْ يُولَدْ ۝ وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ﴾.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_03',
    category: 'أذكار المساء',
    text: '3- سورة الفلق:\n﴿قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ ۝ مِنْ شَرِّ مَا خَلَقَ ۝ وَمِنْ شَرِّ غَاسِقٍ إِذَا وَقَبَ ۝ وَمِنْ شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ ۝ وَمِنْ شَرِّ حَاسِدٍ إِذَا حَسَدَ﴾.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_04',
    category: 'أذكار المساء',
    text: '4- سورة الناس:\n﴿قُلْ أَعُوذُ بِرَبِّ النَّاسِ ۝ مَلِكِ النَّاسِ ۝ إِلَٰهِ النَّاسِ ۝ مِنْ شَرِّ الْوَسْوَاسِ الْخَنَّاسِ ۝ الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ ۝ مِنَ الْجِنَّةِ وَالنَّاسِ﴾.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_05',
    category: 'أذكار المساء',
    text: '5- أمسينا وأمسى الملك لله:\nأَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.\nرَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا.\nرَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ.\nرَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_06',
    category: 'أذكار المساء',
    text: '6- اللهم بك أمسينا:\nاللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_07',
    category: 'أذكار المساء',
    text: '7- سيد الاستغفار:\nاللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي، فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_08',
    category: 'أذكار المساء',
    text: '8- اللهم إني أمسيت أشهدك:\nاللَّهُمَّ إِنِّي أَمْسَيْتُ أُشْهِدُكَ، وَأُشْهِدُ حَمَلَةَ عَرْشِكَ، وَمَلَائِكَتَكَ، وَجَمِيعَ خَلْقِكَ، أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ وَحْدَكَ لَا شَرِيكَ لَهُ، وَأَنَّ مُحَمَّدًا عَبْدُكَ وَرَسُولُكَ.',
    count: 4,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_09',
    category: 'أذكار المساء',
    text: '9- اللهم ما أمسى بي من نعمة:\nاللَّهُمَّ مَا أَمْسَى بِي مِنْ نِعْمَةٍ أَوْ بِأَحَدٍ مِنْ خَلْقِكَ، فَمِنْكَ وَحْدَكَ لَا شَرِيكَ لَكَ، فَلَكَ الْحَمْدُ وَلَكَ الشُّكْرُ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_10',
    category: 'أذكار المساء',
    text: '10- اللهم عافني في بدني:\nاللَّهُمَّ عَافِنِي فِي بَدَنِي، اللَّهُمَّ عَافِنِي فِي سَمْعِي، اللَّهُمَّ عَافِنِي فِي بَصَرِي، لَا إِلَهَ إِلَّا أَنْتَ.\nاللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْكُفْرِ وَالْفَقْرِ، وَأَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ، لَا إِلَهَ إِلَّا أَنْتَ.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_11',
    category: 'أذكار المساء',
    text: '11- حسبي الله لا إله إلا هو:\nحَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ، عَلَيْهِ تَوَكَّلْتُ، وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ.',
    count: 7,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_12',
    category: 'أذكار المساء',
    text: '12- اللهم إني أسألك العفو والعافية:\nاللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ، اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي دِينِي وَدُنْيَايَ وَأَهْلِي وَمَالِي.\nاللَّهُمَّ اسْتُرْ عَوْرَاتِي، وَآمِنْ رَوْعَاتِي، اللَّهُمَّ احْفَظْنِي مِنْ بَيْنِ يَدَيَّ، وَمِنْ خَلْفِي، وَعَنْ يَمِينِي، وَعَنْ شِمَالِي، وَمِنْ فَوْقِي، وَأَعُوذُ بِعَظَمَتِكَ أَنْ أُغْتَالَ مِنْ تَحْتِي.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_13',
    category: 'أذكار المساء',
    text: '13- اللهم عالم الغيب والشهادة:\nاللَّهُمَّ عَالِمَ الْغَيْبِ وَالشَّهَادَةِ، فَاطِرَ السَّمَاوَاتِ وَالْأَرْضِ، رَبَّ كُلِّ شَيْءٍ وَمَلِيكَهُ، أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا أَنْتَ، أَعُوذُ بِكَ مِنْ شَرِّ نَفْسِي، وَمِنْ شَرِّ الشَّيْطَانِ وَشِرْكِهِ، وَأَنْ أَقْتَرِفَ عَلَى نَفْسِي سُوءًا، أَوْ أَجُرَّهُ إِلَى مُسْلِمٍ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_14',
    category: 'أذكار المساء',
    text: '14- بسم الله الذي لا يضر مع اسمه شيء:\nبِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ، وَهُوَ السَّمِيعُ الْعَلِيمُ.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_15',
    category: 'أذكار المساء',
    text: '15- رضيت بالله رباً:\nرَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_16',
    category: 'أذكار المساء',
    text: '16- يا حي يا قيوم:\nيَا حَيُّ يَا قَيُّومُ، بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِي كُلَّهُ، وَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_17',
    category: 'أذكار المساء',
    text: '17- أمسينا على فطرة الإسلام:\nأَمْسَيْنَا عَلَى فِطْرَةِ الْإِسْلَامِ، وَعَلَى كَلِمَةِ الْإِخْلَاصِ، وَعَلَى دِينِ نَبِيِّنَا مُحَمَّدٍ ﷺ، وَعَلَى مِلَّةِ أَبِينَا إِبْرَاهِيمَ حَنِيفًا مُسْلِمًا، وَمَا كَانَ مِنَ الْمُشْرِكِينَ.',
    count: 1,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_18',
    category: 'أذكار المساء',
    text: '18- سبحان الله وبحمده:\nسُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
    count: 100,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_19',
    category: 'أذكار المساء',
    text: '19- لا إله إلا الله وحده لا شريك له:\nلَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ.',
    count: 10,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_20',
    category: 'أذكار المساء',
    text: '20- أستغفر الله وأتوب إليه:\nأَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ.',
    count: 100,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_21',
    category: 'أذكار المساء',
    text: '21- أعوذ بكلمات الله التامات:\nأَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
    count: 3,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
  AdhkarEntry(
    id: 'e_22',
    category: 'أذكار المساء',
    text: '22- الصلاة على النبي ﷺ:\nاللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ.',
    count: 10,
    reward: _eveningAudioReward,
    audioUrl: _eveningAudioAsset,
  ),
];
