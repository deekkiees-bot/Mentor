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
    transliteration: 'Rabbana taqabbal minna innaka antas-sami’ul-’alim.',
    meaning: 'အို ကျွန်ုပ်တို့၏ အရှင်၊ ကျွန်ုပ်တို့ထံမှ လက်ခံတော်မူပါ။ ဧကန်အမှန် အရှင်သည် အလုံးစုံကြားတော်မူသော၊ အလုံးစုံသိတော်မူသောအရှင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana atina fid-dunya hasanatan wa fil-akhirati hasanatan wa qina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏ အရှင်၊ ဤလောက၌လည်း ကောင်းကျိုးကို ပေးသနားတော်မူပါ။ နောင်တမလွန်ဘဝ၌လည်း ကောင်းကျိုးကို ပေးသနားတော်မူပါ။ ငရဲမီး၏ ပြစ်ဒဏ်မှလည်း ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ',
    transliteration: 'Rabbana la tuzigh qulubana ba’da idh hadaytana wa hab lana min ladunka rahmah innaka antal-wahhab.',
    meaning: 'အို ကျွန်ုပ်တို့၏ အရှင်၊ ကျွန်ုပ်တို့အား လမ်းမှန်ပြသတော်မူပြီးနောက် ကျွန်ုပ်တို့၏ နှလုံးသားများကို လမ်းလွဲစေတော်မမူပါနှင့်။ အရှင့်ထံတော်မှ ကရုဏာတော်ကို ပေးသနားတော်မူပါ။ ဧကန်အမှန် အရှင်သည် အလွန်ပေးကမ်းတော်မူသောအရှင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُونَنَّ مِنَ الْخَاسِرِينَ',
    transliteration: 'Rabbana zalamna anfusana wa il-lam taghfir lana wa tarhamna lanakunanna minal-khasirin.',
    meaning: 'အို ကျွန်ုပ်တို့၏ အရှင်၊ ကျွန်ုပ်တို့သည် မိမိကိုယ်ကို မတရားပြုမိခဲ့ပါသည်။ အရှင်သည် ကျွန်ုပ်တို့အား ခွင့်လွှတ်တော်မမူ၊ ကရုဏာထားတော်မမူပါက ကျွန်ုပ်တို့သည် အရှုံးသမားများထဲမှ ဖြစ်သွားပါမည်။',
  ),
  DuaEntry(
    arabic: 'رَبَّنَا لَا تُؤَاخِذْنَا إِنْ نَسِينَا أَوْ أَخْطَأْنَا رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهُ عَلَى الَّذِينَ مِنْ قَبْلِنَا رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا أَنْتَ مَوْلَانَا فَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ',
    transliteration: 'Rabbana la tu’akhidhna in nasina aw akhta’na. Rabbana wa la tahmil alayna isran kama hamaltahu alal-ladhina min qablina. Rabbana wa la tuhammilna ma la taqata lana bih. Wa’fu anna waghfir lana warhamna. Anta mawlana fansurna alal-qawmil-kafirin.',
    meaning: 'အို ကျွန်ုပ်တို့၏ အရှင်၊ မေ့လျော့မိခြင်း သို့မဟုတ် မှားယွင်းမိခြင်းအတွက် ကျွန်ုပ်တို့အား အပြစ်မယူတော်မူပါနှင့်။ ကျွန်ုပ်တို့၏ အရှင်၊ ကျွန်ုပ်တို့အရင်လူများအပေါ် တင်ခဲ့သကဲ့သို့ လေးလံသောတာဝန်ကို ကျွန်ုပ်တို့အပေါ် မတင်တော်မူပါနှင့်။ ကျွန်ုပ်တို့ မခံနိုင်သောဝန်ကိုလည်း မတင်တော်မူပါနှင့်။ ကျွန်ုပ်တို့၏ အပြစ်များကို ပယ်ဖျက်၊ ခွင့်လွှတ်ပြီး ကရုဏာထားတော်မူပါ။ အရှင်သည် ကျွန်ုပ်တို့၏ အကာအကွယ်ပေးရှင် ဖြစ်တော်မူပါသည်။ မယုံကြည်သူတို့အပေါ် ကျွန်ုပ်တို့အား ကူညီတော်မူပါ။',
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
