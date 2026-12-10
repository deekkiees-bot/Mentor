import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';
import 'package:flutter_compass/flutter_compass.dart';

void main() {
  runApp(const MentorApp());
}

const Color emerald = Color(0xFF064E3B);
const Color gold = Color(0xFFD4AF37);

class DuaEntry {
  final String arabic;
  final String transliteration;
  final String meaning;

  const DuaEntry({
    required this.arabic,
    required this.transliteration,
    required this.meaning,
  });
}

const List<DuaEntry> masnoonDuas = [
  DuaEntry(
    arabic: 'بِسْمِ اللَّهِ',
    transliteration: 'Bismillah.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် စတင်ပါ၏။',
  ),
  DuaEntry(
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
    transliteration: 'Alhamdu lillahil-ladhi ahyana ba’da ma amatana wa ilayhin-nushur.',
    meaning: 'ကျွန်ုပ်တို့ကို အိပ်စက်စေပြီးနောက် ပြန်လည်နိုးထစေတော်မူသော အလ္လာဟ်အရှင်မြတ်အား ချီးမွမ်းပါ၏။ နောက်ဆုံး ပြန်လည်ထမြောက်ရာသည် အရှင်ထံတော်သို့ပင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
    transliteration: 'Bismika Allahumma amutu wa ahya.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏နာမတော်ဖြင့် ကျွန်ုပ်သည် အိပ်စက်ပြီး အရှင်၏အလိုတော်ဖြင့် ပြန်လည်နိုးထပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ',
    transliteration: 'Allahumma inni a’udhu bika minal-khubuthi wal-khaba’ith.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ မကောင်းဆိုးဝါး ဂျင်န်အထီး၊ အမတို့၏ ဘေးရန်မှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'غُفْرَانَكَ',
    transliteration: 'Ghufranak.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင့်ထံမှ ခွင့်လွှတ်မှုကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
    transliteration: 'Allahummaftah li abwaba rahmatik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်အတွက် အရှင်၏ ကရုဏာတော်တံခါးများကို ဖွင့်ပေးတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
    transliteration: 'Allahumma inni as’aluka min fadlik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏ ကျေးဇူးတော်နှင့် ပေးသနားမှုကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'بِسْمِ اللَّهِ تَوَكَّلْتُ عَلَى اللَّهِ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    transliteration: 'Bismillah, tawakkaltu ‘alallah, wa la hawla wa la quwwata illa billah.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် ထွက်ခွာပါ၏။ အလ္လာဟ်အရှင်မြတ်အပေါ် ယုံကြည်အားကိုးပါ၏။ အလ္လာဟ်အရှင်မြတ်၏ အကူအညီမရှိလျှင် အင်အားနှင့် စွမ်းဆောင်နိုင်မှု မရှိပါ။',
  ),
  DuaEntry(
    arabic: 'أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ',
    transliteration: 'Ashhadu an la ilaha illallahu wahdahu la sharika lah, wa ashhadu anna Muhammadan ‘abduhu wa rasuluh.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်တစ်ပါးတည်းသာ ကိုးကွယ်ရာအရှင်ဖြစ်ပြီး မိတ်ဖက်မရှိကြောင်း သက်သေခံပါ၏။ မုဟမ္မဒ် ﷺ သည် အရှင်၏ကျွန်နှင့် ရစူလ်တမန်တော်ဖြစ်ကြောင်းလည်း သက်သေခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ وَالصَّلَاةِ الْقَائِمَةِ آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ',
    transliteration: 'Allahumma rabba hadhihid-da‘watit-tammah was-salatil-qa’imah, ati Muhammadanil-wasilata wal-fadilah, wab‘athhu maqaman mahmudan alladhi wa‘adtah.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ဤပြည့်စုံသော ခေါ်သံနှင့် တည်ထောင်မည့် ဆွလာသ်၏ အရှင်၊ မုဟမ္မဒ် ﷺ အား ဝစီလဟ်နှင့် မြင့်မြတ်သောဂုဏ်ကို ပေးသနားတော်မူပါ။ အရှင်က ကတိပြုထားသော ချီးမွမ်းခံရသည့် အဆင့်အတန်းသို့ ပို့ဆောင်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
    transliteration: 'Alhamdu lillahil-ladhi at’amani hadha wa razaqanihi min ghayri hawlin minni wa la quwwah.',
    meaning: 'ဤအစားအစာကို ကျွန်ုပ်အား ကျွေးမွေးပြီး ကျွန်ုပ်၏ အစွမ်းအစ၊ အင်အားမပါဘဲ ပေးသနားတော်မူသော အလ္လာဟ်အရှင်မြတ်အား ချီးမွမ်းပါ၏။',
  ),
];

const List<DuaEntry> hadithDuas = [
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ بِأَنِّي أَشْهَدُ أَنَّكَ أَنْتَ اللَّهُ لَا إِلَهَ إِلَّا أَنْتَ الْأَحَدُ الصَّمَدُ الَّذِي لَمْ يَلِدْ وَلَمْ يُولَدْ وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ',
    transliteration: 'Allahumma inni as’aluka bi-anni ashhadu annaka Antallah, la ilaha illa Anta, al-Ahadus-Samad, alladhi lam yalid wa lam yulad wa lam yakun lahu kufuwan ahad.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်သည် အလ္လာဟ်ဖြစ်တော်မူပြီး အရှင်မှတစ်ပါး ကိုးကွယ်ရာမရှိကြောင်း ကျွန်ုပ်သက်သေခံပါ၏။ အရှင်သည် တစ်ပါးတည်းသော၊ အားလုံးက အားကိုးရာဖြစ်သောအရှင်၊ မမွေးဖွားသကဲ့သို့ မွေးဖွားခြင်းလည်း မရှိ၊ အရှင်နှင့် တူညီသူလည်း မရှိပါ။ ထိုသို့ သက်သေခံလျက် အရှင့်ထံ တောင်းလျှောက်ပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ بِأَنَّ لَكَ الْحَمْدَ لَا إِلَهَ إِلَّا أَنْتَ الْمَنَّانُ بَدِيعُ السَّمَاوَاتِ وَالْأَرْضِ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ يَا حَيُّ يَا قَيُّومُ',
    transliteration: 'Allahumma inni as’aluka bi-anna lakal-hamd, la ilaha illa Antal-Mannan, badi‘us-samawati wal-ard, ya Dhal-Jalali wal-Ikram, ya Hayyu ya Qayyum.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ချီးမွမ်းခြင်းအားလုံးသည် အရှင်နှင့်သာ သက်ဆိုင်ပါသည်။ အရှင်မှတစ်ပါး ကိုးကွယ်ရာမရှိပါ။ အလွန်ပေးကမ်းတော်မူသော၊ မိုးကောင်းကင်နှင့် မြေကြီးကို ဖန်ဆင်းတော်မူသော၊ ဂုဏ်တော်နှင့် ကြီးမြတ်မှုရှင်၊ အမြဲရှင်သန်တည်မြဲတော်မူသောအရှင်၊ အရှင့်ထံ တောင်းလျှောက်ပါ၏။',
  ),
];

const List<DuaEntry> rabbanaDuas = [
  DuaEntry(
    arabic: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيعُ الْعَلِيمُ',
    transliteration: 'Rabbana taqabbal minna innaka Antas-Samee’ul-Aleem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ထံမှ လက်ခံတော်မူပါ။ အမှန်စင်စစ် အရှင်သည် အလုံးစုံကြားသိတော်မူပြီး အလုံးစုံသိမြင်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَاجْعَلْنَا مُسْلِمَيْنِ لَكَ وَمِنْ ذُرِّيَّتِنَا أُمَّةً مُسْلِمَةً لَكَ وَأَرِنَا مَنَاسِكَنَا وَتُبْ عَلَيْنَا إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ',
    transliteration: 'Rabbana waj’alna muslimayni laka wa min dhurriyyatina ummatan muslimatan laka wa arina manasikana wa tub alayna innaka Antat-Tawwabur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှစ်ဦးကို အရှင့်အမိန့်နာခံသူများ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့၏ မျိုးဆက်များထဲမှလည်း အရှင့်အမိန့်နာခံသော လူမျိုးတစ်စု ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့၏ ဝတ်ပြုနည်းများကို ပြသတော်မူပြီး ကျွန်ုပ်တို့၏ နောင်တကို လက်ခံတော်မူပါ။ အရှင်သည် နောင်တလက်ခံတော်မူသော၊ အလွန်ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana atina fid-dunya hasanatan wa fil-akhirati hasanatan wa qina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဤလောက၌ ကောင်းကျိုးကိုလည်းကောင်း၊ နောင်တမလွန်ဘဝ၌ ကောင်းကျိုးကိုလည်းကောင်း ပေးသနားတော်မူပြီး ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا أَفْرِغْ عَلَيْنَا صَبْرًا وَثَبِّتْ أَقْدَامَنَا وَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ',
    transliteration: 'Rabbana afrigh alayna sabran wa thabbit aqdamana wansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အပေါ် သည်းခံနိုင်စွမ်းကို အပြည့်အဝ ပေးသနားတော်မူပါ။ ကျွန်ုပ်တို့၏ ခြေလှမ်းများကို မြဲမြံစေတော်မူပြီး မယုံကြည်သူတို့နှင့် ရင်ဆိုင်ရာတွင် ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تُؤَاخِذْنَا إِنْ نَسِينَا أَوْ أَخْطَأْنَا',
    transliteration: 'Rabbana la tu’akhidhna in nasina aw akhta’na.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ မေ့လျော့မိခြင်း သို့မဟုတ် မှားယွင်းမိခြင်းရှိပါက အပြစ်ယူတော်မမူပါနှင့်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهُ عَلَى الَّذِينَ مِنْ قَبْلِنَا',
    transliteration: 'Rabbana wa la tahmil alayna isran kama hamaltahu alal-ladhina min qablina.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အရင်လူများအပေါ် တင်ခဲ့သကဲ့သို့ လေးလံသောဝန်ကို ကျွန်ုပ်တို့အပေါ် မတင်တော်မူပါနှင့်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا أَنْتَ مَوْلَانَا فَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ',
    transliteration: 'Rabbana wa la tuhammilna ma la taqata lana bih, wa’fu anna waghfir lana warhamna, Anta mawlana fansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ မခံနိုင်သောဝန်ကို မတင်တော်မူပါနှင့်။ ကျွန်ုပ်တို့၏ အပြစ်များကို ပယ်ဖျက်၊ ခွင့်လွှတ်ပြီး ကရုဏာထားတော်မူပါ။ အရှင်သည် ကျွန်ုပ်တို့၏ အကာအကွယ်ပေးရှင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ',
    transliteration: 'Rabbana la tuzigh qulubana ba’da idh hadaytana wa hab lana min ladunka rahmah innaka Antal-Wahhab.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ လမ်းမှန်ပြသတော်မူပြီးနောက် ကျွန်ုပ်တို့၏ နှလုံးသားများကို လမ်းလွဲမသွားစေတော်မူပါနှင့်။ အရှင့်ထံတော်မှ ကရုဏာတော်ကို ပေးသနားတော်မူပါ။ အရှင်သည် အလွန်ပေးကမ်းတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّكَ جَامِعُ النَّاسِ لِيَوْمٍ لَا رَيْبَ فِيهِ إِنَّ اللَّهَ لَا يُخْلِفُ الْمِيعَادَ',
    transliteration: 'Rabbana innaka jami’un-nasi li-yawmin la rayba fih, innallaha la yukhliful-mi’ad.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သံသယမရှိသော နေ့တစ်နေ့တွင် လူသားအားလုံးကို အရှင် စုရုံးစေတော်မူမည် ဖြစ်ပါသည်။ အလ္လာဟ်အရှင်မြတ်သည် ကတိတော်ကို ဖောက်ဖျက်တော်မမူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّنَا آمَنَّا فَاغْفِرْ لَنَا ذُنُوبَنَا وَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana innana amanna faghfir lana dhunubana wa qina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့သည် ယုံကြည်ပါပြီ။ ထို့ကြောင့် ကျွန်ုပ်တို့၏ အပြစ်များကို ခွင့်လွှတ်တော်မူပြီး ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آمَنَّا بِمَا أَنْزَلْتَ وَاتَّبَعْنَا الرَّسُولَ فَاكْتُبْنَا مَعَ الشَّاهِدِينَ',
    transliteration: 'Rabbana amanna bima anzalta wattaba’nar-rasula faktubna ma’ash-shahideen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်ချမှတ်ပေးသနားတော်မူသော ကျမ်းတော်ကို ယုံကြည်ပြီး တမန်တော်ကိုလည်း လိုက်နာခဲ့ပါပြီ။ ထို့ကြောင့် သက်သေခံသူများအတွင်း ကျွန်ုပ်တို့ကို မှတ်တမ်းတင်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا اغْفِرْ لَنَا ذُنُوبَنَا وَإِسْرَافَنَا فِي أَمْرِنَا وَثَبِّتْ أَقْدَامَنَا وَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ',
    transliteration: 'Rabbanaghfir lana dhunubana wa israfana fi amrina wa thabbit aqdamana wansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အပြစ်များနှင့် လုပ်ရပ်များတွင် ကျူးလွန်မိသော လွန်ကဲမှုများကို ခွင့်လွှတ်တော်မူပါ။ ကျွန်ုပ်တို့၏ ခြေလှမ်းများကို မြဲမြံစေပြီး ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا مَا خَلَقْتَ هَذَا بَاطِلًا سُبْحَانَكَ فَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana ma khalaqta hadha batilan subhanaka faqina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဤအရာများကို အချည်းနှီး ဖန်ဆင်းတော်မူခဲ့ခြင်း မဟုတ်ပါ။ အရှင်သည် အပြစ်ကင်းစင်တော်မူပါသည်။ ထို့ကြောင့် ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّكَ مَنْ تُدْخِلِ النَّارَ فَقَدْ أَخْزَيْتَهُ وَمَا لِلظَّالِمِينَ مِنْ أَنْصَارٍ',
    transliteration: 'Rabbana innaka man tudkhilin-nara faqad akhzaytahu wa ma liz-zalimina min ansar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်က ငရဲမီးထဲသို့ ဝင်စေတော်မူသူသည် အမှန်ပင် အရှက်ရသူ ဖြစ်သွားပါပြီ။ မတရားပြုသူများအတွက် ကူညီမည့်သူ မရှိပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّنَا سَمِعْنَا مُنَادِيًا يُنَادِي لِلْإِيمَانِ أَنْ آمِنُوا بِرَبِّكُمْ فَآمَنَّا',
    transliteration: 'Rabbana innana sami’na munadiyan yunadi lil-imani an aminu bi-rabbikum fa-amanna.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ “သင်တို့၏အရှင်ကို ယုံကြည်ကြလော့” ဟု ယုံကြည်ခြင်းသို့ ဖိတ်ခေါ်သူ၏ အသံကို ကြားခဲ့ရပြီး ကျွန်ုပ်တို့လည်း ယုံကြည်ခဲ့ပါပြီ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا فَاغْفِرْ لَنَا ذُنُوبَنَا وَكَفِّرْ عَنَّا سَيِّئَاتِنَا وَتَوَفَّنَا مَعَ الْأَبْرَارِ',
    transliteration: 'Rabbana faghfir lana dhunubana wa kaffir anna sayyi’atina wa tawaffana ma’al-abrar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အပြစ်များကို ခွင့်လွှတ်ပြီး မကောင်းမှုများကို ပယ်ဖျက်တော်မူပါ။ ဖြောင့်မတ်သူများနှင့်အတူ ကွယ်လွန်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَآتِنَا مَا وَعَدْتَنَا عَلَى رُسُلِكَ وَلَا تُخْزِنَا يَوْمَ الْقِيَامَةِ إِنَّكَ لَا تُخْلِفُ الْمِيعَادَ',
    transliteration: 'Rabbana wa atina ma wa’adtana ala rusulika wa la tukhzina yawmal-qiyamah innaka la tukhliful-mi’ad.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်၏ တမန်တော်များမှတစ်ဆင့် ကတိပြုထားတော်မူသော အရာများကို ပေးသနားတော်မူပါ။ ရှင်ပြန်ထမြောက်ရာနေ့တွင် ကျွန်ုပ်တို့ကို အရှက်မရစေတော်မူပါနှင့်။ အရှင်သည် ကတိတော်ကို မဖောက်ဖျက်ပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آمَنَّا فَاكْتُبْنَا مَعَ الشَّاهِدِينَ',
    transliteration: 'Rabbana amanna faktubna ma’ash-shahideen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ယုံကြည်ပါပြီ။ ထို့ကြောင့် သက်သေခံသူများအတွင်း ကျွန်ုပ်တို့ကို မှတ်တမ်းတင်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ رَبَّنَا أَنْزِلْ عَلَيْنَا مَائِدَةً مِنَ السَّمَاءِ تَكُونُ لَنَا عِيدًا لِأَوَّلِنَا وَآخِرِنَا وَآيَةً مِنْكَ وَارْزُقْنَا وَأَنْتَ خَيْرُ الرَّازِقِينَ',
    transliteration: 'Allahumma Rabbana anzil alayna ma’idatam minas-sama’i takunu lana eidal-li-awwalina wa akhirina wa ayatam-minka warzuqna wa Anta khayrur-raziqeen.',
    meaning: 'အို အလ္လာဟ်၊ ကျွန်ုပ်တို့၏အရှင်၊ ကောင်းကင်မှ စားပွဲတော်တစ်ခုကို ချပေးသနားတော်မူပါ။ ၎င်းသည် ကျွန်ုပ်တို့၏ ရှေ့လူနောက်လူတို့အတွက် ပွဲနေ့နှင့် အရှင့်ထံတော်မှ နိမိတ်လက္ခဏာ ဖြစ်ပါစေ။ ကျွန်ုပ်တို့အား ရိက္ခာပေးသနားတော်မူပါ။ အရှင်သည် အကောင်းဆုံး ရိက္ခာပေးသနားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
    transliteration: 'Rabbana zalamna anfusina wa il-lam taghfir lana wa tarhamna lanakunanna minal-khasireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့သည် မိမိကိုယ်ကို မတရားပြုမိခဲ့ပါသည်။ အရှင်က ခွင့်မလွှတ်၊ ကရုဏာမထားတော်မူပါက ကျွန်ုပ်တို့သည် အရှုံးသမားများ ဖြစ်သွားပါမည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا مَعَ الْقَوْمِ الظَّالِمِينَ',
    transliteration: 'Rabbana la taj’alna ma’al-qawmiz-zalimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မတရားပြုသူများနှင့်အတူ ကျွန်ုပ်တို့ကို မဖြစ်စေတော်မူပါနှင့်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا افْتَحْ بَيْنَنَا وَبَيْنَ قَوْمِنَا بِالْحَقِّ وَأَنْتَ خَيْرُ الْفَاتِحِينَ',
    transliteration: 'Rabban-ftah baynana wa bayna qawmina bil-haqqi wa Anta khayrul-fatiheen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှင့် ကျွန်ုပ်တို့၏လူမျိုးအကြား အမှန်တရားနှင့်အညီ ဆုံးဖြတ်တော်မူပါ။ အရှင်သည် အကောင်းဆုံး ဆုံးဖြတ်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا أَفْرِغْ عَلَيْنَا صَبْرًا وَتَوَفَّنَا مُسْلِمِينَ',
    transliteration: 'Rabbana afrigh alayna sabran wa tawaffana muslimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အပေါ် သည်းခံနိုင်စွမ်းကို ပေးသနားတော်မူပြီး အရှင့်အမိန့်နာခံသူများအဖြစ် ကွယ်လွန်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِلْقَوْمِ الظَّالِمِينَ وَنَجِّنَا بِرَحْمَتِكَ مِنَ الْقَوْمِ الْكَافِرِينَ',
    transliteration: 'Rabbana la taj’alna fitnatal lil-qawmiz-zalimeen wa najjina bi-rahmatika minal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မတရားပြုသူတို့အတွက် ကျွန်ုပ်တို့ကို စမ်းသပ်မှုတစ်ခု မဖြစ်စေတော်မူပါနှင့်။ အရှင်၏ ကရုဏာတော်ဖြင့် မယုံကြည်သူတို့ထံမှ ကျွန်ုပ်တို့ကို ကယ်တင်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّكَ تَعْلَمُ مَا نُخْفِي وَمَا نُعْلِنُ وَمَا يَخْفَى عَلَى اللَّهِ مِنْ شَيْءٍ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ',
    transliteration: 'Rabbana innaka ta’lamu ma nukhfi wa ma nu’lin wa ma yakhfa alallahi min shay’in fil-ardi wa la fis-sama’.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ဖုံးကွယ်ထားသည်နှင့် ဖော်ပြထားသည်တို့ကို အရှင်သိတော်မူပါသည်။ မြေကြီး၌ဖြစ်စေ၊ ကောင်းကင်၌ဖြစ်စေ မည်သည့်အရာမျှ အလ္လာဟ်အရှင်မြတ်ထံမှ မဖုံးကွယ်နိုင်ပါ။',
  ),
  DuaEntry(
    arabic: 'رَبِّ اجْعَلْنِي مُقِيمَ الصَّلَاةِ وَمِنْ ذُرِّيَّتِي رَبَّنَا وَتَقَبَّلْ دُعَاءِ',
    transliteration: 'Rabbi-j’alni muqimas-salati wa min dhurriyyati Rabbana wa taqabbal du’a’.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ကို ဆွလာသ်ကို စောင့်ထိန်းသူ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်၏ မျိုးဆက်များထဲမှလည်း ထိုသို့ဖြစ်စေတော်မူပါ။ အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်၏ ဆုတောင်းချက်ကို လက်ခံတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا اغْفِرْ لِي وَلِوَالِدَيَّ وَلِلْمُؤْمِنِينَ يَوْمَ يَقُومُ الْحِسَابُ',
    transliteration: 'Rabbanaghfir li wa liwalidayya wa lil-mu’mineena yawma yaqumul-hisab.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ စာရင်းစစ်ဆေးမည့်နေ့တွင် ကျွန်ုပ်ကိုလည်းကောင်း၊ ကျွန်ုပ်၏ မိဘနှစ်ပါးကိုလည်းကောင်း၊ ယုံကြည်သူအားလုံးကိုလည်းကောင်း ခွင့်လွှတ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آتِنَا مِنْ لَدُنْكَ رَحْمَةً وَهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا',
    transliteration: 'Rabbana atina mil-ladunka rahmatan wa hayyi’ lana min amrina rashada.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင့်ထံတော်မှ ကရုဏာတော်ကို ပေးသနားတော်မူပြီး ကျွန်ုပ်တို့၏ ကိစ္စရပ်များတွင် မှန်ကန်သောလမ်းညွှန်မှုကို စီစဉ်ပေးတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّنَا نَخَافُ أَنْ يَفْرُطَ عَلَيْنَا أَوْ أَنْ يَطْغَى',
    transliteration: 'Rabbana innana nakhafu an yafruta alayna aw an yatgha.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သူသည် ကျွန်ုပ်တို့အပေါ် အလျင်အမြန် ပြစ်ဒဏ်ပေးမည် သို့မဟုတ် အလွန်အကျွံ မတရားပြုမည်ကို ကျွန်ုပ်တို့ စိုးရိမ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آمَنَّا فَاغْفِرْ لَنَا وَارْحَمْنَا وَأَنْتَ خَيْرُ الرَّاحِمِينَ',
    transliteration: 'Rabbana amanna faghfir lana warhamna wa Anta khayrur-rahimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ယုံကြည်ပါပြီ။ ကျွန်ုပ်တို့ကို ခွင့်လွှတ်ပြီး ကရုဏာထားတော်မူပါ။ အရှင်သည် ကရုဏာထားတော်မူသူများအနက် အကောင်းဆုံးအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا اصْرِفْ عَنَّا عَذَابَ جَهَنَّمَ إِنَّ عَذَابَهَا كَانَ غَرَامًا إِنَّهَا سَاءَتْ مُسْتَقَرًّا وَمُقَامًا',
    transliteration: 'Rabbanas-rif anna adhaba Jahannama inna adh abakana gharama; innaha sa’at mustaqarran wa muqama.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဂျဟန္နမ်၏ ပြစ်ဒဏ်ကို ကျွန်ုပ်တို့ထံမှ ဖယ်ရှားတော်မူပါ။ ၎င်း၏ပြစ်ဒဏ်သည် အမြဲတည်မြဲသော ဝန်ထုပ်ဝန်ပိုး ဖြစ်ပါသည်။ အမှန်ပင် ၎င်းသည် နေထိုင်ရာအဖြစ်လည်းကောင်း၊ တည်းခိုရာအဖြစ်လည်းကောင်း အဆိုးဆုံး ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِينَ إِمَامًا',
    transliteration: 'Rabbana hab lana min azwajina wa dhurriyyatina qurrata a’yunin waj’alna lil-muttaqeena imama.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အိမ်ထောင်ဖက်များနှင့် သားသမီးများကို မျက်စိအေးချမ်းဝမ်းမြောက်စရာ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့ကိုလည်း သတိတရားရှိသူများအတွက် စံနမူနာကောင်း ဖြစ်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَغَفُورٌ شَكُورٌ',
    transliteration: 'Rabbana la-Ghafurun Shakur.',
    meaning: 'ကျွန်ုပ်တို့၏အရှင်သည် အလွန်ခွင့်လွှတ်တော်မူပြီး ကျေးဇူးတုံ့ပြန်မှုကို လက်ခံတော်မူသောအရှင် ဖြစ်ပါသည်။ (ဤအချက်သည် ဆုတောင်းတောင်းဆိုချက်မဟုတ်ဘဲ အရှင်မြတ်၏ ဂုဏ်တော်ကို ဖော်ပြခြင်းဖြစ်ပါသည်။)',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَسِعْتَ كُلَّ شَيْءٍ رَحْمَةً وَعِلْمًا فَاغْفِرْ لِلَّذِينَ تَابُوا وَاتَّبَعُوا سَبِيلَكَ وَقِهِمْ عَذَابَ الْجَحِيمِ',
    transliteration: 'Rabbana wasi’ta kulla shay’in rahmatan wa ilman faghfir lilladhina tabu wattaba’u sabilaka waqihim adh abal-Jaheem, wa man taqis-sayyi’ati yawma’idhin faqad rahimtahu wa dhalika huwal-fawzul-azeem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်၏ ကရုဏာတော်နှင့် အသိပညာတော်သည် အရာခပ်သိမ်းကို လွှမ်းခြုံထားပါသည်။ ထို့ကြောင့် နောင်တရပြီး အရှင်၏လမ်းကို လိုက်နာသူများကို ခွင့်လွှတ်တော်မူပြီး ငရဲပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا وَأَدْخِلْهُمْ جَنَّاتِ عَدْنٍ الَّتِي وَعَدْتَهُمْ وَمَنْ صَلَحَ مِنْ آبَائِهِمْ وَأَزْوَاجِهِمْ وَذُرِّيَّاتِهِمْ إِنَّكَ أَنْتَ الْعَزِيزُ الْحَكِيمُ وَقِهِمُ السَّيِّئَاتِ وَمَنْ تَقِ السَّيِّئَاتِ يَوْمَئِذٍ فَقَدْ رَحِمْتَهُ وَذَٰلِكَ هُوَ الْفَوْزُ الْعَظِيمُ',
    transliteration: 'Rabbana wa adkhilhum Jannati Adninillati wa’adtahum wa man salaha min aba’ihim wa azwajihim wa dhurriyyatihim innaka Antal-Azizul-Hakeem, waqihimus-sayyi’at.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သူတို့နှင့်အတူ ဖြောင့်မတ်သူများဖြစ်သော သူတို့၏ မိဘများ၊ အိမ်ထောင်ဖက်များ၊ သားသမီးများကိုလည်း အရှင်က ကတိပြုထားသော အဒ်န်ဥယျာဉ်များသို့ ပို့ဆောင်တော်မူပါ။ အရှင်သည် အလွန်တန်ခိုးကြီးပြီး ဉာဏ်ပညာနှင့် ပြည့်စုံတော်မူသောအရှင် ဖြစ်ပါသည်။ မကောင်းမှု၏ အကျိုးဆက်များမှလည်း ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا اغْفِرْ لَنَا وَلِإِخْوَانِنَا الَّذِينَ سَبَقُونَا بِالْإِيمَانِ وَلَا تَجْعَلْ فِي قُلُوبِنَا غِلًّا لِلَّذِينَ آمَنُوا رَبَّنَا إِنَّكَ رَءُوفٌ رَحِيمٌ',
    transliteration: 'Rabbana-ghfir lana wa li-ikhwaninalladhina sabaquna bil-imani wa la taj’al fi qulubina ghillal-lilladhina amanu; Rabbana innaka Ra’ufur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှင့် ကျွန်ုပ်တို့မတိုင်မီ ယုံကြည်ခဲ့ကြသော ညီအစ်ကိုမောင်နှမများကို ခွင့်လွှတ်တော်မူပါ။ ယုံကြည်သူများအပေါ် ကျွန်ုပ်တို့၏ နှလုံးသားထဲတွင် မုန်းတီးမှု မထားမိစေတော်မူပါနှင့်။ အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်သည် အလွန်ကြင်နာတော်မူပြီး ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا إِنَّكَ رَءُوفٌ رَحِيمٌ',
    transliteration: 'Rabbana innaka Ra’ufur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အမှန်စင်စစ် အရှင်သည် အလွန်ကြင်နာတော်မူပြီး ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا عَلَيْكَ تَوَكَّلْنَا وَإِلَيْكَ أَنَبْنَا وَإِلَيْكَ الْمَصِيرُ',
    transliteration: 'Rabbana alayka tawakkalna wa ilayka anabna wa ilaykal-maseer.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်တစ်ပါးတည်းအပေါ် ကျွန်ုပ်တို့ ယုံကြည်အားကိုးပါသည်။ အရှင့်ထံသို့သာ ပြန်လှည့်လာကြပြီး နောက်ဆုံးပြန်ရမည့်နေရာသည်လည်း အရှင်ထံတော်ပင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِلَّذِينَ كَفَرُوا وَاغْفِرْ لَنَا رَبَّنَا إِنَّكَ أَنْتَ الْعَزِيزُ الْحَكِيمُ',
    transliteration: 'Rabbana la taj’alna fitnatal-lilladhina kafaru waghfir lana; Rabbana innaka Antal-Azizul-Hakeem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မယုံကြည်သူများအတွက် ကျွန်ုပ်တို့ကို စမ်းသပ်မှုတစ်ခု မဖြစ်စေတော်မူပါနှင့်။ ကျွန်ုပ်တို့ကို ခွင့်လွှတ်တော်မူပါ။ အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်သည် အလွန်တန်ခိုးကြီးပြီး ဉာဏ်ပညာနှင့် ပြည့်စုံတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا أَتْمِمْ لَنَا نُورَنَا وَاغْفِرْ لَنَا إِنَّكَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
    transliteration: 'Rabbana atmim lana nurana waghfir lana innaka ala kulli shay’in qadeer.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အလင်းရောင်ကို ပြည့်စုံစေတော်မူပြီး ကျွန်ုပ်တို့ကို ခွင့်လွှတ်တော်မူပါ။ အမှန်စင်စစ် အရှင်သည် အရာခပ်သိမ်းကို စွမ်းဆောင်နိုင်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
];

class MentorApp extends StatelessWidget {
  const MentorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MENTOR',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        colorScheme: ColorScheme.fromSeed(seedColor: emerald),
      ),
      home: const MentorHome(),
    );
  }
}

class MentorHome extends StatefulWidget {
  const MentorHome({super.key});

  @override
  State<MentorHome> createState() => _MentorHomeState();
}

class _MentorHomeState extends State<MentorHome> {
  Position? position;
  PrayerTimes? prayerTimes;
  String city = 'Location not selected';
  String error = '';
  bool loading = false;
  int selectedIndex = 0;
  int duaSection = -1;
  Timer? timer;
  DateTime now = DateTime.now();

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => now = DateTime.now());
      }
    });
    getLocation();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> getLocation() async {
    setState(() {
      loading = true;
      error = '';
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Please enable GPS on your phone.');
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission was not granted.');
      }

      final result = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 30),
        ),
      );

      final coordinates = Coordinates(result.latitude, result.longitude);
      final params = CalculationMethod.karachi.getParameters()
        ..madhab = Madhab.hanafi;

      final times = PrayerTimes.today(coordinates, params);

      var cityName = 'Current Location';
      try {
        final geocoding = Geocoding();
        final places = await geocoding.placemarkFromCoordinates(
          result.latitude,
          result.longitude,
        );

        if (places.isNotEmpty) {
          final place = places.first;
          cityName = place.locality ??
              place.subAdministrativeArea ??
              place.administrativeArea ??
              'Current Location';
        }
      } catch (_) {
        // Prayer times can still be shown if reverse geocoding is unavailable.
      }

      if (!mounted) return;
      setState(() {
        position = result;
        prayerTimes = times;
        city = cityName;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  String formatTime(DateTime time) => DateFormat('hh:mm a').format(time);

  List<MapEntry<String, DateTime>> get prayerList {
    if (prayerTimes == null) return [];
    return [
      MapEntry('Fajr', prayerTimes!.fajr),
      MapEntry('Sunrise', prayerTimes!.sunrise),
      MapEntry('Dhuhr', prayerTimes!.dhuhr),
      MapEntry('Asr', prayerTimes!.asr),
      MapEntry('Maghrib', prayerTimes!.maghrib),
      MapEntry('Isha', prayerTimes!.isha),
    ];
  }

  MapEntry<String, DateTime>? get nextPrayer {
    for (final prayer in prayerList) {
      if (prayer.key == 'Sunrise') continue;
      if (prayer.value.isAfter(now)) return prayer;
    }
    return null;
  }

  String get countdown {
    final next = nextPrayer;
    if (next == null) return 'Tomorrow';

    final difference = next.value.difference(now);
    final hours = difference.inHours;
    final minutes = difference.inMinutes % 60;
    final seconds = difference.inSeconds % 60;

    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: selectedIndex,
          children: [
            homePage(),
            qiblaPage(),
            duaPage(),
            placeholder('Daily Tasks', Icons.task_alt),
            placeholder('More Features', Icons.grid_view),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFE5EFEA),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            label: 'Qibla',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: 'Dua',
          ),
          NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget homePage() {
    return RefreshIndicator(
      onRefresh: getLocation,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: emerald,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.nightlight_round,
                    color: gold,
                    size: 29,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MENTOR',
                        style: TextStyle(
                          color: emerald,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                        ),
                      ),
                      Text(
                        'YOUR TIME. YOUR DIRECTION.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 9,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: getLocation,
                  icon: const Icon(Icons.refresh, color: emerald),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'Welcome',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: Color(0xFF26352E),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              DateFormat('EEEE, dd MMMM yyyy').format(now),
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 22),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [emerald, Color(0xFF087F5B)],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: gold,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          city,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (loading)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: gold,
                            strokeWidth: 2,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Next Prayer',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    nextPrayer?.key ?? 'Fajr',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 27,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    nextPrayer == null
                        ? 'Next prayer is tomorrow'
                        : 'At ${formatTime(nextPrayer!.value)}',
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TIME REMAINING',
                          style: TextStyle(
                            color: gold,
                            fontSize: 10,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          countdown,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            sehriCard(),
            const SizedBox(height: 25),
            const Text(
              'Daily Prayers',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: emerald,
              ),
            ),
            const SizedBox(height: 12),
            if (loading && prayerTimes == null)
              const Center(child: CircularProgressIndicator())
            else if (error.isNotEmpty && prayerTimes == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.location_off,
                      color: emerald,
                      size: 35,
                    ),
                    const SizedBox(height: 10),
                    Text(error, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: getLocation,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: prayerList.map((prayer) {
                    return ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFEAF2ED),
                        child: Icon(
                          Icons.access_time,
                          color: emerald,
                        ),
                      ),
                      title: Text(
                        prayer.key,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Text(
                        formatTime(prayer.value),
                        style: const TextStyle(
                          color: emerald,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            const SizedBox(height: 25),
            const Text(
              'Explore MENTOR',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: emerald,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                featureCard('Qibla', Icons.explore, 1),
                const SizedBox(width: 12),
                featureCard('Dua', Icons.menu_book, 2),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                featureCard('Daily Tasks', Icons.task_alt, 3),
                const SizedBox(width: 12),
                featureCard('More', Icons.grid_view, 4),
              ],
            ),
            const SizedBox(height: 25),
            if (error.isNotEmpty)
              Text(
                error,
                style: const TextStyle(color: Colors.red),
              ),
            const Center(
              child: Text(
                'MENTOR • YOUR TIME. YOUR DIRECTION.',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 10,
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  DateTime? get sehriEndTime {
    if (prayerTimes == null) return null;
    return prayerTimes!.fajr.subtract(const Duration(minutes: 10));
  }

  Widget sehriCard() {
    final endTime = sehriEndTime;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9E8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: gold.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.nightlight_round, color: emerald, size: 27),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sehri End Time',
                  style: TextStyle(
                    color: emerald,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  '10 minutes before Fajr',
                  style: TextStyle(color: Colors.black54, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            endTime == null ? '--:--' : formatTime(endTime),
            style: const TextStyle(
              color: emerald,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  double? get qiblaBearing {
    if (position == null) return null;
    const kaabaLatitude = 21.4225;
    const kaabaLongitude = 39.8262;
    final lat1 = position!.latitude * math.pi / 180;
    final lon1 = position!.longitude * math.pi / 180;
    const lat2 = kaabaLatitude * math.pi / 180;
    const lon2 = kaabaLongitude * math.pi / 180;
    final deltaLon = lon2 - lon1;
    final y = math.sin(deltaLon) * math.cos(lat2);
    final x = math.cos(lat1) * math.sin(lat2) -
        math.sin(lat1) * math.cos(lat2) * math.cos(deltaLon);
    final bearing = math.atan2(y, x) * 180 / math.pi;
    return (bearing + 360) % 360;
  }

  Widget qiblaPage() {
    final bearing = qiblaBearing;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Qibla Compass',
              style: TextStyle(
                color: emerald,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(city, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 28),
            if (loading && position == null)
              const CircularProgressIndicator(color: emerald)
            else if (bearing == null)
              Column(
                children: [
                  const Icon(Icons.location_off, color: gold, size: 60),
                  const SizedBox(height: 12),
                  const Text(
                    'Location is needed to find the Qibla direction.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: getLocation,
                    icon: const Icon(Icons.my_location),
                    label: const Text('Get Location'),
                  ),
                ],
              )
            else
              StreamBuilder<CompassEvent>(
                stream: FlutterCompass.events,
                builder: (context, snapshot) {
                  final heading = snapshot.data?.heading;
                  if (heading == null) {
                    return Column(
                      children: [
                        Container(
                          width: 230,
                          height: 230,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: gold, width: 3),
                          ),
                          child: const Icon(Icons.explore, color: emerald, size: 100),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Compass sensor is unavailable on this device.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.black54),
                        ),
                      ],
                    );
                  }
                  final relativeAngle = (bearing - heading) * math.pi / 180;
                  return Column(
                    children: [
                      SizedBox(
                        width: 250,
                        height: 250,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                                border: Border.all(color: gold, width: 3),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x18000000),
                                    blurRadius: 18,
                                    offset: Offset(0, 7),
                                  ),
                                ],
                              ),
                            ),
                            const Positioned(
                              top: 13,
                              child: Text(
                                'N',
                                style: TextStyle(
                                  color: emerald,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Transform.rotate(
                              angle: relativeAngle,
                              child: const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.navigation, color: emerald, size: 82),
                                  SizedBox(height: 3),
                                  Text(
                                    'QIBLA',
                                    style: TextStyle(
                                      color: emerald,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Positioned(
                              bottom: 13,
                              child: Icon(Icons.circle, color: gold, size: 10),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        '${bearing.toStringAsFixed(1)}° from North',
                        style: const TextStyle(
                          color: emerald,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Phone heading: ${heading.toStringAsFixed(0)}°',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 24),
            const Text(
              'Keep your phone flat and away from magnetic objects for a better compass reading.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: getLocation,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh Location'),
            ),
          ],
        ),
      ),
    );
  }

  Widget duaPage() {
    if (duaSection == -1) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            const Text(
              'Dua',
              style: TextStyle(color: emerald, fontSize: 27, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'နေ့စဉ်ဖတ်ရွတ်နိုင်သော ဒုအာများ',
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 24),
            _duaCategoryCard(
              title: 'Masnoon Dua',
              subtitle: 'တမန်တော်မြတ် ﷺ ထံမှ ဆင့်ပြန်လာသော ဒုအာများ',
              icon: Icons.auto_stories_outlined,
              onTap: () => setState(() => duaSection = 0),
            ),
            const SizedBox(height: 16),
            _duaCategoryCard(
              title: 'Rabbana Dua',
              subtitle: 'ကုရ်အာန်ကျမ်းမြတ်ထဲမှ Rabbana ဒုအာများ',
              icon: Icons.menu_book_outlined,
              onTap: () => setState(() => duaSection = 1),
            ),
            const SizedBox(height: 16),
            _duaCategoryCard(
              title: 'Hadith Dua',
              subtitle: 'သင်ပေးထားသော ဟဒီးစ်ဒုအာ စာအုပ်မှ ဒုအာများ',
              icon: Icons.library_books_outlined,
              onTap: () => setState(() => duaSection = 2),
            ),
          ],
        ),
      );
    }

    final sectionTitle = duaSection == 0
        ? 'Masnoon Dua'
        : duaSection == 1
            ? 'Rabbana Dua'
            : 'Hadith Dua';
    final entries = duaSection == 0
        ? masnoonDuas
        : duaSection == 1
            ? rabbanaDuas
            : hadithDuas;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => duaSection = -1),
                icon: const Icon(Icons.arrow_back, color: emerald),
              ),
              Expanded(
                child: Text(
                  sectionTitle,
                  style: const TextStyle(color: emerald, fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, index) => _duaEntryCard(entries[index], index + 1),
          ),
        ),
      ],
    );
  }

  Widget _duaCategoryCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5ECE7)),
        ),
        child: Row(
          children: [
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(color: const Color(0xFFEAF2ED), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: emerald, size: 29),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: emerald, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(subtitle, style: const TextStyle(color: Colors.black54, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: gold),
          ],
        ),
      ),
    );
  }

  Widget _duaEntryCard(DuaEntry dua, int number) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EEE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Dua $number', style: const TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Directionality(
            textDirection: ui.TextDirection.rtl,
            child: Text(
              dua.arabic,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 25, height: 2.0, color: Color(0xFF183C30), fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 18),
          const Text('အသံထွက်', style: TextStyle(color: emerald, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(dua.transliteration, style: const TextStyle(fontSize: 14, height: 1.6, color: Colors.black87)),
          const SizedBox(height: 14),
          const Text('မြန်မာအဓိပ္ပာယ်', style: TextStyle(color: emerald, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          Text(dua.meaning, style: const TextStyle(fontSize: 14, height: 1.8, color: Colors.black87)),
        ],
      ),
    );
  }

  Widget featureCard(String title, IconData icon, int index) {
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedIndex = index),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Icon(icon, color: emerald, size: 30),
              const SizedBox(height: 9),
              Text(
                title,
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget placeholder(String title, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: gold, size: 65),
          const SizedBox(height: 15),
          Text(
            title,
            style: const TextStyle(
              color: emerald,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Coming soon',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
