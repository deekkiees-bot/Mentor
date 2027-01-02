import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:pdfx/pdfx.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:just_audio/just_audio.dart';
import 'package:archive/archive.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

final FlutterLocalNotificationsPlugin mentorNotifications =
    FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications before starting the app.
  await _initializeMentorNotifications();

  runApp(const MentorApp());
}

Future<void> _initializeMentorNotifications() async {
  try {
    tz_data.initializeTimeZones();

    // MENTOR's initial launch region is Myanmar. Prayer calculations remain
    // based on the device's current GPS coordinates.
    tz.setLocalLocation(tz.getLocation('Asia/Yangon'));

    const androidInit = AndroidInitializationSettings('ic_notification');
    const initSettings = InitializationSettings(android: androidInit);
    await mentorNotifications.initialize(initSettings);
  } catch (error, stackTrace) {
    debugPrint('MENTOR notification initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

const Color emerald = Color(0xFF3C644C);
const Color gold = Color(0xFFB59A55);
const Color mentorCream = Color(0xFFF4F1E2);

bool _isArabicCombiningMark(int rune) {
  return (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06ED) ||
      (rune >= 0x08D3 && rune <= 0x08FF);
}

bool _joinsNextArabicLetter(int rune) {
  const rightJoining = {
    0x0622, 0x0623, 0x0624, 0x0625, 0x0627, 0x0629,
    0x062F, 0x0630, 0x0631, 0x0632, 0x0648, 0x0649,
    0x0671, 0x0672, 0x0673, 0x0675, 0x0676, 0x0677,
    0x0688, 0x0689, 0x068A, 0x068B, 0x068C, 0x068D,
    0x068E, 0x068F, 0x0690, 0x0691, 0x0692, 0x0693,
    0x0694, 0x0695, 0x0696, 0x0697, 0x0698, 0x0699,
    0x06C0, 0x06C3, 0x06C4, 0x06C5, 0x06C6, 0x06C7,
    0x06C8, 0x06C9, 0x06CA, 0x06CB, 0x06CD, 0x06CF,
    0x06D2, 0x06D3,
  };

  return rune >= 0x0620 &&
      rune <= 0x064A &&
      rune != 0x0621 &&
      !rightJoining.contains(rune);
}

String _applyRawLamAlifOnly(String value) {
  final runes = value.runes.toList();
  final output = <int>[];

  const ligatures = {
    0x0622: (0xFEF5, 0xFEF6),
    0x0623: (0xFEF7, 0xFEF8),
    0x0625: (0xFEF9, 0xFEFA),
    0x0627: (0xFEFB, 0xFEFC),
  };

  var i = 0;
  while (i < runes.length) {
    if (runes[i] != 0x0644) {
      output.add(runes[i]);
      i++;
      continue;
    }

    final marksAfterLam = <int>[];
    var j = i + 1;

    while (j < runes.length && _isArabicCombiningMark(runes[j])) {
      marksAfterLam.add(runes[j]);
      j++;
    }

    if (j >= runes.length || !ligatures.containsKey(runes[j])) {
      output.add(runes[i]);
      output.addAll(marksAfterLam);
      i = j;
      continue;
    }

    final alif = runes[j];
    final marksAfterAlif = <int>[];
    var k = j + 1;

    while (k < runes.length && _isArabicCombiningMark(runes[k])) {
      marksAfterAlif.add(runes[k]);
      k++;
    }

    var previous = -1;
    for (var n = output.length - 1; n >= 0; n--) {
      if (!_isArabicCombiningMark(output[n])) {
        previous = output[n];
        break;
      }
    }

    final isFinal = _joinsNextArabicLetter(previous);
    final forms = ligatures[alif]!;

    output.add(isFinal ? forms.$2 : forms.$1);
    output.addAll(marksAfterLam);
    output.addAll(marksAfterAlif);
    i = k;
  }

  return String.fromCharCodes(output);
}

String _applyLamAlifPresentation(String value) {
  final runes = value.runes.toList();
  final output = <int>[];

  const ligatures = {
    0x0622: (0xFEF5, 0xFEF6), // Lam + Alif Maddah
    0x0623: (0xFEF7, 0xFEF8), // Lam + Alif Hamza Above
    0x0625: (0xFEF9, 0xFEFA), // Lam + Alif Hamza Below
    0x0627: (0xFEFB, 0xFEFC), // Lam + Plain Alif
  };

  // Explicit Initial and Medial forms available in AlQuran-IndoPak.ttf.
  const joiningForms = {
    0x0626: (0xFE8B, 0xFE8C),
    0x0628: (0xFE91, 0xFE92),
    0x062A: (0xFE97, 0xFE98),
    0x062B: (0xFE9B, 0xFE9C),
    0x062C: (0xFE9F, 0xFEA0),
    0x062D: (0xFEA3, 0xFEA4),
    0x062E: (0xFEA7, 0xFEA8),
    0x0633: (0xFEB3, 0xFEB4),
    0x0634: (0xFEB7, 0xFEB8),
    0x0635: (0xFEBB, 0xFEBC),
    0x0636: (0xFEBF, 0xFEC0),
    0x0637: (0xFEC3, 0xFEC4),
    0x0638: (0xFEC7, 0xFEC8),
    0x0639: (0xFECB, 0xFECC),
    0x063A: (0xFECF, 0xFED0),
    0x0641: (0xFED3, 0xFED4),
    0x0642: (0xFED7, 0xFED8),
    0x0643: (0xFEDB, 0xFEDC),
    0x0644: (0xFEDF, 0xFEE0),
    0x0645: (0xFEE3, 0xFEE4),
    0x0646: (0xFEE7, 0xFEE8),
    0x0647: (0xFEEB, 0xFEEC),
    0x064A: (0xFEF3, 0xFEF4),
  };

  var i = 0;
  while (i < runes.length) {
    if (runes[i] != 0x0644) {
      output.add(runes[i]);
      i++;
      continue;
    }

    final marksAfterLam = <int>[];
    var j = i + 1;

    while (j < runes.length && _isArabicCombiningMark(runes[j])) {
      marksAfterLam.add(runes[j]);
      j++;
    }

    if (j >= runes.length || !ligatures.containsKey(runes[j])) {
      output.add(runes[i]);
      output.addAll(marksAfterLam);
      i = j;
      continue;
    }

    final alif = runes[j];
    final marksAfterAlif = <int>[];
    var k = j + 1;

    while (k < runes.length && _isArabicCombiningMark(runes[k])) {
      marksAfterAlif.add(runes[k]);
      k++;
    }

    var previousIndex = -1;
    for (var n = output.length - 1; n >= 0; n--) {
      if (!_isArabicCombiningMark(output[n])) {
        previousIndex = n;
        break;
      }
    }

    final previous =
        previousIndex >= 0 ? output[previousIndex] : -1;
    final isFinal = _joinsNextArabicLetter(previous);

    // Convert the preceding letter to Initial or Medial form.
    // Its combining marks remain in their original positions.
    if (isFinal && joiningForms.containsKey(previous)) {
      var beforePrevious = -1;

      for (var n = previousIndex - 1; n >= 0; n--) {
        if (!_isArabicCombiningMark(output[n])) {
          beforePrevious = output[n];
          break;
        }
      }

      final connectsFromPrevious =
          _joinsNextArabicLetter(beforePrevious);
      final forms = joiningForms[previous]!;

      output[previousIndex] =
          connectsFromPrevious ? forms.$2 : forms.$1;
    }

    final forms = ligatures[alif]!;
    output.add(isFinal ? forms.$2 : forms.$1);
    output.addAll(marksAfterLam);
    output.addAll(marksAfterAlif);

    i = k;
  }

  return String.fromCharCodes(output);
}

// Arabic font choices used by Qur'an and Dua readers.
const Map<String, String> arabicFontOptions = {
  'Amiri': 'Amiri',
  'Noto Sans Arabic': 'NotoSansArabic',
  'Noto Naskh Arabic UI': 'NotoNaskhArabicUI',
  'Noto Naskh Arabic': 'NotoNaskhArabic',
  'Lateef': 'Lateef',
  'Scheherazade New': 'ScheherazadeNew',
};

class _KaabaMarker extends StatelessWidget {
  const _KaabaMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFF202020),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: gold, width: 1.5),
      ),
      child: Column(children: [
        Container(height: 5, color: gold),
        const Expanded(
          child: Center(
            child: Icon(Icons.crop_square, color: gold, size: 15),
          ),
        ),
      ]),
    );
  }
}

class DuaEntry {
  final String id;
  final String title;
  final String reference;
  final String arabic;
  final String transliteration;
  final String meaning;
  final String category;

  const DuaEntry({
    this.id = '',
    this.title = '',
    this.reference = '',
    this.category = '',
    required this.arabic,
    required this.transliteration,
    required this.meaning,
  });
}


const List<String> kalimahTitles = [
  'ကလိမာဟ် သိုင်ယိဗာဟ်',
  'ကလိမာဟ် ရှဟာဒတ်',
  'ကလိမာဟ် သမ်ဂျီးဒ်',
  'ကလိမာဟ် သောင်ဟီးဒ်',
  'ကလိမာဟ် ရဒ်ဒိ ကုဖ်ရ်',
  'အီမာန် မုဂျ်မလ်',
  'အီမာန် မုဖတ်ဆွလ်',
];

const List<String> kalimahTexts = [
  'لَآ إِلٰهَ إِلَّا اللّٰهُ مُحَمَّدٌ رَّسُوْلُ اللّٰهِ',
  'أَشْهَدُ أَنْ لَّآ إِلٰهَ إِلَّا اللّٰهُ  وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهٗ وَرَسُوْلُهُ',
  'سُبْحَانَ اللّٰهِ وَالْحَمْدُ لِلّٰهِ وَلَآ إِلٰهَ إِلَّا اللّٰهُ وَاللّٰهُ أَكْبَرُ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللّٰهِ الْعَلِيِّ الْعَظِيْمِ',
  'لَآ إِلٰهَ إِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، يُحْيٖ وَيُمِيْتُ، وَهُوَ حَيٌّ لَّا يَمُوْتُ أَبَدًا أَبَدًا، ذُو الْجَلَالِ وَالْإِكْرَامِ، بِيَدِهِ الْخَيْرُ، وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ',
  'اللّٰهُمَّ إِنِّيْ أَعُوذُ بِكَ مِنْ أَنْ أُشْرِكَ بِكَ شَيْئًا وَّأَنَا أَعْلَمُ بِهٖ وَأَسْتَغْفِرُكَ لِمَا لَا أَعْلَمُ بِهٖ تُبْتُ عَنْهُ وَتَبَرَّأْتُ مِنَ الْكُفْرِ وَالشِّرْكِ وَالْكِذْبِ وَالْغِيْبَةِ وَالْبِدْعَةِ وَالنَّمِيْمَةِ وَالْفَوَاحِشِ وَالْبُهْتَانِ وَالْمَعَاصِيْ كُلِّهَا وَأَسْلَمْتُ وَأَقُولُ لَآ إِلٰهَ إِلَّا اللّٰهُ مُحَمَّدٌ رَّسُولُ اللّٰهِ',
  'اٰمَنْتُ بِاللّٰهِ كَمَا هُوَ بِأَسْمَآئِهٖ وَصِفَاتِهٖ وَقَبِلْتُ جَمِيْعَ أَحْكَامٖهٖ',
  'اٰمَنْتُ بِاللّٰهِ وَمَلَآئِكَتِهِ وَكُتُبِهٖ وَرُسُلِهٖ وَالْيَوْمِ الْاٰخِرِ وَالْقَدْرِ خَيْرِهٖ وَشَرِّهٖ مِنَ اللّٰهِ تَعَالٰى وَالْبَعْثِ بَعْدَ الْمَوْتِ',
];

const List<String> kalimahMeanings = [
  'အလ္လာဟ်အရှင်မြတ်မှတစ်ပါး အခြားခဝပ်ကိုးကွယ်ထိုက်သော အရှင်မရှိ။ မုဟမ္မဒ်သခင် (ﷺ) သည် အလ္လာဟ်အရှင်မြတ်၏ ရစူလ်တမန်တော် ဖြစ်တော်မူ၏။',
  'အလ္လာဟ်အရှင်မြတ်မှတစ်ပါး အခြားခဝပ်ကိုးကွယ်ထိုက်သော အရှင်မရှိကြောင်းကို ကျွန်တော်မျိုး သက်သေခံအပ်ပါသည်။ မုဟမ္မဒ်သခင် (ﷺ) သည် အလ္လာဟ်အရှင်မြတ်၏ ဗန္ဒာဟ်အစေတော်နှင့် ရစူလ်တမန်တော် ဖြစ်တော်မူကြောင်းကိုလည်း ကျွန်တော်မျိုး သက်သေခံအပ်ပါသည်။',
  'အလ္လာဟ်အရှင်မြတ်သည် စင်ကြယ်တော်မူ၏။ ချီးမွမ်းခြင်းအပေါင်းသည် အရှင့်အဖို့သာ ဖြစ်၏။ အလ္လာဟ်အရှင်မြတ်မှတစ်ပါး အခြားကိုးကွယ်ရာမရှိ။ အလ္လာဟ်အရှင်မြတ်သည် အကြီးမြတ်ဆုံးနှင့် အမြင့်မြတ်ဆုံး ဖြစ်တော်မူ၏။ မကောင်းမှုများမှ ရှောင်ကျဉ်ခြင်းနှင့် ကောင်းမှုများကို ကျင့်ဆောင်ခြင်းကို မည်သူမျှ မတတ်စွမ်းနိုင်။ ကြီးမြတ်မြင့်မြတ်တော်မူသော အရှင်မြတ်က စောင်မတော်မူမှသာလျှင် တတ်စွမ်းနိုင်ပေမည်။',
  'အလ္လာဟ်အရှင်မြတ်မှတစ်ပါး အခြားကိုးကွယ်ရာမရှိပါ။ တစ်ပါးတည်း တည်ရှိတော်မူ၏။ အရှင်မြတ်နှင့် နှိုင်းပြိုင်တုပနိုင်သူမရှိ။ စိုးပိုင်ခြင်းဟူသမျှသည် အရှင့်အဖို့သာ ဖြစ်၏။ ချီးမွမ်းခြင်းအပေါင်းကိုလည်း အရှင်သာလျှင် ခံထိုက်တော်မူ၏။ အလ္လာဟ်အရှင်မြတ်သည် ရှင်စေ၊ သေစေတော်မူ၏။ မည်သည့်အခါမှ သေဆုံးမည်မဟုတ်။ ထူးကဲမြင့်မြတ်သော အရှင်ဖြစ်တော်မူ၏။ ကောင်းမြတ်မင်္ဂလာဟူသမျှသည် အရှင့်လက်ဝယ်တွင်သာ ရှိ၏။ အရှင်သည် ကိစ္စအဝဝကို တတ်စွမ်းနိုင်တော်မူ၏။',
  'အို အလ္လာဟ်။ ကျွန်တော်မျိုးသည် သိနားလည်လျက် တစ်စုံတစ်ရာကို အရှင်မြတ်နှင့် တုပနှိုင်းယှဉ်ခြင်းမှ ခိုလှုံပါ၏။ မသိနားမလည်ဘဲ ပြစ်မှားခဲ့ခြင်းများမှ ခွင့်လွှတ်မှုရရှိရန် တောင်းခံပါ၏။ ကျွန်တော်မျိုး၏ အပြစ်များမှ သောင်ဝ်ဗာဟ် ပြုပါ၏။\nငြင်းပယ်ခြင်း၊ တုပကိုးကွယ်ခြင်း၊ မုသားပြောခြင်း၊ အတင်းပြောခြင်း၊ တရားသစ်တီထွင်ခြင်း၊ ကုန်းချောခြင်း၊ မဟုတ်မမှန်စွပ်စွဲခြင်း၊ အရှင်ကင်းမဲ့မှုများနှင့် ဂုနာဟ်ကျူးလွန်ခြင်းများကို စွန့်လွှတ်ပါ၏။\nကျွန်တော်မျိုးသည် အလ္လာဟ်အရှင်မြတ်မှတစ်ပါး အခြားကိုးကွယ်ရာမရှိကြောင်းနှင့် မုဟမ္မဒ်သခင် (ﷺ) သည် အလ္လာဟ်အရှင်မြတ်၏ ရစူလ်တမန်တော် ဖြစ်တော်မူကြောင်းကို ဖွင့်ဟမြွတ်ဆိုပါ၏။',
  'အလ္လာဟ်အရှင်မြတ်သည် မိမိ၏ နာမတော်အပေါင်း၊ ဂုဏ်တော်အပေါင်း ပြည့်စုံတော်မူသည့်အတိုင်း ကျွန်တော်မျိုး ယုံကြည်ပါ၏။ ထို့ပြင် အရှင်မြတ်၏ အမိန့်တော်ကိုလည်း နာခံပါ၏။',
  'ကျွန်တော်မျိုးသည် အလ္လာဟ်အရှင်မြတ်ကိုလည်းကောင်း၊ အရှင်မြတ်၏ မလာအိကာဟ်များကိုလည်းကောင်း၊ အရှင်မြတ်၏ ကျမ်းများကိုလည်းကောင်း၊ အရှင်မြတ်၏ ရစူလ်တမန်တော်များကိုလည်းကောင်း၊ ကိယာမသ်နေ့ကိုလည်းကောင်း၊ အကောင်းအဆိုးဟူသမျှကို အရှင်မြတ်က စီမံတော်မူသည်ကိုလည်းကောင်း၊ သေဆုံးကွယ်လွန်ပြီးနောက် ပြန်လည်ရှင်ပြန်ထရမည်ကိုလည်းကောင်း သက်ဝင်ယုံကြည်ပါ၏။',
];


const List<DuaEntry> _baseMasnoonDuas = [
  DuaEntry(
    title: 'စားသောက်ခြင်း မစတင်မီ ဖတ်ရန် ဒုအာ',
    arabic: 'بِسْمِ اللَّهِ',
    transliteration: 'Bismillah.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် စတင်ပါ၏။',
  ),
  DuaEntry(
    title: 'အိပ်ရာမှ နိုးသောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Sahih al-Bukhari 6324',
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
    transliteration: 'Alhamdu lillahil-ladhi ahyana ba’da ma amatana wa ilayhin-nushur.',
    meaning: 'ကျွန်ုပ်တို့ကို အိပ်စက်စေပြီးနောက် ပြန်လည်နိုးထစေတော်မူသော အလ္လာဟ်အရှင်မြတ်အား ချီးမွမ်းပါ၏။ နောက်ဆုံး ပြန်လည်ထမြောက်ရာသည် အရှင်ထံတော်သို့ပင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အိပ်ရာဝင်သောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
    transliteration: 'Bismika Allahumma amutu wa ahya.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏နာမတော်ဖြင့် ကျွန်ုပ်သည် အိပ်စက်ပြီး အရှင်၏အလိုတော်ဖြင့် ပြန်လည်နိုးထပါ၏။',
  ),
  DuaEntry(
    title: 'အိမ်သာဝင်သောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ',
    transliteration: 'Allahumma inni a’udhu bika minal-khubuthi wal-khaba’ith.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ မကောင်းဆိုးဝါး ဂျင်န်အထီး၊ အမတို့၏ ဘေးရန်မှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    title: 'အိမ်သာမှ ထွက်သောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'غُفْرَانَكَ',
    transliteration: 'Ghufranak.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင့်ထံမှ ခွင့်လွှတ်မှုကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    title: 'ဗလီထဲသို့ ဝင်သောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'اللَّهُمَّ افْتَحْ لِي أَبْوَابَ رَحْمَتِكَ',
    transliteration: 'Allahummaftah li abwaba rahmatik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်အတွက် အရှင်၏ ကရုဏာတော်တံခါးများကို ဖွင့်ပေးတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ဗလီမှ ထွက်သောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنْ فَضْلِكَ',
    transliteration: 'Allahumma inni as’aluka min fadlik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏ ကျေးဇူးတော်နှင့် ပေးသနားမှုကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    title: 'အိမ်မှ ထွက်ခွာသောအခါ ဖတ်ရန် ဒုအာ',
    arabic: 'بِسْمِ اللَّهِ تَوَكَّلْتُ عَلَى اللَّهِ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    transliteration: 'Bismillah, tawakkaltu ‘alallah, wa la hawla wa la quwwata illa billah.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် ထွက်ခွာပါ၏။ အလ္လာဟ်အရှင်မြတ်အပေါ် ယုံကြည်အားကိုးပါ၏။ အလ္လာဟ်အရှင်မြတ်၏ အကူအညီမရှိလျှင် အင်အားနှင့် စွမ်းဆောင်နိုင်မှု မရှိပါ။',
  ),
  DuaEntry(
    arabic: 'أَشْهَدُ أَنْ لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُولُهُ',
    transliteration: 'Ashhadu an la ilaha illallahu wahdahu la sharika lah, wa ashhadu anna Muhammadan ‘abduhu wa rasuluh.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်တစ်ပါးတည်းသာ ကိုးကွယ်ရာအရှင်ဖြစ်ပြီး မိတ်ဖက်မရှိကြောင်း သက်သေခံပါ၏။ မုဟမ္မဒ် ﷺ သည် အရှင်၏ကျွန်နှင့် ရစူလ်တမန်တော်ဖြစ်ကြောင်းလည်း သက်သေခံပါ၏။',
  ),
  DuaEntry(
    title: 'အဇာန်ပြီးနောက် ဖတ်ရန် ဒုအာ',
    arabic: 'اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ وَالصَّلَاةِ الْقَائِمَةِ آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ',
    transliteration: 'Allahumma rabba hadhihid-da‘watit-tammah was-salatil-qa’imah, ati Muhammadanil-wasilata wal-fadilah, wab‘athhu maqaman mahmudan alladhi wa‘adtah.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ဤပြည့်စုံသော ခေါ်သံနှင့် တည်ထောင်မည့် ဆွလာသ်၏ အရှင်၊ မုဟမ္မဒ် ﷺ အား ဝစီလဟ်နှင့် မြင့်မြတ်သောဂုဏ်ကို ပေးသနားတော်မူပါ။ အရှင်က ကတိပြုထားသော ချီးမွမ်းခံရသည့် အဆင့်အတန်းသို့ ပို့ဆောင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'အစားအစာ စားပြီးနောက် ဖတ်ရန် ဒုအာ',
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنِي هَذَا وَرَزَقَنِيهِ مِنْ غَيْرِ حَوْلٍ مِنِّي وَلَا قُوَّةٍ',
    transliteration: 'Alhamdu lillahil-ladhi at’amani hadha wa razaqanihi min ghayri hawlin minni wa la quwwah.',
    meaning: 'ဤအစားအစာကို ကျွန်ုပ်အား ကျွေးမွေးပြီး ကျွန်ုပ်၏ အစွမ်းအစ၊ အင်အားမပါဘဲ ပေးသနားတော်မူသော အလ္လာဟ်အရှင်မြတ်အား ချီးမွမ်းပါ၏။',
  ),

  DuaEntry(
    title: 'စားသောက်စဉ် အစမှာ ဖတ်ရန် မေ့သွားပါက',
    reference: 'Sunan Abi Dawud 3767; Jami at-Tirmidhi 1858',
    arabic: 'بِسْمِ اللَّهِ أَوَّلَهُ وَآخِرَهُ',
    transliteration: 'Bismillahi awwalahu wa akhirahu.',
    meaning: 'အစနှင့် အဆုံးတွင် အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် စတင်ပါ၏။',
  ),
  DuaEntry(
    title: 'အိမ်သို့ ဝင်သောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Sunan Abi Dawud 5096; Hisn al-Muslim 18',
    arabic: 'بِسْمِ اللَّهِ وَلَجْنَا، وَبِسْمِ اللَّهِ خَرَجْنَا، وَعَلَى اللَّهِ رَبِّنَا تَوَكَّلْنَا',
    transliteration: 'Bismillahi walajna, wa bismillahi kharajna, wa alallahi rabbina tawakkalna.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်၏ နာမတော်ဖြင့် ဝင်ပါ၏။ အရှင်၏ နာမတော်ဖြင့် ထွက်ပါ၏။ ကျွန်ုပ်တို့၏ အရှင် အလ္လာဟ်အပေါ် ယုံကြည်အားကိုးပါ၏။',
  ),
  DuaEntry(
    title: 'ယာဉ်စီးသောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Qur’an 43:13–14; Sahih Muslim 1342',
    arabic: 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ ۝ وَإِنَّا إِلَىٰ رَبِّنَا لَمُنْقَلِبُونَ',
    transliteration: 'Subhanalladhi sakhkhara lana hadha wa ma kunna lahu muqrinin. Wa inna ila rabbina lamunqalibun.',
    meaning: 'ဤယာဉ်ကို ကျွန်ုပ်တို့အတွက် အုပ်စိုးအသုံးပြုနိုင်စေတော်မူသော အရှင်သည် သန့်ရှင်းမြင့်မြတ်တော်မူပါ၏။ ကျွန်ုပ်တို့သည် မိမိတို့၏ အရှင်ထံသို့ ပြန်လည်ရောက်ရှိကြရမည် ဖြစ်ပါ၏။',
  ),
  DuaEntry(
    title: 'စိတ်ပူပန်မှုနှင့် ဒုက္ခရောက်ချိန် ဖတ်ရန် ဒုအာ',
    reference: 'Sahih al-Bukhari 6345',
    arabic: 'لَا إِلَٰهَ إِلَّا اللَّهُ الْعَظِيمُ الْحَلِيمُ، لَا إِلَٰهَ إِلَّا اللَّهُ رَبُّ السَّمَاوَاتِ وَالْأَرْضِ، وَرَبُّ الْعَرْشِ الْعَظِيمِ',
    transliteration: 'La ilaha illallahul-Azimul-Halim. La ilaha illallahu Rabbus-samawati wal-ardi wa Rabbul-Arshil-Azim.',
    meaning: 'ကြီးမြတ်တော်မူပြီး သည်းခံတော်မူသော အလ္လာဟ်မှအပ ကိုးကွယ်ရာမရှိပါ။ မိုးကောင်းကင်များနှင့် မြေကြီး၏ အရှင်၊ ကြီးမြတ်သော အရ်ရှ်၏ အရှင်မှအပ ကိုးကွယ်ရာမရှိပါ။',
  ),
  DuaEntry(
    title: 'ဒေါသထွက်သောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Sahih al-Bukhari 6115; Sahih Muslim 2610',
    arabic: 'أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
    transliteration: 'Audhu billahi minash-shaytanir-rajim.',
    meaning: 'ကျောက်ခဲနှင့် ပစ်ပယ်ခံထားရသော ရှိုင်သွာန်၏ ဘေးမှ အလ္လာဟ်အရှင်မြတ်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    title: 'အဝတ်အစားအသစ် ဝတ်ဆင်သောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Sunan Abi Dawud 4020; Jami at-Tirmidhi 1767',
    arabic: 'اللَّهُمَّ لَكَ الْحَمْدُ أَنْتَ كَسَوْتَنِيهِ، أَسْأَلُكَ خَيْرَهُ وَخَيْرَ مَا صُنِعَ لَهُ، وَأَعُوذُ بِكَ مِنْ شَرِّهِ وَشَرِّ مَا صُنِعَ لَهُ',
    transliteration: 'Allahumma lakal-hamdu anta kasawtanihi, asaluka khayrahu wa khayra ma suni-a lahu, wa audhu bika min sharrihi wa sharri ma suni-a lah.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ဤအဝတ်ကို ဝတ်ဆင်စေတော်မူသော အရှင်အတွက်သာ ချီးမွမ်းခြင်းအပေါင်း ရှိပါ၏။ ၎င်း၏ ကောင်းကျိုးနှင့် ၎င်းအတွက် ရည်ရွယ်ထားသော ကောင်းကျိုးကို တောင်းခံပြီး ၎င်း၏ မကောင်းမှုမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    title: 'မိုးရွာသောအခါ ဖတ်ရန် ဒုအာ',
    reference: 'Sahih al-Bukhari 1032',
    arabic: 'اللَّهُمَّ صَيِّبًا نَافِعًا',
    transliteration: 'Allahumma sayyiban nafi-an.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အကျိုးပြုသော မိုးကို ရွာသွန်းစေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'နှာချေပြီးနောက် ဖတ်ရန် ဒုအာ',
    reference: 'Sahih al-Bukhari; Hisn al-Muslim 188',
    arabic: 'الْحَمْدُ لِلَّهِ',
    transliteration: 'Alhamdulillah.',
    meaning: 'ချီးမွမ်းခြင်းအပေါင်းသည် အလ္လာဟ်အရှင်မြတ်အတွက်သာ ဖြစ်ပါ၏။',
  ),
  DuaEntry(
    title: 'အခြားသူ နှာချေပြီး “Alhamdulillah” ပြောသောအခါ',
    reference: 'Sahih al-Bukhari; Hisn al-Muslim 188',
    arabic: 'يَرْحَمُكَ اللَّهُ',
    transliteration: 'Yarhamukallah.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်သည် သင့်အား ကရုဏာတော်ထားတော်မူပါစေ။',
  ),
  DuaEntry(
    title: 'နှာချေပြီးနောက် ဆုတောင်းပေးသူကို ပြန်ဖြေရန်',
    reference: 'Sahih al-Bukhari; Hisn al-Muslim 188',
    arabic: 'يَهْدِيكُمُ اللَّهُ وَيُصْلِحُ بَالَكُمْ',
    transliteration: 'Yahdikumullahu wa yuslihu balakum.',
    meaning: 'အလ္လာဟ်အရှင်မြတ်သည် သင့်တို့အား လမ်းမှန်ညွှန်ပြပြီး သင့်တို့၏ အခြေအနေကို ကောင်းမွန်စေတော်မူပါစေ။',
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
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى',
    transliteration: 'Allahumma inni as’alukal-huda wat-tuqa wal-‘afafa wal-ghina.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ လမ်းမှန်ညွှန်ပြမှု၊ ကိုယ်တော်ကို ကြောက်ရွံ့ရိုသေမှု၊ စင်ကြယ်သန့်ရှင်းမှုနှင့် လုံလောက်ကြွယ်ဝမှုတို့ကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي الدُّنْيَا وَالْآخِرَةِ',
    transliteration: 'Allahumma inni as’alukal-‘afwa wal-‘afiyata fid-dunya wal-akhirah.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ဤလောကနှင့် နောင်တမလွန်ဘဝတို့တွင် ခွင့်လွှတ်ခြင်းနှင့် ဘေးကင်းကျန်းမာခြင်းကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِي دِينِي وَدُنْيَايَ وَأَهْلِي وَمَالِي',
    transliteration: 'Allahumma inni as’alukal-‘afwa wal-‘afiyata fi dini wa dunyaya wa ahli wa mali.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏ သာသနာရေး၊ လောကရေး၊ မိသားစုနှင့် ဥစ္စာပစ္စည်းတို့တွင် ခွင့်လွှတ်ခြင်းနှင့် ဘေးကင်းခြင်းကို ပေးသနားတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ وَالْعَجْزِ وَالْكَسَلِ وَالْجُبْنِ وَالْبُخْلِ وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ',
    transliteration: 'Allahumma inni a‘udhu bika minal-hammi wal-hazan, wal-‘ajzi wal-kasal, wal-jubni wal-bukhl, wa dala‘id-dayni wa ghalabatir-rijal.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ စိုးရိမ်ပူပန်မှု၊ ဝမ်းနည်းမှု၊ မစွမ်းဆောင်နိုင်မှု၊ ပျင်းရိမှု၊ ကြောက်ရွံ့မှု၊ ကပ်စေးနှဲမှု၊ အကြွေးဝန်ပိမှုနှင့် လူတို့၏ ဖိနှိပ်မှုမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ آتِ نَفْسِي تَقْوَاهَا وَزَكِّهَا أَنْتَ خَيْرُ مَنْ زَكَّاهَا أَنْتَ وَلِيُّهَا وَمَوْلَاهَا',
    transliteration: 'Allahumma ati nafsi taqwaha wa zakkiha, Anta khayru man zakkaha, Anta waliyyuha wa mawlaha.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏စိတ်ဝိညာဉ်အား ကိုယ်တော်ကို ကြောက်ရွံ့ရိုသေမှု ပေးသနားပြီး သန့်စင်တော်မူပါ။ အရှင်သည် အကောင်းဆုံး သန့်စင်ပေးတော်မူသူ၊ ၎င်း၏ အုပ်ထိန်းရှင်နှင့် အရှင်သခင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ عِلْمٍ لَا يَنْفَعُ وَمِنْ قَلْبٍ لَا يَخْشَعُ وَمِنْ نَفْسٍ لَا تَشْبَعُ وَمِنْ دَعْوَةٍ لَا يُسْتَجَابُ لَهَا',
    transliteration: 'Allahumma inni a‘udhu bika min ‘ilmin la yanfa‘, wa min qalbin la yakhsha‘, wa min nafsin la tashba‘, wa min da‘watin la yustajabu laha.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အကျိုးမရှိသော ပညာ၊ ရိုသေကြောက်ရွံ့မှုမရှိသော နှလုံးသား၊ မရောင့်ရဲသော စိတ်နှင့် လက်ခံတော်မူခြင်းမခံရသော ဒုအာတို့မှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'يَا مُقَلِّبَ الْقُلُوبِ ثَبِّتْ قَلْبِي عَلَى دِينِكَ',
    transliteration: 'Ya Muqallibal-qulub, thabbit qalbi ‘ala dinik.',
    meaning: 'အို နှလုံးသားများကို ပြောင်းလဲစီမံတော်မူသောအရှင်၊ ကျွန်ုပ်၏နှလုံးသားကို အရှင်၏သာသနာတော်ပေါ်တွင် တည်မြဲစေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ مُصَرِّفَ الْقُلُوبِ صَرِّفْ قُلُوبَنَا عَلَى طَاعَتِكَ',
    transliteration: 'Allahumma musarrifal-qulub, sarrif qulubana ‘ala ta‘atik.',
    meaning: 'အို နှလုံးသားများကို စီမံတော်မူသောအရှင်၊ ကျွန်ုပ်တို့၏နှလုံးသားများကို အရှင်၏ အမိန့်နာခံမှုဘက်သို့ ဦးတည်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ أَعِنِّي عَلَى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ',
    transliteration: 'Allahumma a‘inni ‘ala dhikrika wa shukrika wa husni ‘ibadatik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်ကို အောက်မေ့သတိရခြင်း၊ ကျေးဇူးတင်ခြင်းနှင့် ကောင်းမွန်စွာ ဝတ်ပြုကိုးကွယ်ခြင်းတို့၌ ကျွန်ုပ်အား ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْهُدَى وَالسَّدَادَ',
    transliteration: 'Allahumma inni as’alukal-huda was-sadad.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ လမ်းမှန်ညွှန်ပြမှုနှင့် မှန်ကန်တည်ကြည်မှုကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ اغْفِرْ لِي ذَنْبِي كُلَّهُ دِقَّهُ وَجِلَّهُ وَأَوَّلَهُ وَآخِرَهُ وَعَلَانِيَتَهُ وَسِرَّهُ',
    transliteration: 'Allahummaghfir li dhanbi kullahu, diqqahu wa jillahu, wa awwalahu wa akhirahu, wa ‘alaniyatahu wa sirrahu.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏ အပြစ်အားလုံးကို အသေးအဖွဲ၊ ကြီးလေးသော၊ ရှေ့ပိုင်း၊ နောက်ပိုင်း၊ ထင်ရှားသော၊ လျှို့ဝှက်သော အပြစ်ဟူသမျှ ခွင့်လွှတ်တော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'رَبِّ اغْفِرْ لِي وَتُبْ عَلَيَّ إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ',
    transliteration: 'Rabbi-ghfir li wa tub ‘alayya, innaka Antat-Tawwabur-Rahim.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အား ခွင့်လွှတ်တော်မူပြီး ကျွန်ုပ်၏ နောင်တကို လက်ခံတော်မူပါ။ အရှင်သည် နောင်တလက်ခံတော်မူသော၊ အလွန်ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ اغْفِرْ لِي وَارْحَمْنِي وَاهْدِنِي وَعَافِنِي وَارْزُقْنِي',
    transliteration: 'Allahummaghfir li warhamni wahdini wa ‘afini warzuqni.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်အား ခွင့်လွှတ်တော်မူပါ၊ ကရုဏာထားတော်မူပါ၊ လမ်းမှန်ညွှန်ပြတော်မူပါ၊ ဘေးကင်းကျန်းမာစေတော်မူပါ၊ ရိက္ခာပေးသနားတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْجَنَّةَ وَأَعُوذُ بِكَ مِنَ النَّارِ',
    transliteration: 'Allahumma inni as’alukal-jannata wa a‘udhu bika minan-nar.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ဂျန္နသ်သုခဘုံကို အရှင့်ထံ တောင်းခံပြီး ငရဲမီးမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ عَذَابِ الْقَبْرِ وَمِنْ عَذَابِ النَّارِ وَمِنْ فِتْنَةِ الْمَحْيَا وَالْمَمَاتِ وَمِنْ فِتْنَةِ الْمَسِيحِ الدَّجَّالِ',
    transliteration: 'Allahumma inni a‘udhu bika min ‘adhabil-qabr, wa min ‘adhabin-nar, wa min fitnatil-mahya wal-mamat, wa min fitnatil-Masihid-Dajjal.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကဗရ်ပြစ်ဒဏ်၊ ငရဲမီးပြစ်ဒဏ်၊ အသက်ရှင်စဉ်နှင့် သေဆုံးချိန် စမ်းသပ်မှုများ၊ ဒဂျ်ဂျာလ်၏ စမ်းသပ်မှုမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ شَرِّ مَا عَمِلْتُ وَمِنْ شَرِّ مَا لَمْ أَعْمَلْ',
    transliteration: 'Allahumma inni a‘udhu bika min sharri ma ‘amiltu wa min sharri ma lam a‘mal.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ် ပြုလုပ်ခဲ့သောအရာများ၏ မကောင်းမှုနှင့် မပြုလုပ်ရသေးသောအရာများ၏ မကောင်းမှုမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ زَوَالِ نِعْمَتِكَ وَتَحَوُّلِ عَافِيَتِكَ وَفُجَاءَةِ نِقْمَتِكَ وَجَمِيعِ سَخَطِكَ',
    transliteration: 'Allahumma inni a‘udhu bika min zawali ni‘matik, wa tahawwuli ‘afiyatik, wa fuja’ati niqmatik, wa jami‘i sakhatik.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏ ကျေးဇူးတော် ပျောက်ကွယ်ခြင်း၊ ဘေးကင်းမှု ပြောင်းလဲပျောက်ဆုံးခြင်း၊ ရုတ်တရက် ပြစ်ဒဏ်ကျရောက်ခြင်းနှင့် အရှင်၏ အမျက်တော်အားလုံးမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ جَهْدِ الْبَلَاءِ وَدَرَكِ الشَّقَاءِ وَسُوءِ الْقَضَاءِ وَشَمَاتَةِ الْأَعْدَاءِ',
    transliteration: 'Allahumma inni a‘udhu bika min jahdil-bala’, wa darakish-shaqa’, wa su’il-qada’, wa shamatatil-a‘da’.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ပြင်းထန်သော စမ်းသပ်မှု၊ ကံဆိုးမှုကျရောက်ခြင်း၊ မကောင်းသော အဆုံးအဖြတ်နှင့် ရန်သူတို့ ဝမ်းမြောက်ခြင်းမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْبَرَصِ وَالْجُنُونِ وَالْجُذَامِ وَسَيِّئِ الْأَسْقَامِ',
    transliteration: 'Allahumma inni a‘udhu bika minal-barasi wal-jununi wal-judhami wa sayyi’il-asqam.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အန္တရာယ်ဖြစ်စေသော ရောဂါများနှင့် ပြင်းထန်ဆိုးရွားသော ဝေဒနာများမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ شَرِّ سَمْعِي وَمِنْ شَرِّ بَصَرِي وَمِنْ شَرِّ لِسَانِي وَمِنْ شَرِّ قَلْبِي',
    transliteration: 'Allahumma inni a‘udhu bika min sharri sam‘i, wa min sharri basari, wa min sharri lisani, wa min sharri qalbi.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏ နားကြားမှု၊ အမြင်အာရုံ၊ လျှာနှင့် နှလုံးသားတို့မှ ဖြစ်ပေါ်လာနိုင်သော မကောင်းမှုများမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا وَرِزْقًا طَيِّبًا وَعَمَلًا مُتَقَبَّلًا',
    transliteration: 'Allahumma inni as’aluka ‘ilman nafi‘an, wa rizqan tayyiban, wa ‘amalan mutaqabbalan.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အကျိုးရှိသော ပညာ၊ သန့်ရှင်းကောင်းမွန်သော ရိက္ခာနှင့် လက်ခံတော်မူမည့် ကောင်းမှုလုပ်ရပ်တို့ကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ انْفَعْنِي بِمَا عَلَّمْتَنِي وَعَلِّمْنِي مَا يَنْفَعُنِي وَزِدْنِي عِلْمًا',
    transliteration: 'Allahummanfa‘ni bima ‘allamtani, wa ‘allimni ma yanfa‘uni, wa zidni ‘ilma.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ သင်ကြားပေးထားသော ပညာဖြင့် ကျွန်ုပ်အား အကျိုးပြုတော်မူပါ။ အကျိုးရှိမည့်အရာကို သင်ကြားပေးပြီး ပညာတိုးပွားစေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ حُبَّكَ وَحُبَّ مَنْ يُحِبُّكَ وَالْعَمَلَ الَّذِي يُبَلِّغُنِي حُبَّكَ',
    transliteration: 'Allahumma inni as’aluka hubbaka wa hubba man yuhibbuka wal-‘amalalladhi yuballighuni hubbak.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်ကို ချစ်မြတ်နိုးခြင်း၊ အရှင်ကို ချစ်သူများကို ချစ်ခြင်းနှင့် အရှင်၏ ချစ်ခြင်းကို ရရှိစေမည့် ကောင်းမှုလုပ်ရပ်တို့ကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الثَّبَاتَ فِي الْأَمْرِ وَالْعَزِيمَةَ عَلَى الرُّشْدِ',
    transliteration: 'Allahumma inni as’alukath-thabata fil-amri wal-‘azimata ‘alar-rushd.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရေးကိစ္စတိုင်းတွင် တည်ကြည်ခိုင်မာမှုနှင့် လမ်းမှန်ပေါ်၌ ဆုံးဖြတ်ချက်ခိုင်မာမှုကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ فِعْلَ الْخَيْرَاتِ وَتَرْكَ الْمُنْكَرَاتِ وَحُبَّ الْمَسَاكِينِ',
    transliteration: 'Allahumma inni as’aluka fi‘lal-khayrat, wa tarkal-munkarat, wa hubbal-masakin.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကောင်းမှုများ ပြုလုပ်နိုင်ခြင်း၊ မကောင်းမှုများကို ရှောင်ကြဉ်နိုင်ခြင်းနှင့် ဆင်းရဲနွမ်းပါးသူများကို ချစ်မြတ်နိုးခြင်းတို့ကို ပေးသနားတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ مُنْكَرَاتِ الْأَخْلَاقِ وَالْأَعْمَالِ وَالْأَهْوَاءِ وَالْأَدْوَاءِ',
    transliteration: 'Allahumma inni a‘udhu bika min munkaratil-akhlaqi wal-a‘mali wal-ahwa’i wal-adwa’.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ မကောင်းသော ကိုယ်ကျင့်တရားများ၊ လုပ်ရပ်များ၊ အလိုဆန္ဒများနှင့် ရောဂါဆိုးများမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْعَجْزِ وَالْكَسَلِ وَالْجُبْنِ وَالْهَرَمِ وَالْبُخْلِ',
    transliteration: 'Allahumma inni a‘udhu bika minal-‘ajzi wal-kasali wal-jubni wal-harami wal-bukhl.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ မစွမ်းဆောင်နိုင်မှု၊ ပျင်းရိမှု၊ ကြောက်ရွံ့မှု၊ အိုမင်းနွမ်းနယ်မှုနှင့် ကပ်စေးနှဲမှုတို့မှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنْ فِتْنَةِ الْمَحْيَا وَالْمَمَاتِ وَمِنْ عَذَابِ الْقَبْرِ',
    transliteration: 'Allahumma inni a‘udhu bika min fitnatil-mahya wal-mamat wa min ‘adhabil-qabr.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အသက်ရှင်စဉ်နှင့် သေဆုံးချိန် စမ်းသပ်မှုများ၊ ကဗရ်ပြစ်ဒဏ်တို့မှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِرِضَاكَ مِنْ سَخَطِكَ وَبِمُعَافَاتِكَ مِنْ عُقُوبَتِكَ وَأَعُوذُ بِكَ مِنْكَ',
    transliteration: 'Allahumma inni a‘udhu biridaka min sakhatik, wa bimu‘afatika min ‘uqubatik, wa a‘udhu bika mink.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏ အမျက်တော်မှ အရှင်၏ နှစ်သက်မှုဖြင့် ခိုလှုံပါ၏။ အရှင်၏ ပြစ်ဒဏ်မှ အရှင်၏ လွတ်ငြိမ်းခွင့်ဖြင့် ခိုလှုံပါ၏။ အရှင့်ထံတော်၌ပင် ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ لَكَ أَسْلَمْتُ وَبِكَ آمَنْتُ وَعَلَيْكَ تَوَكَّلْتُ وَإِلَيْكَ أَنَبْتُ وَبِكَ خَاصَمْتُ',
    transliteration: 'Allahumma laka aslamtu, wa bika amantu, wa ‘alayka tawakkaltu, wa ilayka anabtu, wa bika khasamtu.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင့်ထံ အညံ့ခံနာခံပါ၏။ အရှင်ကို ယုံကြည်ပါ၏။ အရှင်အပေါ် အားကိုးပါ၏။ အရှင့်ထံ ပြန်လှည့်ပါ၏။ အရှင်၏ အကူအညီဖြင့် ရပ်တည်ပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ مِنَ الْخَيْرِ كُلِّهِ عَاجِلِهِ وَآجِلِهِ مَا عَلِمْتُ مِنْهُ وَمَا لَمْ أَعْلَمْ',
    transliteration: 'Allahumma inni as’aluka minal-khayri kullihi, ‘ajilihi wa ajilihi, ma ‘alimtu minhu wa ma lam a‘lam.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်သိသည်ဖြစ်စေ မသိသည်ဖြစ်စေ လောကီနှင့် နောင်တမလွန်ဘဝတို့၏ ကောင်းကျိုးအားလုံးကို အရှင့်ထံ တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الشَّرِّ كُلِّهِ عَاجِلِهِ وَآجِلِهِ مَا عَلِمْتُ مِنْهُ وَمَا لَمْ أَعْلَمْ',
    transliteration: 'Allahumma inni a‘udhu bika minash-sharri kullihi, ‘ajilihi wa ajilihi, ma ‘alimtu minhu wa ma lam a‘lam.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်သိသည်ဖြစ်စေ မသိသည်ဖြစ်စေ လောကီနှင့် နောင်တမလွန်ဘဝတို့၏ မကောင်းမှုအားလုံးမှ အရှင့်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ أَصْلِحْ لِي دِينِيَ الَّذِي هُوَ عِصْمَةُ أَمْرِي وَأَصْلِحْ لِي دُنْيَايَ الَّتِي فِيهَا مَعَاشِي وَأَصْلِحْ لِي آخِرَتِيَ الَّتِي فِيهَا مَعَادِي وَاجْعَلِ الْحَيَاةَ زِيَادَةً لِي فِي كُلِّ خَيْرٍ وَاجْعَلِ الْمَوْتَ رَاحَةً لِي مِنْ كُلِّ شَرٍّ',
    transliteration: 'Allahumma aslih li diniyalladhi huwa ‘ismatu amri, wa aslih li dunyaya allati fiha ma‘ashi, wa aslih li akhirati allati fiha ma‘adi, waj‘alil-hayata ziyadatan li fi kulli khayr, waj‘alil-mawta rahatan li min kulli sharr.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏ အရေးကိစ္စများကို ကာကွယ်ပေးသော သာသနာရေး၊ အသက်မွေးဝမ်းကျောင်းရာ လောကရေးနှင့် ပြန်လည်ရောက်ရှိရမည့် နောင်တမလွန်ရေးတို့ကို ပြုပြင်တော်မူပါ။ အသက်ရှင်ခြင်းကို ကောင်းမှုတိုင်းတွင် တိုးပွားမှုဖြစ်စေပြီး သေဆုံးခြင်းကို မကောင်းမှုတိုင်းမှ သက်သာရာဖြစ်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ رَحْمَتَكَ أَرْجُو فَلَا تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ وَأَصْلِحْ لِي شَأْنِي كُلَّهُ لَا إِلَهَ إِلَّا أَنْتَ',
    transliteration: 'Allahumma rahmataka arju, fala takilni ila nafsi tarfata ‘ayn, wa aslih li sha’ni kullahu, la ilaha illa Anta.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်၏ ကရုဏာတော်ကို မျှော်လင့်ပါ၏။ မျက်စိတစ်မှိတ်မျှပင် ကျွန်ုပ်ကို ကျွန်ုပ်၏စိတ်အလိုသို့ မအပ်နှံပါနှင့်။ ကျွန်ုပ်၏ အရေးကိစ္စအားလုံးကို ပြုပြင်တော်မူပါ။ အရှင်မှတစ်ပါး ကိုးကွယ်ရာမရှိပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ اكْفِنِي بِحَلَالِكَ عَنْ حَرَامِكَ وَأَغْنِنِي بِفَضْلِكَ عَمَّنْ سِوَاكَ',
    transliteration: 'Allahummakfini bihalalika ‘an haramik, wa aghnini bifadlika ‘amman siwak.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်ခွင့်ပြုထားသော ဟလာလ်ဖြင့် ဟရာမ်မှ လုံလောက်စေတော်မူပါ။ အရှင်၏ ကျေးဇူးတော်ဖြင့် အရှင်မှတစ်ပါး အခြားသူများကို မလိုအပ်စေပါနှင့်။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ وَالْمُعَافَاةَ الدَّائِمَةَ فِي الدِّينِ وَالدُّنْيَا وَالْآخِرَةِ',
    transliteration: 'Allahumma inni as’alukal-‘afwa wal-‘afiyata wal-mu‘afatal-da’imata fid-dini wad-dunya wal-akhirah.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ သာသနာရေး၊ လောကရေးနှင့် နောင်တမလွန်ဘဝတို့တွင် အမြဲတည်မြဲသော ခွင့်လွှတ်မှု၊ ဘေးကင်းမှုနှင့် ကောင်းကျိုးချမ်းသာကို တောင်းခံပါ၏။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ اجْعَلْ فِي قَلْبِي نُورًا وَفِي بَصَرِي نُورًا وَفِي سَمْعِي نُورًا وَعَنْ يَمِينِي نُورًا وَعَنْ يَسَارِي نُورًا وَفَوْقِي نُورًا وَتَحْتِي نُورًا وَأَمَامِي نُورًا وَخَلْفِي نُورًا وَاجْعَلْ لِي نُورًا',
    transliteration: 'Allahummaj‘al fi qalbi nuran, wa fi basari nuran, wa fi sam‘i nuran, wa ‘an yamini nuran, wa ‘an yasari nuran, wa fawqi nuran, wa tahti nuran, wa amami nuran, wa khalfi nuran, waj‘al li nuran.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ ကျွန်ုပ်၏နှလုံးသား၊ အမြင်အာရုံ၊ နားကြားမှု၊ ညာဘက်၊ ဘယ်ဘက်၊ အပေါ်၊ အောက်၊ ရှေ့နှင့် နောက်တို့တွင် အလင်းရောင်ကို ပေးသနားတော်မူပါ။ ကျွန်ုပ်အတွက် အလင်းရောင်ကို ဖြစ်စေတော်မူပါ။',
  ),
  DuaEntry(
    arabic: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ خَلَقْتَنِي وَأَنَا عَبْدُكَ وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
    transliteration: 'Allahumma Anta Rabbi la ilaha illa Anta, khalaqtani wa ana ‘abduka, wa ana ‘ala ‘ahdika wa wa‘dika mastata‘t. A‘udhu bika min sharri ma sana‘t. Abu’u laka bini‘matika ‘alayya, wa abu’u bidhanbi, faghfir li, fa’innahu la yaghfirudh-dhunuba illa Anta.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင်သည် ကျွန်ုပ်၏ အရှင်သခင်ဖြစ်တော်မူပြီး အရှင်မှတစ်ပါး ကိုးကွယ်ရာမရှိပါ။ အရှင်သည် ကျွန်ုပ်ကို ဖန်ဆင်းတော်မူပြီး ကျွန်ုပ်သည် အရှင်၏ကျွန်ဖြစ်ပါ၏။ တတ်နိုင်သမျှ အရှင်နှင့်ပြုထားသော ကတိနှင့် သဘောတူညီချက်အပေါ် တည်ရှိပါ၏။ ကျွန်ုပ်ပြုလုပ်ခဲ့သော မကောင်းမှုမှ အရှင့်ထံ ခိုလှုံပါ၏။ အရှင်ပေးသနားသော ကျေးဇူးတော်များကို ဝန်ခံပြီး မိမိအပြစ်များကိုလည်း ဝန်ခံပါ၏။ ထို့ကြောင့် ကျွန်ုပ်အား ခွင့်လွှတ်တော်မူပါ။ အပြစ်များကို အရှင်မှတစ်ပါး မည်သူမျှ ခွင့်လွှတ်နိုင်ခြင်း မရှိပါ။',
  ),
];
const List<DuaEntry> rabbanaDuas = [
  DuaEntry(
    title: 'ဒုအာလက်ခံတော်မူရန်',
    arabic: 'رَبَّنَا تَقَبَّلْ مِنَّا إِنَّكَ أَنْتَ السَّمِيْعُ الْعَلِيْمُ',
    transliteration: 'Rabbana taqabbal minna innaka Antas-Samee’ul-Aleem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ထံမှ လက်ခံတော်မူပါ။ အမှန်စင်စစ် အရှင်သည် အလုံးစုံကြားသိတော်မူပြီး အလုံးစုံသိမြင်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အစ္စလာမ်အပေါ် တည်မြဲစေရန်',
    arabic: 'رَبَّنَا وَاجْعَلْنَا مُسْلِمَيْنِ لَكَ وَمِنْ ذُرِّيَّتِنَا أُمَّةً مُّسْلِمَةًلَّكَ وَأَرِنَا مَنَاسِكَنَا وَتُبْ عَلَيْنَا إِنَّكَ أَنْتَ التَّوَّابُ الرَّحِيمُ',
    transliteration: 'Rabbana waj’alna muslimayni laka wa min dhurriyyatina ummatan muslimatan laka wa arina manasikana wa tub alayna innaka Antat-Tawwabur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှစ်ဦးကို အရှင့်အမိန့်နာခံသူများ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့၏ မျိုးဆက်များထဲမှလည်း အရှင့်အမိန့်နာခံသော လူမျိုးတစ်စု ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့၏ ဝတ်ပြုနည်းများကို ပြသတော်မူပြီး ကျွန်ုပ်တို့၏ နောင်တကို လက်ခံတော်မူပါ။ အရှင်သည် နောင်တလက်ခံတော်မူသော၊ အလွန်ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ဤလောကနှင့် နောင်တမလွန်ဘဝ ကောင်းကျိုးရရန်',
    arabic: 'رَبَّنَآ اٰتِنَا فِي الدُّنْيَا حَسَنَةً وَّفِي الْاٰخِرَةِ حَسَنَةً وَّقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana atina fid-dunya hasanatan wa fil-akhirati hasanatan wa qina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဤလောက၌ ကောင်းကျိုးကိုလည်းကောင်း၊ နောင်တမလွန်ဘဝ၌ ကောင်းကျိုးကိုလည်းကောင်း ပေးသနားတော်မူပြီး ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'သည်းခံနိုင်စွမ်းနှင့် အောင်မြင်မှုရရန်',
    arabic: 'رَبَّنَآ أَفْرِغْ عَلَيْنَا صَبْرًا وَّثَبِّتْ أَقْدَامَنَا وَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِيْنَ',
    transliteration: 'Rabbana afrigh alayna sabran wa thabbit aqdamana wansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အပေါ် သည်းခံနိုင်စွမ်းကို အပြည့်အဝ ပေးသနားတော်မူပါ။ ကျွန်ုပ်တို့၏ ခြေလှမ်းများကို မြဲမြံစေတော်မူပြီး မယုံကြည်သူတို့နှင့် ရင်ဆိုင်ရာတွင် ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မေ့လျော့ခြင်းနှင့် အမှားများအတွက် ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبَّنَا لَا تُؤَاخِذْنَا إِنْ نَسِيْنَا أَوْ أَخْطَأْنَا',
    transliteration: 'Rabbana la tu’akhidhna in nasina aw akhta’na.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ မေ့လျော့မိခြင်း သို့မဟုတ် မှားယွင်းမိခြင်းရှိပါက အပြစ်ယူတော်မမူပါနှင့်။',
  ),
  DuaEntry(
    title: 'လေးလံသောဝန်ထုပ်ဝန်ပိုး မတင်စေရန်',
    arabic: 'رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهٗ عَلَى الَّذِيْنَ مِنْ قَبْلِنَا',
    transliteration: 'Rabbana wa la tahmil alayna isran kama hamaltahu alal-ladhina min qablina.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အရင်လူများအပေါ် တင်ခဲ့သကဲ့သို့ လေးလံသောဝန်ကို ကျွန်ုပ်တို့အပေါ် မတင်တော်မူပါနှင့်။',
  ),
  DuaEntry(
    title: 'မခံနိုင်သောဝန်မှ ကင်းဝေးပြီး ကူညီတော်မူရန်',
    arabic: 'رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا أَنْتَ مَوْلَانَا فَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِيْنَ',
    transliteration: 'Rabbana wa la tuhammilna ma la taqata lana bih, wa’fu anna waghfir lana warhamna, Anta mawlana fansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ မခံနိုင်သောဝန်ကို မတင်တော်မူပါနှင့်။ ကျွန်ုပ်တို့၏ အပြစ်များကို ပယ်ဖျက်၊ ခွင့်လွှတ်ပြီး ကရုဏာထားတော်မူပါ။ အရှင်သည် ကျွန်ုပ်တို့၏ အကာအကွယ်ပေးရှင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    title: 'နှလုံးသားကို လမ်းမှန်ပေါ်တွင် တည်မြဲစေရန်',
    arabic: 'رَبَّنَا لَا تُزِغْ قُلُوبَنَا بَعْدَ إِذْ هَدَيْتَنَا وَهَبْ لَنَا مِنْ لَدُنْكَ رَحْمَةً إِنَّكَ أَنْتَ الْوَهَّابُ',
    transliteration: 'Rabbana la tuzigh qulubana ba’da idh hadaytana wa hab lana min ladunka rahmah innaka Antal-Wahhab.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ လမ်းမှန်ပြသတော်မူပြီးနောက် ကျွန်ုပ်တို့၏ နှလုံးသားများကို လမ်းလွဲမသွားစေတော်မူပါနှင့်။ အရှင့်ထံတော်မှ ကရုဏာတော်ကို ပေးသနားတော်မူပါ။ အရှင်သည် အလွန်ပေးကမ်းတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ရှင်ပြန်ထမြောက်ရာနေ့တွင် စုရုံးခြင်းအကြောင်း',
    arabic: 'رَبَّنَا إِنَّكَ جَامِعُ النَّاسِ لِيَوْمٍ لَّا رَيْبَ فِيْهِ إِنَّ اللَّهَ لَا يُخْلِفُ الْمِيْعَادُ',
    transliteration: 'Rabbana innaka jami’un-nasi li-yawmin la rayba fih, innallaha la yukhliful-mi’ad.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သံသယမရှိသော နေ့တစ်နေ့တွင် လူသားအားလုံးကို အရှင် စုရုံးစေတော်မူမည် ဖြစ်ပါသည်။ အလ္လာဟ်အရှင်မြတ်သည် ကတိတော်ကို ဖောက်ဖျက်တော်မမူပါ။',
  ),
  DuaEntry(
    title: 'အပြစ်များကို ခွင့်လွှတ်ပြီး ငရဲမှ ကာကွယ်တော်မူရန်',
    arabic: 'رَبَّنَا إِنَّنَا اٰمَنَّا فَاغْفِرْ لَنَا ذُنُوْبَنَا وَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana innana amanna faghfir lana dhunubana wa qina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့သည် ယုံကြည်ပါပြီ။ ထို့ကြောင့် ကျွန်ုပ်တို့၏ အပြစ်များကို ခွင့်လွှတ်တော်မူပြီး ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ယုံကြည်သူများအဖြစ် သက်သေခံနိုင်ရန်',
    arabic: 'رَبَّنَا اٰمَنَّا بِمَا أَنْزَلْتَ وَاتَّبَعْنَا الرَّسُولَ فَاكْتُبْنَا مَعَ الشَّاهِدِيْنَ',
    transliteration: 'Rabbana amanna bima anzalta wattaba’nar-rasula faktubna ma’ash-shahideen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်ချမှတ်ပေးသနားတော်မူသော ကျမ်းတော်ကို ယုံကြည်ပြီး တမန်တော်ကိုလည်း လိုက်နာခဲ့ပါပြီ။ ထို့ကြောင့် သက်သေခံသူများအတွင်း ကျွန်ုပ်တို့ကို မှတ်တမ်းတင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'အပြစ်များနှင့် လွန်ကျူးမှုများကို ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبَّنَا اغْفِرْ لَنَا ذُنُوْبَنَا وَإِسْرَافَنَا فِيْٓ أَمْرِنَا وَثَبِّتْ أَقْدَامَنَا وَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِيْنَ',
    transliteration: 'Rabbanaghfir lana dhunubana wa israfana fi amrina wa thabbit aqdamana wansurna alal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အပြစ်များနှင့် လုပ်ရပ်များတွင် ကျူးလွန်မိသော လွန်ကဲမှုများကို ခွင့်လွှတ်တော်မူပါ။ ကျွန်ုပ်တို့၏ ခြေလှမ်းများကို မြဲမြံစေပြီး ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ငရဲပြစ်ဒဏ်မှ ကာကွယ်တော်မူရန်',
    arabic: 'رَبَّنَا مَا خَلَقْتَ هَذَا بَاطِلًا سُبْحَانَكَ فَقِنَا عَذَابَ النَّارِ',
    transliteration: 'Rabbana ma khalaqta hadha batilan subhanaka faqina adhaban-nar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဤအရာများကို အချည်းနှီး ဖန်ဆင်းတော်မူခဲ့ခြင်း မဟုတ်ပါ။ အရှင်သည် အပြစ်ကင်းစင်တော်မူပါသည်။ ထို့ကြောင့် ငရဲမီး၏ ပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ငရဲပြစ်ဒဏ်နှင့် အရှက်ရခြင်းမှ ကင်းဝေးရန်',
    arabic: 'رَبَّنَآ إِنَّكَ مَنْ تُدْخِلِ النَّارَ فَقَدْ أَخْزَيْتَهٗ وَمَا لِلظَّالِمِيْنَ مِنْ أَنْصَارٍ',
    transliteration: 'Rabbana innaka man tudkhilin-nara faqad akhzaytahu wa ma liz-zalimina min ansar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်က ငရဲမီးထဲသို့ ဝင်စေတော်မူသူသည် အမှန်ပင် အရှက်ရသူ ဖြစ်သွားပါပြီ။ မတရားပြုသူများအတွက် ကူညီမည့်သူ မရှိပါ။',
  ),
  DuaEntry(
    title: 'ယုံကြည်ခြင်းသို့ ဖိတ်ခေါ်သံကို တုံ့ပြန်ရန်',
    arabic: 'رَبَّنَآ إِنَّنَا سَمِعْنَا مُنَادِيًا يُّنَادِيْ لِلْإِيْمَانِ أَنْ اٰمِنُوْا بِرَبِّكُمْ فَاٰمَنَّا',
    transliteration: 'Rabbana innana sami’na munadiyan yunadi lil-imani an aminu bi-rabbikum fa-amanna.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ “သင်တို့၏အရှင်ကို ယုံကြည်ကြလော့” ဟု ယုံကြည်ခြင်းသို့ ဖိတ်ခေါ်သူ၏ အသံကို ကြားခဲ့ရပြီး ကျွန်ုပ်တို့လည်း ယုံကြည်ခဲ့ပါပြီ။',
  ),
  DuaEntry(
    title: 'အပြစ်များကို ပယ်ဖျက်ပြီး ဖြောင့်မတ်သူများနှင့်အတူ ရှိရန်',
    arabic: 'رَبَّنَا فَاغْفِرْ لَنَا ذُنُوبَنَا وَكَفِّرْ عَنَّا سَيِّئَاتِنَا وَتَوَفَّنَا مَعَ الْأَبْرَارِ',
    transliteration: 'Rabbana faghfir lana dhunubana wa kaffir anna sayyi’atina wa tawaffana ma’al-abrar.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အပြစ်များကို ခွင့်လွှတ်ပြီး မကောင်းမှုများကို ပယ်ဖျက်တော်မူပါ။ ဖြောင့်မတ်သူများနှင့်အတူ ကွယ်လွန်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ရှင်ပြန်ထမြောက်ရာနေ့တွင် အရှက်မရစေရန်',
    arabic: 'رَبَّنَا وَاٰتِنَا مَا وَعَدْتَنَا عَلٰى رُسُلِكَ وَلَا تُخْزِنَا يَوْمَ الْقِيَامَةِ إِنَّكَ لَا تُخْلِفُ الْمِيْعَادَ',
    transliteration: 'Rabbana wa atina ma wa’adtana ala rusulika wa la tukhzina yawmal-qiyamah innaka la tukhliful-mi’ad.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်၏ တမန်တော်များမှတစ်ဆင့် ကတိပြုထားတော်မူသော အရာများကို ပေးသနားတော်မူပါ။ ရှင်ပြန်ထမြောက်ရာနေ့တွင် ကျွန်ုပ်တို့ကို အရှက်မရစေတော်မူပါနှင့်။ အရှင်သည် ကတိတော်ကို မဖောက်ဖျက်ပါ။',
  ),
  DuaEntry(
    title: 'ယုံကြည်သူများအဖြစ် သက်သေခံနိုင်ရန်',
    arabic: 'رَبَّنَا اٰمَنَّا فَاكْتُبْنَا مَعَ الشَّاهِدِيْنَ',
    transliteration: 'Rabbana amanna faktubna ma’ash-shahideen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ယုံကြည်ပါပြီ။ ထို့ကြောင့် သက်သေခံသူများအတွင်း ကျွန်ုပ်တို့ကို မှတ်တမ်းတင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ကောင်းကင်မှ ရိက္ခာတော် ပေးသနားရန်',
    arabic: 'رَبَّنَآ أَنْزِلْ عَلَيْنَا مَآئِدَةً مِّنَ السَّمَآءِ تَكُوْنُ لَنَا عِيْدًا لِّأَوَّلِنَا وَاٰخِرِنَا وَاٰيَةً مِّنْكَ وَارْزُقْنَا وَأَنْتَ خَيْرُ الرَّازِقِيْنَ',
    transliteration: 'Allahumma Rabbana anzil alayna ma’idatam minas-sama’i takunu lana eidal-li-awwalina wa akhirina wa ayatam-minka warzuqna wa Anta khayrur-raziqeen.',
    meaning: 'အို အလ္လာဟ်၊ ကျွန်ုပ်တို့၏အရှင်၊ ကောင်းကင်မှ စားပွဲတော်တစ်ခုကို ချပေးသနားတော်မူပါ။ ၎င်းသည် ကျွန်ုပ်တို့၏ ရှေ့လူနောက်လူတို့အတွက် ပွဲနေ့နှင့် အရှင့်ထံတော်မှ နိမိတ်လက္ခဏာ ဖြစ်ပါစေ။ ကျွန်ုပ်တို့အား ရိက္ခာပေးသနားတော်မူပါ။ အရှင်သည် အကောင်းဆုံး ရိက္ခာပေးသနားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မိမိကိုယ်ကို ပြုမိသောအပြစ်များ ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبَّنَا ظَلَمْنَا أَنْفُسَنَا وَإِنْ لَّمْ تَغْفِرْ لَنَا وَتَرْحَمْنَا لَنَكُوْنَنَّ مِنَ الْخَاسِرِيْنَ',
    transliteration: 'Rabbana zalamna anfusina wa il-lam taghfir lana wa tarhamna lanakunanna minal-khasireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့သည် မိမိကိုယ်ကို မတရားပြုမိခဲ့ပါသည်။ အရှင်က ခွင့်မလွှတ်၊ ကရုဏာမထားတော်မူပါက ကျွန်ုပ်တို့သည် အရှုံးသမားများ ဖြစ်သွားပါမည်။',
  ),
  DuaEntry(
    title: 'မတရားပြုသူများနှင့်အတူ မဖြစ်စေရန်',
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا مَعَ الْقَوْمِ الظَّالِمِيْنَ',
    transliteration: 'Rabbana la taj’alna ma’al-qawmiz-zalimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မတရားပြုသူများနှင့်အတူ ကျွန်ုပ်တို့ကို မဖြစ်စေတော်မူပါနှင့်။',
  ),
  DuaEntry(
    title: 'အမှန်တရားနှင့်အညီ ဆုံးဖြတ်တော်မူရန်',
    arabic: 'رَبَّنَا افْتَحْ بَيْنَنَا وَبَيْنَ قَوْمِنَا بِالْحَقِّ وَأَنْتَ خَيْرُ الْفَاتِحِيْنَ',
    transliteration: 'Rabban-ftah baynana wa bayna qawmina bil-haqqi wa Anta khayrul-fatiheen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှင့် ကျွန်ုပ်တို့၏လူမျိုးအကြား အမှန်တရားနှင့်အညီ ဆုံးဖြတ်တော်မူပါ။ အရှင်သည် အကောင်းဆုံး ဆုံးဖြတ်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'သည်းခံနိုင်စွမ်းနှင့် အစ္စလာမ်အပေါ် တည်မြဲစေရန်',
    arabic: 'رَبَّنَآ أَفْرِغْ عَلَيْنَا صَبْرًا وَّتَوَفَّنَا مُسْلِمِيْنَ',
    transliteration: 'Rabbana afrigh alayna sabran wa tawaffana muslimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့အပေါ် သည်းခံနိုင်စွမ်းကို ပေးသနားတော်မူပြီး အရှင့်အမိန့်နာခံသူများအဖြစ် ကွယ်လွန်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မတရားပြုသူများထံမှ ကယ်တင်တော်မူရန်',
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِّلْقَوْمِ الظَّالِمِيْنَ وَنَجِّنَا بِرَحْمَتِكَ مِنَ الْقَوْمِ الْكَافِرِيْنَ',
    transliteration: 'Rabbana la taj’alna fitnatal lil-qawmiz-zalimeen wa najjina bi-rahmatika minal-qawmil-kafireen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မတရားပြုသူတို့အတွက် ကျွန်ုပ်တို့ကို စမ်းသပ်မှုတစ်ခု မဖြစ်စေတော်မူပါနှင့်။ အရှင်၏ ကရုဏာတော်ဖြင့် မယုံကြည်သူတို့ထံမှ ကျွန်ုပ်တို့ကို ကယ်တင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ဖုံးကွယ်ထားသမျှနှင့် ထင်ရှားသမျှကို သိတော်မူခြင်း',
    arabic: 'رَبَّنَآ إِنَّكَ تَعْلَمُ مَا نُخْفِيْ وَمَا نُعْلِنُ وَمَا يَخْفٰى عَلَى اللَّهِ مِنْ شَيْءٍ فِي الْأَرْضِ وَلَا فِي السَّمَآءِ',
    transliteration: 'Rabbana innaka ta’lamu ma nukhfi wa ma nu’lin wa ma yakhfa alallahi min shay’in fil-ardi wa la fis-sama’.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ဖုံးကွယ်ထားသည်နှင့် ဖော်ပြထားသည်တို့ကို အရှင်သိတော်မူပါသည်။ မြေကြီး၌ဖြစ်စေ၊ ကောင်းကင်၌ဖြစ်စေ မည်သည့်အရာမျှ အလ္လာဟ်အရှင်မြတ်ထံမှ မဖုံးကွယ်နိုင်ပါ။',
  ),
  DuaEntry(
    title: 'ဆွလာသ်ကို စောင့်ထိန်းနိုင်ရန်',
    arabic: 'رَبِّ اجْعَلْنِيْ مُقِيْمَ الصَّلَاةِ وَمِنْ ذُرِّيَّتِيْ رَبَّنَا وَتَقَبَّلْ دُعَاءِ',
    transliteration: 'Rabbi-j’alni muqimas-salati wa min dhurriyyati Rabbana wa taqabbal du’a’.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ကို ဆွလာသ်ကို စောင့်ထိန်းသူ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်၏ မျိုးဆက်များထဲမှလည်း ထိုသို့ဖြစ်စေတော်မူပါ။ အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်၏ ဆုတောင်းချက်ကို လက်ခံတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မိမိနှင့် မိဘများကို ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبَّنَا اغْفِرْ لِيْ وَلِوَالِدَيَّ وَلِلْمُؤْمِنِيْنَ يَوْمَ يَقُومُ الْحِسَابُ',
    transliteration: 'Rabbanaghfir li wa liwalidayya wa lil-mu’mineena yawma yaqumul-hisab.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ စာရင်းစစ်ဆေးမည့်နေ့တွင် ကျွန်ုပ်ကိုလည်းကောင်း၊ ကျွန်ုပ်၏ မိဘနှစ်ပါးကိုလည်းကောင်း၊ ယုံကြည်သူအားလုံးကိုလည်းကောင်း ခွင့်လွှတ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ကရုဏာတော်နှင့် လမ်းညွှန်မှုရရန်',
    arabic: 'رَبَّنَآ اٰتِنَا مِنْ لَّدُنْكَ رَحْمَةً وَّهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا',
    transliteration: 'Rabbana atina mil-ladunka rahmatan wa hayyi’ lana min amrina rashada.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင့်ထံတော်မှ ကရုဏာတော်ကို ပေးသနားတော်မူပြီး ကျွန်ုပ်တို့၏ ကိစ္စရပ်များတွင် မှန်ကန်သောလမ်းညွှန်မှုကို စီစဉ်ပေးတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ဖိနှိပ်မှုနှင့် မတရားမှုကို စိုးရိမ်သည့်အခါ ဒုအာ',
    arabic: 'رَبَّنَآ إِنَّنَا نَخَافُ أَنْ يَّفْرُطَ عَلَيْنَآ أَوْ أَنْ يَّطْغٰى',
    transliteration: 'Rabbana innana nakhafu an yafruta alayna aw an yatgha.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သူသည် ကျွန်ုပ်တို့အပေါ် အလျင်အမြန် ပြစ်ဒဏ်ပေးမည် သို့မဟုတ် အလွန်အကျွံ မတရားပြုမည်ကို ကျွန်ုပ်တို့ စိုးရိမ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ခွင့်လွှတ်ခြင်းနှင့် ကရုဏာတော်ရရန်',
    arabic: 'رَبَّنَآ اٰمَنَّا فَاغْفِرْ لَنَا وَارْحَمْنَا وَأَنْتَ خَيْرُ الرَّاحِمِيْنَ',
    transliteration: 'Rabbana amanna faghfir lana warhamna wa Anta khayrur-rahimeen.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ ယုံကြည်ပါပြီ။ ကျွန်ုပ်တို့ကို ခွင့်လွှတ်ပြီး ကရုဏာထားတော်မူပါ။ အရှင်သည် ကရုဏာထားတော်မူသူများအနက် အကောင်းဆုံးအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ဂျဟန္နမ်ပြစ်ဒဏ်မှ ကင်းဝေးရန်',
    arabic: 'رَبَّنَا اصْرِفْ عَنَّا عَذَابَ جَهَنَّمَ إِنَّ عَذَابَهَا كَانَ غَرَامًا إِنَّهَا سَآءَتْ مُسْتَقَرًّا وَّمُقَامًا',
    transliteration: 'Rabbanas-rif anna adhaba Jahannama inna adh abakana gharama; innaha sa’at mustaqarran wa muqama.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ဂျဟန္နမ်၏ ပြစ်ဒဏ်ကို ကျွန်ုပ်တို့ထံမှ ဖယ်ရှားတော်မူပါ။ ၎င်း၏ပြစ်ဒဏ်သည် အမြဲတည်မြဲသော ဝန်ထုပ်ဝန်ပိုး ဖြစ်ပါသည်။ အမှန်ပင် ၎င်းသည် နေထိုင်ရာအဖြစ်လည်းကောင်း၊ တည်းခိုရာအဖြစ်လည်းကောင်း အဆိုးဆုံး ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မိသားစုနှင့် သားသမီးများကို မျက်စိအေးချမ်းစရာ ဖြစ်စေရန်',
    arabic: 'رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَّاجْعَلْنَا لِلْمُتَّقِيْنَ إِمَامًا',
    transliteration: 'Rabbana hab lana min azwajina wa dhurriyyatina qurrata a’yunin waj’alna lil-muttaqeena imama.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အိမ်ထောင်ဖက်များနှင့် သားသမီးများကို မျက်စိအေးချမ်းဝမ်းမြောက်စရာ ဖြစ်စေတော်မူပါ။ ကျွန်ုပ်တို့ကိုလည်း သတိတရားရှိသူများအတွက် စံနမူနာကောင်း ဖြစ်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'အရှင်မြတ်၏ ခွင့်လွှတ်တော်မူခြင်းနှင့် ကျေးဇူးတုံ့ပြန်မှု',
    arabic: 'رَبَّنَا لَغَفُوْرٌ شَكُوْرٌ',
    transliteration: 'Rabbana la-Ghafurun Shakur.',
    meaning: 'ကျွန်ုပ်တို့၏အရှင်သည် အလွန်ခွင့်လွှတ်တော်မူပြီး ကျေးဇူးတုံ့ပြန်မှုကို လက်ခံတော်မူသောအရှင် ဖြစ်ပါသည်။ (ဤအချက်သည် ဆုတောင်းတောင်းဆိုချက်မဟုတ်ဘဲ အရှင်မြတ်၏ ဂုဏ်တော်ကို ဖော်ပြခြင်းဖြစ်ပါသည်။)',
  ),
  DuaEntry(
    title: 'နောင်တရသူများအတွက် ခွင့်လွှတ်ခြင်းရရန်',
    arabic: 'رَبَّنَا وَسِعْتَ كُلَّ شَيْءٍ رَّحْمَةً وَّعِلْمًا فَاغْفِرْ لِلَّذِيْنَ تَابُوْا وَاتَّبَعُوا سَبِيلَكَ وَقِهِمْ عَذَابَ الْجَحِيْمِ',
    transliteration: 'Rabbana wasi’ta kulla shay’in rahmatan wa ilman faghfir lilladhina tabu wattaba’u sabilaka waqihim adh abal-Jaheem, wa man taqis-sayyi’ati yawma’idhin faqad rahimtahu wa dhalika huwal-fawzul-azeem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်၏ ကရုဏာတော်နှင့် အသိပညာတော်သည် အရာခပ်သိမ်းကို လွှမ်းခြုံထားပါသည်။ ထို့ကြောင့် နောင်တရပြီး အရှင်၏လမ်းကို လိုက်နာသူများကို ခွင့်လွှတ်တော်မူပြီး ငရဲပြစ်ဒဏ်မှ ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'အဒ်န်ဥယျာဉ်တော်သို့ ဝင်ရောက်ခွင့်ရရန်',
    arabic: 'رَبَّنَا وَأَدْخِلْهُمْ جَنَّاتِ عَدْنِنِ الَّتِيْ وَعَدْتَّهُمْ وَمَنْ صَلَحَ مِنْ اٰبَآئِهِمْ وَأَزْوَاجِهِمْ وَذُرِّيَّاتِهِمْ إِنَّكَ أَنْتَ الْعَزِيْزُ الْحَكِيْمُ وَقِهِمُ السَّيِّئَاتِ وَمَنْ تَقِ السَّيِّئَاتِ يَوْمَئِذٍ فَقَدْ رَحِمْتَهٗ وَذٰلِكَ هُوَ الْفَوْزُ الْعَظِيْمُ',
    transliteration: 'Rabbana wa adkhilhum Jannati Adninillati wa’adtahum wa man salaha min aba’ihim wa azwajihim wa dhurriyyatihim innaka Antal-Azizul-Hakeem, waqihimus-sayyi’at.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ သူတို့နှင့်အတူ ဖြောင့်မတ်သူများဖြစ်သော သူတို့၏ မိဘများ၊ အိမ်ထောင်ဖက်များ၊ သားသမီးများကိုလည်း အရှင်က ကတိပြုထားသော အဒ်န်ဥယျာဉ်များသို့ ပို့ဆောင်တော်မူပါ။ အရှင်သည် အလွန်တန်ခိုးကြီးပြီး ဉာဏ်ပညာနှင့် ပြည့်စုံတော်မူသောအရှင် ဖြစ်ပါသည်။ မကောင်းမှု၏ အကျိုးဆက်များမှလည်း ကာကွယ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ပြစ်ဒဏ်ကို ဖယ်ရှားတော်မူရန်',
    arabic: 'رَبَّنَا اكْشِفْ عَنَّا الْعَذَابَ إِنَّا مُؤْمِنُوْنَ',
    transliteration: 'Rabbana-kshif anna al-adhaba inna mu’minun.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့ထံမှ ပြစ်ဒဏ်ကို ဖယ်ရှားတော်မူပါ။ အမှန်စင်စစ် ကျွန်ုပ်တို့သည် ယုံကြည်သူများ ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ယုံကြည်သူများအချင်းချင်း ခွင့်လွှတ်ပြီး မုန်းတီးမှုကင်းရန်',
    arabic: 'رَبَّنَا اغْفِرْ لَنَا وَلِإِخْوَانِنَا الَّذِيْنَ سَبَقُوْنَا بِالْإِيْمَانِ وَلَا تَجْعَلْ فِيْ قُلُوْبِنَا غِلًّا لِّلَّذِيْنَ اٰمَنُوْا',
    transliteration: 'Rabbana-ghfir lana wa li-ikhwaninalladhina sabaquna bil-imani wa la taj’al fi qulubina ghillal-lilladhina amanu; Rabbana innaka Ra’ufur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့နှင့် ကျွန်ုပ်တို့မတိုင်မီ ယုံကြည်ခဲ့ကြသော ညီအစ်ကိုမောင်နှမများကို ခွင့်လွှတ်တော်မူပါ။ ယုံကြည်သူများအပေါ် ကျွန်ုပ်တို့၏ နှလုံးသားထဲတွင် မုန်းတီးမှု မထားမိစေတော်မူပါနှင့်။ အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်သည် အလွန်ကြင်နာတော်မူပြီး ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အရှင်မြတ်၏ ကြင်နာခြင်းနှင့် ကရုဏာတော်',
    arabic: 'رَبَّنَآ إِنَّكَ رَءُوْفٌ رَّحِيْمٌ',
    transliteration: 'Rabbana innaka Ra’ufur-Raheem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အမှန်စင်စစ် အရှင်သည် အလွန်ကြင်နာတော်မူပြီး ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အရှင်မြတ်အပေါ် ယုံကြည်အားကိုးရန်',
    arabic: 'رَبَّنَا عَلَيْكَ تَوَكَّلْنَا وَإِلَيْكَ أَنَبْنَا وَإِلَيْكَ الْمَصِيْرُ',
    transliteration: 'Rabbana alayka tawakkalna wa ilayka anabna wa ilaykal-maseer.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်တစ်ပါးတည်းအပေါ် ကျွန်ုပ်တို့ ယုံကြည်အားကိုးပါသည်။ အရှင့်ထံသို့သာ ပြန်လှည့်လာကြပြီး နောက်ဆုံးပြန်ရမည့်နေရာသည်လည်း အရှင်ထံတော်ပင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မယုံကြည်သူများ၏ စမ်းသပ်မှုမှ ကင်းဝေးရန်',
    arabic: 'رَبَّنَا لَا تَجْعَلْنَا فِتْنَةً لِّلَّذِيْنَ كَفَرُوْا وَاغْفِرْ لَنَا رَبَّنَا إِنَّكَ أَنْتَ الْعَزِيْزُ الْحَكِيْمُ',
    transliteration: 'Rabbana la taj’alna fitnatal-lilladhina kafaru waghfir lana; Rabbana innaka Antal-Azizul-Hakeem.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မယုံကြည်သူများအတွက် ကျွန်ုပ်တို့ကို စမ်းသပ်မှုတစ်ခု မဖြစ်စေတော်မူပါနှင့်။ ကျွန်ုပ်တို့ကို ခွင့်လွှတ်တော်မူပါ။ အို ကျွန်ုပ်တို့၏အရှင်၊ အရှင်သည် အလွန်တန်ခိုးကြီးပြီး ဉာဏ်ပညာနှင့် ပြည့်စုံတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အလင်းရောင်ကို ပြည့်စုံစေပြီး ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبَّنَآ أَتْمِمْ لَنَا نُوْرَنَا وَاغْفِرْ لَنَا إِنَّكَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ',
    transliteration: 'Rabbana atmim lana nurana waghfir lana innaka ala kulli shay’in qadeer.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ ကျွန်ုပ်တို့၏ အလင်းရောင်ကို ပြည့်စုံစေတော်မူပြီး ကျွန်ုပ်တို့ကို ခွင့်လွှတ်တော်မူပါ။ အမှန်စင်စစ် အရှင်သည် အရာခပ်သိမ်းကို စွမ်းဆောင်နိုင်တော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),

  DuaEntry(
    title: 'မတရားသောသူများနေထိုင်ရာမှ လွတ်မြောက်ရန်',
    arabic: 'رَبَّنَا أَخْرِجْنَا مِنْ هَذِهِ الْقَرْيَةِ الظَّالِمِ أَهْلُهَا وَاجْعَلْ لَنَا مِنْ لَدُنْكَ وَلِيًّا وَاجْعَلْ لَنَا مِنْ لَدُنْكَ نَصِيرًا',
    transliteration: 'Rabbana akhrijna min hadhihil-qaryatiz-zalimi ahluha waj’al lana min ladunka waliyyan waj’al lana min ladunka nasira.',
    meaning: 'အို ကျွန်ုပ်တို့၏အရှင်၊ မတရားမှုကျူးလွန်သူများ နေထိုင်ရာ ဤမြို့မှ ကျွန်ုပ်တို့ကို ထွက်မြောက်စေတော်မူပါ။ အရှင့်ထံတော်မှ အကာအကွယ်ပေးမည့်သူနှင့် ကူညီမည့်သူကိုလည်း ခန့်ထားတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ကောင်းမြတ်သော သားသမီးရရှိရန်',
    arabic: 'رَبِّ هَبْ لِي مِنْ لَدُنْكَ ذُرِّيَّةً طَيِّبَةً إِنَّكَ سَمِيعُ الدُّعَاءِ',
    transliteration: 'Rabbi hab li min ladunka dhurriyyatan tayyibatan innaka sami’ud-du’a.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အရှင့်ထံတော်မှ ကောင်းမြတ်သော သားသမီးကို ချီးမြှင့်တော်မူပါ။ အမှန်စင်စစ် အရှင်သည် ဒုအာများကို ကြားသိတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'သားသမီးမရှိဘဲ တစ်ဦးတည်း မထားရန်',
    arabic: 'رَبِّ لَا تَذَرْنِي فَرْدًا وَأَنْتَ خَيْرُ الْوَارِثِينَ',
    transliteration: 'Rabbi la tadharni fardan wa anta khayrul-warithin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အား တစ်ဦးတည်း မထားတော်မူပါနှင့်။ အရှင်သည် အမွေဆက်ခံသူတို့အနက် အကောင်းဆုံးသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ခွင့်လွှတ်ခြင်းနှင့် ကရုဏာတော်ရရှိရန်',
    arabic: 'رَبِّ اغْفِرْ لِي وَارْحَمْنِي وَأَلْحِقْنِي بِرَحْمَتِكَ وَأَنْتَ أَرْحَمُ الرَّاحِمِينَ',
    transliteration: 'Rabbi ighfir li warhamni wa alhiqni birahmatika wa anta arhamur-rahimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ကို ခွင့်လွှတ်တော်မူပါ၊ သနားကြင်နာတော်မူပါ။ အရှင်၏ ကရုဏာတော်ဖြင့် ကျွန်ုပ်ကို လွှမ်းခြုံတော်မူပါ။ အရှင်သည် သနားကြင်နာသူတို့အနက် အကြင်နာဆုံးသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ရင်ကိုကျယ်ဝန်းစေပြီး အမှုကိစ္စများ လွယ်ကူစေရန်',
    arabic: 'رَبِّ اشْرَحْ لِي صَدْرِي وَيَسِّرْ لِي أَمْرِي وَاحْلُلْ عُقْدَةً مِنْ لِسَانِي يَفْقَهُوا قَوْلِي',
    transliteration: 'Rabbishrah li sadri wa yassir li amri wahlul ‘uqdatan min lisani yafqahu qawli.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်၏ရင်ကို ကျယ်ဝန်းစေတော်မူပါ။ ကျွန်ုပ်၏အမှုကိစ္စကို လွယ်ကူစေတော်မူပါ။ ကျွန်ုပ်၏လျှာမှ အတားအဆီးကို ဖြေလျှော့ပေးတော်မူပါ။ သို့မှသာ သူတို့သည် ကျွန်ုပ်၏စကားကို နားလည်ကြပါမည်။',
  ),
  DuaEntry(
    title: 'ပညာနှင့် ကောင်းမြတ်သူတို့အကြား ပါဝင်ခွင့်ရရန်',
    arabic: 'رَبِّ هَبْ لِي حُكْمًا وَأَلْحِقْنِي بِالصَّالِحِينَ وَاجْعَلْ لِي لِسَانَ صِدْقٍ فِي الْآخِرِينَ وَاجْعَلْنِي مِنْ وَرَثَةِ جَنَّةِ النَّعِيمِ',
    transliteration: 'Rabbi hab li hukman wa alhiqni bis-salihin waj’al li lisana sidqin fil-akhirin waj’alni min warathati jannatin-na’im.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အား ဉာဏ်ပညာချီးမြှင့်တော်မူပါ။ ကောင်းမြတ်သူများနှင့် ပူးပေါင်းစေတော်မူပါ။ နောင်လာနောက်သားတို့အကြား ကောင်းသောဂုဏ်သတင်းကို ရရှိစေတော်မူပြီး နိအ်မသ်ပြည့်ဝသော ဂျန္နသ်၏ အမွေဆက်ခံသူများထဲတွင် ပါဝင်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မသိသောအရာကို တောင်းမိခြင်းမှ ကာကွယ်ရန်',
    arabic: 'رَبِّ إِنِّي أَعُوذُ بِكَ أَنْ أَسْأَلَكَ مَا لَيْسَ لِي بِهِ عِلْمٌ وَإِلَّا تَغْفِرْ لِي وَتَرْحَمْنِي أَكُنْ مِنَ الْخَاسِرِينَ',
    transliteration: 'Rabbi inni a’udhu bika an as’alaka ma laysa li bihi ‘ilm; wa illa taghfir li wa tarhamni akun minal-khasirin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်မသိသောအရာကို အရှင့်ထံ တောင်းခံမိခြင်းမှ အရှင့်ထံ ခိုလှုံပါ၏။ အရှင်သည် ကျွန်ုပ်ကို ခွင့်မလွှတ်၊ သနားမကြင်နာပါက ကျွန်ုပ်သည် ဆုံးရှုံးသူများထဲမှ ဖြစ်သွားပါမည်။',
  ),
  DuaEntry(
    title: 'အမှန်တရားဖြင့် ဆုံးဖြတ်တော်မူရန်',
    arabic: 'رَبِّ احْكُمْ بِالْحَقِّ وَرَبُّنَا الرَّحْمَٰنُ الْمُسْتَعَانُ عَلَىٰ مَا تَصِفُونَ',
    transliteration: 'Rabbi ihkum bil-haqqi wa rabbunar-Rahmanul-musta’anu ‘ala ma tasifun.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အမှန်တရားဖြင့် ဆုံးဖြတ်တော်မူပါ။ ကျွန်ုပ်တို့၏အရှင်သည် အလွန်ကရုဏာထားတော်မူသောအရှင် ဖြစ်ပြီး သင်တို့ပြောဆိုဖော်ပြနေသောအရာများအပေါ် အကူအညီတောင်းခံရမည့်အရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မင်္ဂလာရှိသော နေရာသို့ ပို့ဆောင်တော်မူရန်',
    arabic: 'رَبِّ أَنْزِلْنِي مُنْزَلًا مُبَارَكًا وَأَنْتَ خَيْرُ الْمُنْزِلِينَ',
    transliteration: 'Rabbi anzilni munzalan mubarakan wa anta khayrul-munzilin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အား မင်္ဂလာရှိသော နေရာတွင် နေရာချထားတော်မူပါ။ အရှင်သည် နေရာချထားပေးသူတို့အနက် အကောင်းဆုံးသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မိမိနှင့် မိသားစုကို ကယ်တင်တော်မူရန်',
    arabic: 'رَبِّ نَجِّنِي وَأَهْلِي مِمَّا يَعْمَلُونَ',
    transliteration: 'Rabbi najjini wa ahli mimma ya’malun.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ သူတို့ပြုလုပ်နေကြသော အမှုများမှ ကျွန်ုပ်နှင့် ကျွန်ုပ်၏မိသားစုကို ကယ်တင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'မကောင်းမှုကျူးလွန်သူများကို မကူညီမိရန်',
    arabic: 'رَبِّ بِمَا أَنْعَمْتَ عَلَيَّ فَلَنْ أَكُونَ ظَهِيرًا لِلْمُجْرِمِينَ',
    transliteration: 'Rabbi bima an’amta ‘alayya falan akuna zahiran lil-mujrimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အရှင်သည် ကျွန်ုပ်အပေါ် ချီးမြှင့်တော်မူခဲ့သော ကျေးဇူးတော်ကြောင့် မကောင်းမှုကျူးလွန်သူများ၏ အားပေးကူညီသူ မဖြစ်တော့ပါ။',
  ),
  DuaEntry(
    title: 'အရှင်ထံမှ ကောင်းကျိုးတောင်းခံရန်',
    arabic: 'رَبِّ إِنِّي لِمَا أَنْزَلْتَ إِلَيَّ مِنْ خَيْرٍ فَقِيرٌ',
    transliteration: 'Rabbi inni lima anzalta ilayya min khayrin faqir.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အရှင်ချီးမြှင့်ပေးတော်မူမည့် မည်သည့်ကောင်းကျိုးကိုမဆို ကျွန်ုပ်သည် အလွန်လိုအပ်နေသူ ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'ကောင်းမြတ်သူများထဲမှ ပါဝင်သော သားသမီးရရှိရန်',
    arabic: 'رَبِّ هَبْ لِي مِنَ الصَّالِحِينَ',
    transliteration: 'Rabbi hab li minas-salihin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကောင်းမြတ်သူများထဲမှ သားသမီးကို ကျွန်ုပ်အား ချီးမြှင့်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ကျေးဇူးတော်ကို သိတတ်ပြီး ကောင်းမှုလုပ်နိုင်ရန်',
    arabic: 'رَبِّ أَوْزِعْنِي أَنْ أَشْكُرَ نِعْمَتَكَ الَّتِي أَنْعَمْتَ عَلَيَّ وَعَلَىٰ وَالِدَيَّ وَأَنْ أَعْمَلَ صَالِحًا تَرْضَاهُ وَأَصْلِحْ لِي فِي ذُرِّيَّتِي إِنِّي تُبْتُ إِلَيْكَ وَإِنِّي مِنَ الْمُسْلِمِينَ',
    transliteration: 'Rabbi awzi’ni an ashkura ni’mataka allati an’amta ‘alayya wa ‘ala walidayya wa an a’mala salihan tardahu wa aslih li fi dhurriyyati inni tubtu ilayka wa inni minal-muslimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်နှင့် ကျွန်ုပ်၏မိဘများအပေါ် ချီးမြှင့်တော်မူသော ကျေးဇူးတော်ကို ကျေးဇူးတင်တတ်စေရန်နှင့် အရှင်နှစ်သက်တော်မူသော ကောင်းမှုများကို ပြုလုပ်နိုင်ရန် လမ်းညွှန်တော်မူပါ။ ကျွန်ုပ်၏ သားသမီးများကိုလည်း ပြုပြင်ပေးတော်မူပါ။ ကျွန်ုပ်သည် အရှင်ထံ နောင်တရလှည့်ပြန်ပါ၏။ ကျွန်ုပ်သည် မုစ်လင်မ်တို့အနက်မှ ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မိဘနှစ်ပါးအား သနားကြင်နာတော်မူရန်',
    arabic: 'رَبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِي صَغِيرًا',
    transliteration: 'Rabbirhamhuma kama rabbayani saghira.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ငယ်စဉ်က မိဘနှစ်ပါးက ပြုစုပျိုးထောင်ခဲ့သကဲ့သို့ သူတို့နှစ်ပါးအား သနားကြင်နာတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မိဘများနှင့် ယုံကြည်သူအားလုံးကို ခွင့်လွှတ်ရန်',
    arabic: 'رَبِّ اغْفِرْ لِي وَلِوَالِدَيَّ وَلِمَنْ دَخَلَ بَيْتِيَ مُؤْمِنًا وَلِلْمُؤْمِنِينَ وَالْمُؤْمِنَاتِ وَلَا تَزِدِ الظَّالِمِينَ إِلَّا تَبَارًا',
    transliteration: 'Rabbighfir li wa liwalidayya wa liman dakhala baytiya mu’minan wa lil-mu’minina wal-mu’minati wa la tazidiz-zalimina illa tabara.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ကိုလည်းကောင်း၊ ကျွန်ုပ်၏မိဘနှစ်ပါးကိုလည်းကောင်း၊ ယုံကြည်သူအဖြစ် ကျွန်ုပ်၏အိမ်သို့ ဝင်ရောက်သူကိုလည်းကောင်း၊ မုအ်မင်န်အမျိုးသား၊ အမျိုးသမီးအားလုံးကိုလည်းကောင်း ခွင့်လွှတ်တော်မူပါ။ မတရားသူများအတွက်မူ ပျက်စီးခြင်းမှတစ်ပါး မတိုးပွားစေတော်မူပါနှင့်။',
  ),
  DuaEntry(
    title: 'မတရားသူများအုပ်စုထဲ မပါဝင်စေရန်',
    arabic: 'رَبِّ فَلَا تَجْعَلْنِي فِي الْقَوْمِ الظَّالِمِينَ',
    transliteration: 'Rabbi fala taj’alni fil-qawmiz-zalimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အား မတရားသူများအုပ်စုထဲတွင် မပါဝင်စေတော်မူပါနှင့်။',
  ),
  DuaEntry(
    title: 'ခွင့်လွှတ်ခြင်းနှင့် ကရုဏာတော် တောင်းခံရန်',
    arabic: 'رَبِّ اغْفِرْ وَارْحَمْ وَأَنْتَ خَيْرُ الرَّاحِمِينَ',
    transliteration: 'Rabbighfir warham wa anta khayrur-rahimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ခွင့်လွှတ်တော်မူပါ၊ သနားကြင်နာတော်မူပါ။ အရှင်သည် သနားကြင်နာသူတို့အနက် အကောင်းဆုံးသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'မတရားသူများထံမှ ကယ်တင်တော်မူရန်',
    arabic: 'رَبِّ نَجِّنِي مِنَ الْقَوْمِ الظَّالِمِينَ',
    transliteration: 'Rabbi najjini minal-qawmiz-zalimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ မတရားသူများအုပ်စုထံမှ ကျွန်ုပ်ကို ကယ်တင်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'မကောင်းမှုဖျက်ဆီးသူများအပေါ် အောင်မြင်စေရန်',
    arabic: 'رَبِّ انْصُرْنِي عَلَى الْقَوْمِ الْمُفْسِدِينَ',
    transliteration: 'Rabbi unsurni ‘alal-qawmil-mufsidin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ဖျက်ဆီးမကောင်းမှု ပြုလုပ်သူများအပေါ် ကျွန်ုပ်အား ကူညီအောင်မြင်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ဂျန္နသ်တွင် အိမ်တစ်လုံးရရှိရန်',
    arabic: 'رَبِّ ابْنِ لِي عِنْدَكَ بَيْتًا فِي الْجَنَّةِ',
    transliteration: 'Rabbibni li ‘indaka baytan fil-jannah.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အရှင့်အနီးတော် ဂျန္နသ်တွင် ကျွန်ုပ်အတွက် အိမ်တစ်လုံး တည်ဆောက်ပေးတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မြေကြီးပေါ်ရှိ မယုံကြည်သူများ၏ မကောင်းမှုမှ ကာကွယ်ရန်',
    arabic: 'رَبِّ لَا تَذَرْ عَلَى الْأَرْضِ مِنَ الْكَافِرِينَ دَيَّارًا',
    transliteration: 'Rabbi la tadhar ‘alal-ardi minal-kafirina dayyara.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ မြေကြီးပေါ်တွင် မယုံကြည်သူများထဲမှ တစ်ဦးတစ်ယောက်မျှ ချန်မထားတော်မူပါနှင့်။',
  ),
  DuaEntry(
    title: 'မြို့တော်ကို ဘေးကင်းစေပြီး ရုပ်တုကိုးကွယ်မှုမှ ကင်းဝေးရန်',
    arabic: 'رَبِّ اجْعَلْ هَذَا الْبَلَدَ آمِنًا وَاجْنُبْنِي وَبَنِيَّ أَنْ نَعْبُدَ الْأَصْنَامَ',
    transliteration: 'Rabbi ij’al hadhal-balada aminan wajnubni wa baniyya an na’budal-asnam.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ဤမြို့ကို ဘေးကင်းလုံခြုံစေတော်မူပါ။ ကျွန်ုပ်နှင့် ကျွန်ုပ်၏သားသမီးများကို ရုပ်တုများကို ကိုးကွယ်ခြင်းမှ ဝေးကွာစေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'ငြင်းပယ်ခံရမှုအပေါ် အကူအညီတောင်းခံရန်',
    arabic: 'رَبِّ انْصُرْنِي بِمَا كَذَّبُونِ',
    transliteration: 'Rabbi unsurni bima kadhdhabun.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ သူတို့သည် ကျွန်ုပ်အား မုသားပြောသူဟု ငြင်းပယ်ခဲ့ကြသည့်အတွက် ကျွန်ုပ်အား ကူညီတော်မူပါ။',
  ),
  DuaEntry(
    title: 'အုပ်ချုပ်ခွင့်နှင့် အာဏာတော် တောင်းခံရန်',
    arabic: 'رَبِّ اغْفِرْ لِي وَهَبْ لِي مُلْكًا لَا يَنْبَغِي لِأَحَدٍ مِنْ بَعْدِي إِنَّكَ أَنْتَ الْوَهَّابُ',
    transliteration: 'Rabbighfir li wa hab li mulkan la yanbaghi li-ahadin min ba’di innaka antal-Wahhab.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်ကို ခွင့်လွှတ်တော်မူပါ။ ကျွန်ုပ်နောက်တွင် မည်သူမျှ မရရှိနိုင်သော အုပ်ချုပ်ခွင့်ကိုလည်း ချီးမြှင့်တော်မူပါ။ အမှန်စင်စစ် အရှင်သည် အလွန်ပေးကမ်းတော်မူသောအရှင် ဖြစ်ပါသည်။',
  ),
  DuaEntry(
    title: 'အပြစ်ခွင့်လွှတ်တော်မူရန်',
    arabic: 'اللَّهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّي',
    transliteration: 'Allahumma innaka afuwwun tuhibbul-afwa fafu anni.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အမှန်စင်စစ် အရှင်သည် အပြစ်များကို အလွန်ခွင့်လွှတ်တော်မူသောအရှင် ဖြစ်ပါသည်။ ခွင့်လွှတ်ခြင်းကို နှစ်သက်တော်မူသောအရှင် ဖြစ်ပါသဖြင့် ကျွန်ုပ်ကို ခွင့်လွှတ်တော်မူပါ။',
  ),
  DuaEntry(
    title: 'ဂျန္နသ် ဖိရ်ဒေါ့စ်ရရှိရန်နှင့် ငရဲမီးမှ ကင်းဝေးရန်',
    arabic: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ جَنَّةَ الْفِرْدَوْسِ وَأَعُوذُ بِكَ مِنَ النَّارِ',
    transliteration: 'Allahumma inni as’aluka Jannatal-Firdawsi wa a’udhu bika minan-nar.',
    meaning: 'အို အလ္လာဟ်အရှင်၊ အရှင့်ထံတော်မှ ဂျန္နသ် ဖိရ်ဒေါ့စ်ကို တောင်းခံပါ၏။ ငရဲမီးမှလည်း အရှင်ထံ ခိုလှုံပါ၏။',
  ),
  DuaEntry(
    title: 'ဒုက္ခဆင်းရဲမှ သက်သာခွင့်ရရန်',
    arabic: 'رَبِّ إِنِّي مَسَّنِيَ الضُّرُّ وَأَنْتَ أَرْحَمُ الرَّاحِمِينَ',
    transliteration: 'Rabbi inni massaniyad-durru wa anta arhamur-rahimin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အမှန်စင်စစ် ကျွန်ုပ်အား ဒုက္ခဆင်းရဲတစ်ခု သက်ရောက်လျက်ရှိပါသည်။ အရှင်သည် သနားကြင်နာသူတို့အနက် အကြင်နာဆုံးသောအရှင် ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    title: 'အလ္လာဟ်အရှင်အား ချီးမွမ်းကျေးဇူးတင်ရန်',
    arabic: 'الْحَمْدُ لِلَّهِ الَّذِي فَضَّلَنَا عَلَىٰ كَثِيرٍ مِّنْ عِبَادِهِ الْمُؤْمِنِينَ',
    transliteration: 'Alhamdu lillahil-ladhi faddalana ‘ala kathirin min ‘ibadihil-mu’minin.',
    meaning: 'မိမိ၏ မုအ်မင်န်ကျွန်များစွာထက် ကျွန်ုပ်တို့အား ထူးမြတ်စေတော်မူသော အလ္လာဟ်အရှင်အား ချီးမွမ်းထောပနာပြုပါ၏။',
  ),
  DuaEntry(
    title: 'အန္တရာယ်နှင့် မတရားမှုမှ ကာကွယ်ပေးရန်',
    arabic: 'قَالَا رَبَّنَا إِنَّنَا نَخَافُ أَن يَفْرُطَ عَلَيْنَا أَوْ أَن يَطْغَىٰ',
    transliteration: 'Qala rabbana innana nakhafu an yafruta ‘alayna aw an yatgha.',
    meaning: 'ထိုသူနှစ်ဦးက “အို ကျွန်ုပ်တို့၏အရှင်၊ သူသည် ကျွန်ုပ်တို့အပေါ် အလွန်အကျွံ ပြုမူမည်ကိုလည်းကောင်း၊ ကျူးလွန်ကျော်လွန်မည်ကိုလည်းကောင်း ကျွန်ုပ်တို့ စိုးရိမ်ကြပါသည်” ဟု လျှောက်ထားခဲ့ကြသည်။',
  ),
  DuaEntry(
    title: 'ကိုးကွယ်မှုအားလုံးကို အလ္လာဟ်အတွက်သာ ရည်စူးရန်',
    arabic: 'إِنَّ صَلَاتِي وَنُسُكِي وَمَحْيَايَ وَمَمَاتِي لِلَّهِ رَبِّ الْعَالَمِينَ ۝١٦٢ لَا شَرِيكَ لَهُ وَبِذَٰلِكَ أُمِرْتُ وَأَنَا أَوَّلُ الْمُسْلِمِينَ ۝١٦٣',
    transliteration: 'Inna salati wa nusuki wa mahyaya wa mamati lillahi rabbil-‘alamin. La sharika lahu wa bidhalika umirtu wa ana awwalul-muslimin.',
    meaning: 'ဧကန်စင်စစ် ကျွန်ုပ်၏ ဆွလာသ်၊ ကိုးကွယ်ဆည်းကပ်မှုများ၊ ကျွန်ုပ်၏ အသက်ရှင်ခြင်းနှင့် သေဆုံးခြင်းတို့အားလုံးသည် စကြဝဠာအပေါင်းတို့၏ အရှင် အလ္လာဟ်အတွက်သာ ဖြစ်ပါသည်။ အရှင်၌ မည်သည့်အဖက်မျှ မရှိပါ။ ထိုအတိုင်းပင် ကျွန်ုပ်အား အမိန့်ပေးတော်မူခဲ့ပြီး ကျွန်ုပ်သည် မုစ်လင်မ်တို့အနက် ပထမဦးဆုံးသောသူ ဖြစ်ပါသည်။',
  ),


  DuaEntry(
    title: 'နောင်တမလွန်ဘဝတွင် ဖြောင့်မတ်သူများနှင့် ပေါင်းစည်းရန်',
    arabic: 'فَاطِرَ السَّمٰوٰتِ وَالْأَرْضِ أَنْتَ وَلِيِّيْ فِيْ الدُّنْيَا وَالْآخِرَةِ، تَوَفَّنِيْ مُسْلِمًا وَأَلْحِقْنِيْ بِالصَّالِحِيْنَ',
    transliteration: 'Fatiras-samawati wal-ard, anta waliyyi fid-dunya wal-akhirah, tawaffani musliman wa alhiqni bis-salihin.',
    meaning: 'မိုးကောင်းကင်များနှင့် မြေကြီးကို ဖန်ဆင်းတော်မူသောအရှင်၊ အရှင်သည် ဤလောကနှင့် နောင်တမလွန်ဘဝ၌ ကျွန်ုပ်၏ အုပ်ထိန်းသူ ဖြစ်တော်မူပါသည်။ ကျွန်ုပ်အား မုစ်လင်မ်အဖြစ် အသက်ဆုံးစေတော်မူပြီး ဖြောင့်မတ်သူများနှင့် ပေါင်းစည်းပေးတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မကောင်းမှု၏ လှည့်ဖြားမှုမှ ကာကွယ်ရန်',
    arabic: 'رَبِّ السِّجْنُ أَحَبُّ إِلَيَّ مِمَّا يَدْعُوْنَنِيْ إِلَيْهِ وَإِلَّا تَصْرِفْ عَنِّيْ كَيْدَهُنَّ أَصْبُ إِلَيْهِنَّ وَأَكُنْ مِنَ الْجَاهِلِيْنَ',
    transliteration: 'Rabbis-sijnu ahabbu ilayya mimma yad‘unani ilayhi wa illa tasrif ‘anni kaydahunna asbu ilayhinna wa akun minal-jahilin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ သူတို့က ကျွန်ုပ်အား ဖိတ်ခေါ်နေသောအရာထက် ထောင်ဒဏ်ခံရခြင်းသည် ကျွန်ုပ်အတွက် ပို၍နှစ်သက်ဖွယ်ကောင်းပါသည်။ အရှင်သည် သူတို့၏ လှည့်ဖြားမှုကို ကျွန်ုပ်ထံမှ မဖယ်ရှားပေးပါက ကျွန်ုပ်သည် သူတို့ဘက်သို့ ယိမ်းယိုင်သွားပြီး အသိဉာဏ်မဲ့သူများထဲမှ ဖြစ်သွားနိုင်ပါသည်။',
  ),
  DuaEntry(
    title: 'ဝမ်းနည်းပူဆွေးမှုကို အလ္လာဟ်အရှင်ထံ တင်ပြရန်',
    arabic: 'إِنَّمَا أَشْكُوْ بَثِّيْ وَحُزْنِيْ إِلَى اللّٰهِ',
    transliteration: 'Innama ashku baththi wa huzni ilallah.',
    meaning: 'ကျွန်ုပ်၏ ပူဆွေးသောကနှင့် ဝမ်းနည်းမှုကို အလ္လာဟ်အရှင်ထံတော်သို့သာ တင်ပြပါသည်။',
  ),
  DuaEntry(
    title: 'အရှင်မြတ်အပေါ် ယုံကြည်အားကိုးရန်',
    arabic: 'إِنِّيْ تَوَكَّلْتُ عَلَى اللّٰهِ رَبِّيْ وَرَبِّكُمْ',
    transliteration: 'Inni tawakkaltu ‘alallahi rabbi wa rabbikum.',
    meaning: 'ဧကန်စင်စစ် ကျွန်ုပ်သည် ကျွန်ုပ်၏အရှင်နှင့် သင်တို့၏အရှင်ဖြစ်တော်မူသော အလ္လာဟ်အရှင်အပေါ် ယုံကြည်အားကိုးထားပါသည်။',
  ),
  DuaEntry(
    title: 'အကောင်းဆုံးစောင့်ရှောက်မှုကို တောင်းခံရန်',
    arabic: 'فَاللّٰهُ خَيْرٌ حَافِظًا وَهُوَ أَرْحَمُ الرَّاحِمِيْنَ',
    transliteration: 'Fallahu khayrun hafizan wa huwa arhamur-rahimin.',
    meaning: 'သို့ဖြစ်၍ အလ္လာဟ်အရှင်သည် အကောင်းဆုံးစောင့်ရှောက်တော်မူသောအရှင် ဖြစ်ပြီး သနားကြင်နာသူတို့အနက် အကြင်နာဆုံးသောအရှင်လည်း ဖြစ်တော်မူပါသည်။',
  ),
  DuaEntry(
    title: 'ကျေးဇူးတော်ကို အသိအမှတ်ပြုပြီး ဖြောင့်မတ်သူများထဲ ဝင်ရောက်ရန်',
    arabic: 'رَبِّ أَوْزِعْنِيْ أَنْ أَشْكُرَ نِعْمَتَكَ الَّتِيْ أَنْعَمْتَ عَلَيَّ وَعَلَى وَالِدَيَّ وَأَنْ أَعْمَلَ صَالِحًا تَرْضَاهُ وَأَدْخِلْنِيْ بِرَحْمَتِكَ فِيْ عِبَادِكَ الصَّالِحِيْنَ',
    transliteration: 'Rabbi awzi‘ni an ashkura ni‘matakallati an‘amta ‘alayya wa ‘ala walidayya wa an a‘mala salihan tardahu wa adkhilni birahmatika fi ‘ibadikas-salihin.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ အရှင်သည် ကျွန်ုပ်နှင့် ကျွန်ုပ်၏မိဘများအပေါ် ပေးသနားတော်မူခဲ့သော ကျေးဇူးတော်ကို ကျေးဇူးတင်နိုင်ရန်၊ အရှင်နှစ်သက်တော်မူသော ကောင်းမှုကို ပြုလုပ်နိုင်ရန် ကျွန်ုပ်အား လမ်းညွှန်တော်မူပါ။ အရှင်၏ ကရုဏာတော်ဖြင့် ကျွန်ုပ်အား ဖြောင့်မတ်သော ကျွန်များထဲသို့ ဝင်ရောက်စေတော်မူပါ။',
  ),
  DuaEntry(
    title: 'မိဘများနှင့် ယုံကြည်သူများအတွက် ခွင့်လွှတ်တော်မူရန်',
    arabic: 'رَبِّ اغْفِرْ لِيْ وَلِوَالِدَيَّ وَلِمَنْ دَخَلَ بَيْتِيَ مُؤْمِنًا وَلِلْمُؤْمِنِيْنَ وَالْمُؤْمِنَاتِ',
    transliteration: 'Rabbighfir li wa liwalidayya wa liman dakhala baytiya mu’minan wa lil-mu’minina wal-mu’minat.',
    meaning: 'အို ကျွန်ုပ်၏အရှင်၊ ကျွန်ုပ်အားလည်းကောင်း၊ ကျွန်ုပ်၏မိဘများအားလည်းကောင်း၊ ယုံကြည်သူအဖြစ် ကျွန်ုပ်၏အိမ်ထဲသို့ ဝင်ရောက်လာသူအားလည်းကောင်း၊ မုအ်မင်န်အမျိုးသားများနှင့် မုအ်မင်န်အမျိုးသမီးများအားလုံးကိုလည်းကောင်း ခွင့်လွှတ်တော်မူပါ။',
  ),
];


const List<String> _hadithMasnoonTitles = [
  'တစ်ပါးတည်းသော အလ္လာဟ်အရှင်ထံ တောင်းခံသော ဒုအာ',
  'အလွန်ပေးကမ်းတော်မူသော အရှင်ထံ တောင်းခံသော ဒုအာ',
  'လမ်းမှန်၊ သက္ကဝါနှင့် စင်ကြယ်မှုအတွက် ဒုအာ',
  'လောကီနှင့် နောင်တမလွန်ဘဝ ဘေးကင်းမှုအတွက် ဒုအာ',
  'သာသနာ၊ မိသားစုနှင့် ဥစ္စာအတွက် ဘေးကင်းမှု ဒုအာ',
  'စိုးရိမ်မှု၊ ဝမ်းနည်းမှုနှင့် အကြွေးမှ ခိုလှုံရန် ဒုအာ',
  'စိတ်ဝိညာဉ်ကို သန့်စင်စေဖို့ ဒုအာ',
  'အကျိုးမရှိသော ပညာမှ ခိုလှုံရန် ဒုအာ',
  'နှလုံးသားကို သာသနာပေါ် တည်မြဲစေဖို့ ဒုအာ',
  'နှလုံးသားများကို နာခံမှုဘက် ဦးတည်စေဖို့ ဒုအာ',
  'ဇိကိရ်၊ ကျေးဇူးတင်မှုနှင့် ဝတ်ပြုမှုအတွက် ဒုအာ',
  'လမ်းမှန်နှင့် မှန်ကန်မှုအတွက် ဒုအာ',
  'အပြစ်အားလုံး ခွင့်လွှတ်ရန် ဒုအာ',
  'နောင်တလက်ခံရန် ဒုအာ',
  'ခွင့်လွှတ်မှု၊ ကရုဏာနှင့် ရိက္ခာအတွက် ဒုအာ',
  'ဂျန္နသ်တောင်းခံပြီး ငရဲမီးမှ ခိုလှုံရန် ဒုအာ',
  'ကဗရ်ပြစ်ဒဏ်နှင့် ဒဂျ်ဂျာလ်၏ စမ်းသပ်မှုမှ ခိုလှုံရန် ဒုအာ',
  'မိမိလုပ်ရပ်များ၏ မကောင်းမှုမှ ခိုလှုံရန် ဒုအာ',
  'ကျေးဇူးတော် ပျောက်ကွယ်ခြင်းမှ ခိုလှုံရန် ဒုအာ',
  'ပြင်းထန်သော စမ်းသပ်မှုများမှ ခိုလှုံရန် ဒုအာ',
  'ဆိုးရွားသော ရောဂါများမှ ခိုလှုံရန် ဒုအာ',
  'နား၊ မျက်စိ၊ လျှာနှင့် နှလုံးသား၏ မကောင်းမှုမှ ခိုလှုံရန် ဒုအာ',
  'အကျိုးရှိသော ပညာနှင့် ကောင်းမွန်သော ရိက္ခာအတွက် ဒုအာ',
  'ပညာတိုးပွားစေဖို့ ဒုအာ',
  'အလ္လာဟ်အရှင်၏ ချစ်ခြင်းကို တောင်းခံသော ဒုအာ',
  'အရေးကိစ္စများတွင် တည်ကြည်စေဖို့ ဒုအာ',
  'ကောင်းမှုများ ပြုလုပ်နိုင်စေဖို့ ဒုအာ',
  'မကောင်းသော ကိုယ်ကျင့်တရားများမှ ခိုလှုံရန် ဒုအာ',
  'အားနည်းမှုနှင့် ပျင်းရိမှုမှ ခိုလှုံရန် ဒုအာ',
  'အသက်ရှင်ခြင်းနှင့် သေဆုံးခြင်း၏ စမ်းသပ်မှုမှ ခိုလှုံရန် ဒုအာ',
  'အရှင်၏ အမျက်တော်မှ ခိုလှုံရန် ဒုအာ',
  'အရှင်ထံ အညံ့ခံယုံကြည်အားကိုးသော ဒုအာ',
  'ကောင်းကျိုးအားလုံးကို တောင်းခံသော ဒုအာ',
  'မကောင်းမှုအားလုံးမှ ခိုလှုံသော ဒုအာ',
  'သာသနာ၊ လောကီနှင့် နောင်တမလွန်ဘဝ ပြုပြင်ပေးရန် ဒုအာ',
  'အရေးကိစ္စအားလုံး ပြုပြင်ပေးရန် ဒုအာ',
  'ဟလာလ်ရိက္ခာဖြင့် လုံလောက်စေဖို့ ဒုအာ',
  'အမြဲတည်မြဲသော ဘေးကင်းချမ်းသာမှုအတွက် ဒုအာ',
  'နှလုံးသားနှင့် ကိုယ်ခန္ဓာအတွက် အလင်းရောင် ဒုအာ',
  'စိုင်ယိဒ်ဒုလ် အစ်စ်တိဂ်ဖာရ်',
];
const List<String> _hadithMasnoonCategories = [
  'ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဘေးကင်းရေးနှင့် ကာကွယ်မှု',
  'စိတ်ပူပန်မှုနှင့် အခက်အခဲ','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား','ပညာနှင့် သင်ယူမှု','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား',
  'ဝတ်ပြုခြင်းနှင့် ဇိကိရ်','ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','ခွင့်လွှတ်ခြင်းနှင့် နောင်တ','ခွင့်လွှတ်ခြင်းနှင့် နောင်တ','ရိက္ခာနှင့် ကောင်းကျိုး',
  'နောင်တမလွန်ဘဝ','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','စိတ်ပူပန်မှုနှင့် အခက်အခဲ',
  'ကျန်းမာရေး','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ပညာနှင့် သင်ယူမှု','ပညာနှင့် သင်ယူမှု','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား',
  'ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား','နှလုံးသားနှင့် ကိုယ်ကျင့်တရား','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဘေးကင်းရေးနှင့် ကာကွယ်မှု',
  'ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ယုံကြည်ခြင်းနှင့် လမ်းညွှန်မှု','ရိက္ခာနှင့် ကောင်းကျိုး','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဘဝအထွေထွေ',
  'စိတ်ပူပန်မှုနှင့် အခက်အခဲ','ရိက္ခာနှင့် ကောင်းကျိုး','ဘေးကင်းရေးနှင့် ကာကွယ်မှု','ဝတ်ပြုခြင်းနှင့် ဇိကိရ်','ခွင့်လွှတ်ခြင်းနှင့် နောင်တ',
];
String _categoryForBaseMasnoon(String title) {
  if (title.contains('စား') || title.contains('အစား')) return 'စားသောက်ခြင်း';
  if (title.contains('အိပ်ရာ')) return 'အိပ်စက်ခြင်းနှင့် နိုးထခြင်း';
  if (title.contains('အိမ်သာ') || title.contains('အိမ်သို့') || title.contains('အိမ်မှ')) return 'အိမ်နှင့် နေ့စဉ်ဘဝ';
  if (title.contains('ဗလီ') || title.contains('အဇာန်')) return 'ဗလီနှင့် နမားဇ်';
  if (title.contains('ယာဉ်')) return 'ခရီးသွားခြင်း';
  if (title.contains('မိုး')) return 'ရာသီဥတု';
  if (title.contains('နှာချေ')) return 'တွေ့ဆုံဆက်ဆံရေး';
  if (title.contains('အဝတ်')) return 'အဝတ်အစား';
  return 'နေ့စဉ်ဘဝ';
}

// 21 existing daily supplications + 40 existing hadith supplications + 9
// additional Hisn al-Muslim supplications = exactly 70 entries.
final List<DuaEntry> masnoonDuas = [
  DuaEntry(
    id: "01_eating_drinking_01",
    title: "အစာမစားမီ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "بِسْمِ اللّٰهِ وَعَلَى بَرَكَةِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_02",
    title: "အစာစားနေစဉ် အစ၌ ဖတ်ရန်မေ့သွားလျှင် ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "بِسْمِ اللّٰهِ أَوَّلَهُ وَآخِرَهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_03",
    title: "အစာစားပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ أَطْعَمَنَا وَسَقَانَا وَجَعَلَنَا مُسْلِمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_04",
    title: "ရေသောက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "بِسْمِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_05",
    title: "ရေသောက်ပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_06",
    title: "နို့သောက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ بَارِكْ لَنَا فِيْهِ وَزِدْنَا مِنْهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_07",
    title: "အခြားသူအိမ်၌ အစာစားပြီးလျှင် ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ بَارِكْ لَهُمْ فِيْمَا رَزَقْتَهُمْ وَاغْفِرْ لَهُمْ وَارْحَمْهُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_08",
    title: "စားပွဲခင်း (ဒတ်စ်သရ်ခါန်) သိမ်းသောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ حَمْدًا كَثِيْرًا طَيِّبًا مُبَارَكًا فِيْهِ غَيْرَ مَكْفِيٍّ وَلَا مُوَدَّعٍ وَلَا مُسْتَغْنًى عَنْهُ رَبَّنَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_09",
    title: "သူတစ်ပါးအိမ်တွင် ထမင်းစား/ရေသောက်ပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ أَطْعِمْ مَنْ أَطْعَمَنِيْ وَاسْقِ مَنْ سَقَانِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_10",
    title: "ဖိတ်ကျွေးသူ (အထူးသဖြင့် အိဖ်သာရ်) အတွက် ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "أَفْطَرَ عِنْدَكُمُ الصَّائِمُوْنَ وَأَكَلَ طَعَامَكُمُ الْأَبْرَارُ وَصَلَّتْ عَلَيْكُمُ الْمَلَائِكَةُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_11",
    title: "သစ်သီးအသစ် (ရာသီဦးသီးနှံ) မြင်/စားသောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ بَارِكْ لَنَا فِيْ ثَمَرِنَا وَبَارِكْ لَنَا فِيْ مَدِيْنَتِنَا وَبَارِكْ لَنَا فِيْ صَاعِنَا وَبَارِكْ لَنَا فِيْ مُدِّنَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_12",
    title: "ရာသီပေါ် သစ်သီးအသစ်ကို မြင်/စားသောအခါ နောက်ထပ် ဖတ်လေ့ရှိသည့် ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ كَمَا أَرَيْتَنَا أَوَّلَهُ فَأَرِنَا آخِرَهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "01_eating_drinking_13",
    title: "ဇမ်ဇမ်ရေ သောက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "စားခြင်းသောက်ခြင်း",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ عِلْمًا نَافِعًا وَرِزْقًا وَاسِعًا وَشِفَاءً مِنْ كُلِّ دَاءٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_05",
    title: "ကောင်းသတင်းကြားလျှင် ဖတ်ရန်ဒုအာ",
    category: "နေ့စဉ်အခြေအနေများ",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ بِنِعْمَتِهِ تَتِمُّ الصَّالِحَاتُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_06",
    title: "ဆိုးသတင်းကြားလျှင် ဖတ်ရန်ဒုအာ",
    category: "နေ့စဉ်အခြေအနေများ",
    arabic: "إِنَّا لِلّٰهِ وَإِنَّا إِلَيْهِ رَاجِعُوْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_08",
    title: "ဒေါသထွက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "နေ့စဉ်အခြေအနေများ",
    arabic: "أَعُوْذُ بِاللّٰهِ مِنَ الشَّيْطَانِ الرَّجِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_13",
    title: "ပစ္စည်းတစ်ခုခု ပျောက်ဆုံးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "နေ့စဉ်အခြေအနေများ",
    arabic: "اللّٰهُمَّ رَادَّ الضَّالَّةِ وَهَادِيَ الضَّلَالَةِ أَنْتَ تَهْدِيْ مِنَ الضَّلَالَةِ اُرْدُدْ عَلَيَّ ضَالَّتِيْ بِقُدْرَتِكَ وَسُلْطَانِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_14",
    title: "မိမိကိုယ်ကိုယ် နာကျင်ကိုက်ခဲလျှင် ဖတ်ရန်ဒုအာ (နာကျင်သည့်နေရာပေါ် လက်တင်၍)",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "بِسْمِ اللّٰهِ (٣x) — أَعُوْذُ بِاللّٰهِ وَقُدْرَتِهِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ (٧x)",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_15",
    title: "လူမမာထံ သတင်းမေးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "لَا بَأْسَ طَهُوْرٌ إِنْ شَاءَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_16",
    title: "လူမမာထံ သွားသောအခါ အရှင်မြတ်ထံ ကျန်းမာရေးတောင်းရန် (၇ ကြိမ်)",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "أَسْأَلُ اللّٰهَ الْعَظِيْمَ رَبَّ الْعَرْشِ الْعَظِيْمِ أَنْ يَشْفِيَكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_17",
    title: "လူမမာအား အမြန်ကျန်းမာစေရန် ဆုတောင်းပေးရန် (တိုတို)",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "شَفَاكَ اللّٰهُ شِفَاءً عَاجِلًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_18",
    title: "လူမမာ၏ နာကျင်မှုအတွက် အရှင်မြတ်ထံ ကျန်းမာရေးတောင်းရန်",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "اللّٰهُمَّ اشْفِ عَبْدَكَ يَنْكَأُ لَكَ عَدُوًّا أَوْ يَمْشِيْ لَكَ إِلَى صَلَاةٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_19",
    title: "မိမိကိုယ်တိုင် နေမကောင်း/ကိုယ်လက်မအီမသာဖြစ်လျှင် ဖတ်ရန် (၃ ကြိမ်)",
    category: "ကျန်းမာရေးနှင့် လူမမာ",
    arabic: "اللّٰهُمَّ عَافِنِيْ فِيْ بَدَنِيْ، اللّٰهُمَّ عَافِنِيْ فِيْ سَمْعِيْ، اللّٰهُمَّ عَافِنِيْ فِيْ بَصَرِيْ، لَا إِلٰهَ إِلَّا أَنْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_03",
    title: "အခက်အခဲကြုံတွေ့ရသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "اللّٰهُمَّ لَا سَهْلَ إِلَّا مَا جَعَلْتَهُ سَهْلًا وَأَنْتَ تَجْعَلُ الْحَزْنَ إِذَا شِئْتَ سَهْلًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_04",
    title: "စိုးရိမ်ပူပန်မှု/ဝမ်းနည်းမှု ကြုံလျှင် ဖတ်ရန်ဒုအာ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَعُوْذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_09",
    title: "အပူအပင်/ဘေးဒုက္ခ ကြုံတွေ့ရသောအခါ (ဒုအာ ယူနွတ်စ်)",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "لَا إِلٰهَ إِلَّا أَنْتَ سُبْحَانَكَ إِنِّيْ كُنْتُ مِنَ الظَّالِمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_11",
    title: "ဒုက္ခရောက်နေသူကို မြင်သောအခါ (စိတ်ထဲမှ တိုးတိုးဖတ်ရန်)",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ عَافَانِيْ مِمَّا ابْتَلَاكَ بِهِ وَفَضَّلَنِيْ عَلَى كَثِيْرٍ مِمَّنْ خَلَقَ تَفْضِيْلًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_12",
    title: "မကောင်းသော အတိတ်နိမိတ်/သံသယ ဝင်သောအခါ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "اللّٰهُمَّ لَا طَيْرَ إِلَّا طَيْرُكَ وَلَا خَيْرَ إِلَّا خَيْرُكَ وَلَا إِلٰهَ غَيْرُكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_21",
    title: "ခေါင်းမာ/ကြောက်ရွံ့မှု ရှိသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "اللّٰهُمَّ إِنَّا نَجْعَلُكَ فِيْ نُحُوْرِهِمْ وَنَعُوْذُ بِكَ مِنْ شُرُوْرِهِمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_24",
    title: "မနှစ်မြို့ဖွယ် / မိမိမကြိုက်သည့် အခြေအနေ ကြုံတွေ့ရသောအခါ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "الْحَمْدُ لِلّٰهِ عَلَى كُلِّ حَالٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_25",
    title: "မိမိမျှော်လင့်သလို ဖြစ်မလာဘဲ ဆုံးရှုံး/မကြိုက်သည့်အရာ ဖြစ်သွားသောအခါ",
    category: "အခက်အခဲနှင့် ဘေးအန္တရာယ်",
    arabic: "قَدَّرَ اللّٰهُ وَمَا شَاءَ فَعَلَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_01",
    title: "အိမ်သာထဲ အဝင် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ إِنِّيْ أَعُوْذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_02",
    title: "အိမ်သာမှ အထွက် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "غُفْرَانَكَ، الْحَمْدُ لِلّٰهِ الَّذِيْ أَذْهَبَ عَنِّي الْأَذَى وَعَافَانِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_03",
    title: "အိမ်ထဲ အဝင် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَ الْمَوْلِجِ وَخَيْرَ الْمَخْرَجِ بِسْمِ اللّٰهِ وَلَجْنَا وَبِسْمِ اللّٰهِ خَرَجْنَا وَعَلَى اللّٰهِ رَبِّنَا تَوَكَّلْنَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_04",
    title: "မိမိအိမ်သို့ ဝင်ပြီးနောက် (အိမ်၌ လူမရှိလျှင်) စလာမ်ပေးရန်",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "السَّلَامُ عَلَيْنَا وَعَلَى عِبَادِ اللّٰهِ الصَّالِحِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_05",
    title: "အိမ်မှ အထွက် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "بِسْمِ اللّٰهِ تَوَكَّلْتُ عَلَى اللّٰهِ وَلَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_06",
    title: "ဗလီထဲ အဝင် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ افْتَحْ لِيْ أَبْوَابَ رَحْمَتِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_07",
    title: "ဗလီမှ အထွက် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ مِنْ فَضْلِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_08",
    title: "ဗလီသို့ သွားသောလမ်းတွင် ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ اجْعَلْ فِيْ قَلْبِيْ نُوْرًا وَفِيْ لِسَانِيْ نُوْرًا وَفِيْ سَمْعِيْ نُوْرًا وَفِيْ بَصَرِيْ نُوْرًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_10",
    title: "မြို့/ရွာ အသစ်တစ်ခုသို့ ဝင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "اللّٰهُمَّ رَبَّ السَّمٰوٰتِ السَّبْعِ وَمَا أَظْلَلْنَ وَرَبَّ الْأَرَضِيْنَ السَّبْعِ وَمَا أَقْلَلْنَ وَرَبَّ الشَّيَاطِيْنِ وَمَا أَضْلَلْنَ وَرَبَّ الرِّيَاحِ وَمَا ذَرَيْنَ أَسْأَلُكَ خَيْرَ هٰذِهِ الْقَرْيَةِ وَخَيْرَ أَهْلِهَا وَخَيْرَ مَا فِيْهَا وَأَعُوْذُ بِكَ مِنْ شَرِّهَا وَشَرِّ أَهْلِهَا وَشَرِّ مَا فِيْهَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_11",
    title: "အိမ်သစ် / နေရာသစ် / ဆိုင်သစ် ပြောင်းရွှေ့ဝင်ရောက်သောအခါ (23:29)",
    category: "ဝင်ခြင်း၊ ထွက်ခြင်း",
    arabic: "رَبِّ أَنْزِلْنِيْ مُنْزَلًا مُبَارَكًا وَأَنْتَ خَيْرُ الْمُنْزِلِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_01",
    title: "အိပ်ရာဝင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "اللّٰهُمَّ بِاسْمِكَ أَمُوْتُ وَأَحْيَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_02",
    title: "အိပ်ရာမဝင်မီ အသက်အပ်နှံသည့် ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "بِاسْمِكَ رَبِّيْ وَضَعْتُ جَنْبِيْ وَبِكَ أَرْفَعُهُ فَإِنْ أَمْسَكْتَ نَفْسِيْ فَارْحَمْهَا وَإِنْ أَرْسَلْتَهَا فَاحْفَظْهَا بِمَا تَحْفَظُ بِهِ عِبَادَكَ الصَّالِحِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_03",
    title: "အိပ်ရာမှ နိုးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُوْرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_04",
    title: "အိပ်မက်ကောင်းမြင်လျှင် ဖတ်ရန်ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_05",
    title: "အိပ်မက်ဆိုးမြင်၍ လန့်နိုးလျှင် ဖတ်ရန်ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "أَعُوْذُ بِاللّٰهِ مِنَ الشَّيْطَانِ الرَّجِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_06",
    title: "အိပ်မက်ဆိုး၏ အန္တရာယ်မှ ကာကွယ်မှုတောင်းရန် (၃ ကြိမ်)",
    category: "အိပ်စက်ခြင်း",
    arabic: "أَعُوْذُ بِاللّٰهِ مِنْ شَرِّهَا وَمِنْ شَرِّ الشَّيْطَانِ الرَّجِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_07",
    title: "အိပ်မပျော်သောအခါ / ကြောက်လန့်နိုးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အိပ်စက်ခြင်း",
    arabic: "أَعُوْذُ بِكَلِمَاتِ اللّٰهِ التَّامَّاتِ مِنْ غَضَبِهِ وَعِقَابِهِ وَشَرِّ عِبَادِهِ وَمِنْ هَمَزَاتِ الشَّيَاطِيْنِ وَأَنْ يَحْضُرُوْنِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "04_sleep_waking_08",
    title: "ညဘက် အိပ်ရာပေါ် ဟိုဘက်ဒီဘက် လူးလှိမ့်နိုးသောအခါ",
    category: "အိပ်စက်ခြင်း",
    arabic: "لَا إِلٰهَ إِلَّا اللّٰهُ الْوَاحِدُ الْقَهَّارُ رَبُّ السَّمٰوٰتِ وَالْأَرْضِ وَمَا بَيْنَهُمَا الْعَزِيْزُ الْغَفَّارُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_01",
    title: "မှန်ကြည့်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "اللّٰهُمَّ أَنْتَ حَسَّنْتَ خَلْقِيْ فَحَسِّنْ خُلُقِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "05_clothing_01",
    title: "အဝတ်အစားဝတ်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ كَسَانِيْ هٰذَا وَرَزَقَنِيْهِ مِنْ غَيْرِ حَوْلٍ مِنِّيْ وَلَا قُوَّةٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "05_clothing_02",
    title: "အဝတ်အစားအသစ် ဝတ်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ كَسَانِيْ مَا أُوَارِيْ بِهِ عَوْرَتِيْ وَأَتَجَمَّلُ بِهِ فِيْ حَيَاتِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "05_clothing_03",
    title: "အဝတ်အစားချွတ်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "بِسْمِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "05_clothing_04",
    title: "သူတစ်ပါး အဝတ်အစားအသစ် ဝတ်သည်ကို မြင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "تُبْلِيْ وَيُخْلِفُ اللّٰهُ تَعَالَى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "05_clothing_05",
    title: "အဝတ်အစားအသစ် ဝတ်သူအတွက် နောက်ထပ် ဆုပေးရန်",
    category: "အဝတ်အစားနှင့် မှန်ကြည့်ခြင်း",
    arabic: "اِلْبَسْ جَدِيْدًا وَعِشْ حَمِيْدًا وَمُتْ شَهِيْدًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_01",
    title: "စလာမ်ပေးသောအခါ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "السَّلَامُ عَلَيْكُمْ وَرَحْمَةُ اللّٰهِ وَبَرَكَاتُهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_02",
    title: "စလာမ်ပြန်ဖြေသောအခါ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "وَعَلَيْكُمُ السَّلَامُ وَرَحْمَةُ اللّٰهِ وَبَرَكَاتُهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_03",
    title: "နှာချေသူက ဖတ်ရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "الْحَمْدُ لِلّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_04",
    title: "နှာချေသံကြားသူက ပြန်ပြောရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "يَرْحَمُكَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_05",
    title: "နှာချေသူက ပြန်လည်ဆုပေးရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "يَهْدِيْكُمُ اللّٰهُ وَيُصْلِحُ بَالَكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_06",
    title: "ကျေးဇူးတင်ကြောင်း ပြောလိုသောအခါ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "جَزَاكَ اللّٰهُ خَيْرًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_07",
    title: "JazakAllah အား ပြန်လည်ဆုတောင်းပေးရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "وَإِيَّاكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_08",
    title: "အစည်းအဝေး/စကားဝိုင်း ပြီးဆုံးသောအခါ (ကဖ္ဖာရသုလ် မဂျ်လိစ်)",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "سُبْحَانَكَ اللّٰهُمَّ وَبِحَمْدِكَ أَشْهَدُ أَنْ لَّا إِلٰهَ إِلَّا أَنْتَ أَسْتَغْفِرُكَ وَأَتُوْبُ إِلَيْكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_09",
    title: "ခွဲခွာနှုတ်ဆက်သောအခါ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "أَسْتَوْدِعُ اللّٰهَ دِيْنَكَ وَأَمَانَتَكَ وَخَوَاتِيْمَ عَمَلِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_10",
    title: "တစ်စုံတစ်ယောက်က မိမိအား အလ္လာဟ်အတွက် ချစ်ခင်သည်ဟု ပြောလာလျှင်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "أَحَبَّكَ الَّذِيْ أَحْبَبْتَنِيْ لَهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_11",
    title: "မိတ်ဆွေတစ်ဦးအား အလ္လာဟ်အတွက် ချစ်ခင်ကြောင်း ပြောရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "إِنِّيْ أُحِبُّكَ فِيْ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_12",
    title: "မိမိအား ကောင်းမှုပြုသူ/အကူအညီပေးသူအတွက် ဖတ်ရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "بَارَكَ اللّٰهُ لَكَ فِيْ أَهْلِكَ وَمَالِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_13",
    title: "နှစ်ဦးတွေ့ဆုံ လက်ဆွဲနှုတ်ဆက်သောအခါ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "يَغْفِرُ اللّٰهُ لَنَا وَلَكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_14",
    title: "တစ်စုံတစ်ဦးက အခြားသူမှတစ်ဆင့် စလာမ်ပါးလိုက်သောအခါ ပြန်ဖြေရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "عَلَيْكَ وَعَلَيْهِ السَّلَامُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_15",
    title: "မွတ်စ်လင်မ်မဟုတ်သူက စလာမ်ပေးလာသောအခါ ပြန်ဖြေရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "وَعَلَيْكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_16",
    title: "စကားဝိုင်း/ဆွေးနွေးပွဲ စတင်သောအခါ ဖတ်ရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "اَلْحَمْدُ لِلّٰهِ نَحْمَدُهُ وَنَسْتَعِيْنُهُ وَنَسْتَغْفِرُهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_17",
    title: "အချင်းချင်း စိတ်ဝမ်းကွဲမှုပြေပျောက်၍ ခွင့်လွှတ်ကြစေရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "عَفَا اللّٰهُ عَنَّا وَعَنْكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_18",
    title: "နှုတ်ဆက်တွေ့ဆုံပြီး ကောင်းချီးပေးရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "بَارَكَ اللّٰهُ لَنَا وَلَكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_19",
    title: "ဂျန္နသ်တွင် ပြန်လည်ဆုံတွေ့ရန် ဆုတောင်းပေးရန်",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "جَمَعَنَا اللّٰهُ وَإِيَّاكُمْ فِيْ الْجَنَّةِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_20",
    title: "ကျေးဇူးပြုသူ/အကူအညီပေးသူအား ပြန်လည်ဆုတောင်းပေးရန် (စွန္နသ်စာသား)",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "إِنَّمَا جَزَاءُ السَّلَفِ الْحَمْدُ وَالْأَدَاءُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "06_greetings_social_21",
    title: "မိဘနှစ်ပါးအတွက် အမြဲဖတ်ရန်ဒုအာ",
    category: "တွေ့ဆုံနှုတ်ဆက်ခြင်း",
    arabic: "رَبِّ ارْحَمْهُمَا كَمَا رَبَّيَانِيْ صَغِيْرًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_01",
    title: "လဆန်းမြင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُمَّ أَهِلَّهُ عَلَيْنَا بِالْأَمْنِ وَالْإِيْمَانِ وَالسَّلَامَةِ وَالْإِسْلَامِ رَبِّيْ وَرَبُّكَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_02",
    title: "လဆန်းဦးကို မြင်သောအခါ ဖတ်ရန် (ဒုတိယ ပုံစံ)",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "هِلَالُ خَيْرٍ وَرُشْدٍ، هِلَالُ خَيْرٍ وَرُشْدٍ، هِلَالُ خَيْرٍ وَرُشْدٍ، آمَنْتُ بِالَّذِيْ خَلَقَكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_03",
    title: "လဆန်းမြင်သောအခါ သက်ဘီရ်နှင့် တွဲဖတ်ရန် (တောက်ဖီးက်တောင်း)",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُ أَكْبَرُ، اللّٰهُمَّ أَهِلَّهُ عَلَيْنَا بِالْأَمْنِ وَالْإِيْمَانِ وَالسَّلَامَةِ وَالْإِسْلَامِ وَالتَّوْفِيْقِ لِمَا تُحِبُّ وَتَرْضَى، رَبُّنَا وَرَبُّكَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_04",
    title: "ရဂျဘ်လ ရောက်ရှိသောအခါ ဖတ်ရန်ဒုအာ",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُمَّ بَارِكْ لَنَا فِيْ رَجَبَ وَشَعْبَانَ وَبَلِّغْنَا رَمَضَانَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_05",
    title: "ရမဿွာန် ရိုဇာနိယသ် (ဆဟ်ရီအပြီး)",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "وَبِصَوْمِ غَدٍ نَّوَيْتُ مِنْ شَهْرِ رَمَضَانَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_06",
    title: "ရမဿွာန် ဝါဖြေသောအခါ (အိဖ်သာရ်)",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُمَّ لَكَ صُمْتُ وَعَلَى رِزْقِكَ أَفْطَرْتُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_07",
    title: "အိဖ်သာရ် (ဝါဖြေပြီး) ဖတ်ရန် နောက်ထပ်ဒုအာ",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوْقُ وَثَبَتَ الْأَجْرُ إِنْ شَاءَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_08",
    title: "ရမဿွာန်တွင် ရိုဇာထားသူကို တစ်စုံတစ်ယောက်က ရန်ရှာဆဲဆိုလျှင်",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "إِنِّيْ صَائِمٌ، إِنِّيْ صَائِمٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_09",
    title: "လိုင်လသွလ်ကဒ်ရ် ညတွင် ဖတ်ရန်ဒုအာ",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُمَّ إِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_10",
    title: "အီးဒ်နေ့တွင် တစ်ဦးနှင့်တစ်ဦး နှုတ်ဆက်ရန်",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "تَقَبَّلَ اللّٰهُ مِنَّا وَمِنْكُمْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "07_monthly_seasons_11",
    title: "ဇွလ်ဟိဂျ်ဂျဟ် လဆန်း ၁၀ ရက် / တရှ်ရီးက်ရက်များ သက်ဘီရ်",
    category: "လအလိုက်နှင့် ရမဿွာန်",
    arabic: "اللّٰهُ أَكْبَرُ اللّٰهُ أَكْبَرُ لَا إِلٰهَ إِلَّا اللّٰهُ وَاللّٰهُ أَكْبَرُ اللّٰهُ أَكْبَرُ وَلِلّٰهِ الْحَمْدُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_10",
    title: "မီးလောင်/ကပ်ဘေး မြင်တွေ့သောအခါ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_01",
    title: "မိုးရွာသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُمَّ صَيِّبًا نَّافِعًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_02",
    title: "မိုးရွာပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "مُطِرْنَا بِفَضْلِ اللّٰهِ وَرَحْمَتِهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_03",
    title: "မိုးကြိုး/မိုးခြိမ်းသံ ကြားသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "سُبْحَانَ الَّذِيْ يُسَبِّحُ الرَّعْدُ بِحَمْدِهِ وَالْمَلَائِكَةُ مِنْ خِيْفَتِهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_04",
    title: "လေပြင်းတိုက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَهَا وَأَعُوْذُ بِكَ مِنْ شَرِّهَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_05",
    title: "မိုးသည်းထန်စွာရွာ၍ အန္တရာယ်ဖြစ်မည်စိုးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُمَّ حَوَالَيْنَا وَلَا عَلَيْنَا، اللّٰهُمَّ عَلَى الْآكَامِ وَالظِّرَابِ وَبُطُوْنِ الْأَوْدِيَةِ وَمَنَابِتِ الشَّجَرِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_06",
    title: "မိုးခေါင်၍ မိုးတောင်းသောအခါ ဖတ်ရန်ဒုအာ (အိစ်သိစ်ကာ)",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُمَّ أَغِثْنَا، اللّٰهُمَّ أَغِثْنَا، اللّٰهُمَّ أَغِثْنَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_07",
    title: "နေကြတ်/လကြတ်သောအခါ ဖတ်ရန် သက်စ်ဘီးဟ်",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "سُبْحَانَ اللّٰهِ وَالْحَمْدُ لِلّٰهِ وَلَا إِلٰهَ إِلَّا اللّٰهُ وَاللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_08",
    title: "နေကြတ်၊ လကြတ်ချိန်တွင် ဖတ်ရန် သက်ဘီရ်နှင့် အိစ်သိဂ်ဖာရ်",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُ أَكْبَرُ، أَسْتَغْفِرُ اللّٰهَ وَأَتُوْبُ إِلَيْهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "08_weather_eclipses_09",
    title: "နေကြတ်/လကြတ်ချိန် အထူးတောင်းခံရန် စွန္နသ်ဒုအာ",
    category: "ရာသီဥတုနှင့် နေကြတ်၊ လကြတ်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِيْ الدُّنْيَا وَالْآخِرَةِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "09_wudu_ghusl_01",
    title: "ဝူဇူ / ဂုစလ် / သယမ်မွမ် မစမီ ဖတ်ရန်ဒုအာ",
    category: "ဝူဇူနှင့် ဂုစလ်",
    arabic: "بِسْمِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "09_wudu_ghusl_02",
    title: "ဝူဇူပြုနေစဉ် ဖတ်ရန်ဒုအာ",
    category: "ဝူဇူနှင့် ဂုစလ်",
    arabic: "اللّٰهُمَّ اغْفِرْ لِيْ ذَنْبِيْ وَوَسِّعْ لِيْ فِيْ دَارِيْ وَبَارِكْ لِيْ فِيْ رِزْقِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "09_wudu_ghusl_03",
    title: "ဝူဇူပြုပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ဝူဇူနှင့် ဂုစလ်",
    arabic: "أَشْهَدُ أَنْ لَّا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيْكَ لَهُ وَأَشْهَدُ أَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُوْلُهُ، اللّٰهُمَّ اجْعَلْنِيْ مِنَ التَّوَّابِيْنَ وَاجْعَلْنِيْ مِنَ الْمُتَطَهِّرِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "09_wudu_ghusl_04",
    title: "ဝူဇူအပြီး ကောင်းကင်သို့ မော့ကြည့်၍ ဖတ်ရန် (ဒုအာ အလ်-မဂျ်လိစ်)",
    category: "ဝူဇူနှင့် ဂုစလ်",
    arabic: "سُبْحَانَكَ اللّٰهُمَّ وَبِحَمْدِكَ أَشْهَدُ أَنْ لَّا إِلٰهَ إِلَّا أَنْتَ أَسْتَغْفِرُكَ وَأَتُوْبُ إِلَيْكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_01",
    title: "အာဇာန်ကြားပြီး ဒုအာမဖတ်မီ အရင်ဆိုရမည့် စလဝါသ်",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "اللّٰهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_02",
    title: "အာဇာန်ကြားပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "اللّٰهُمَّ رَبَّ هٰذِهِ الدَّعْوَةِ التَّامَّةِ وَالصَّلَاةِ الْقَائِمَةِ آتِ مُحَمَّدَنِ الْوَسِيْلَةَ وَالْفَضِيْلَةَ وَابْعَثْهُ مَقَامًا مَّحْمُوْدَنِ الَّذِيْ وَعَدْتَّهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_03",
    title: "အာဇာန်တွင် ဟိုက်ယအလတ်စ်ဆွလာဟ် / ဟိုက်ယအလလ်ဖလာဟ် ကြားသောအခါ ပြန်ဖြေရန်",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_04",
    title: "ဖဂျရ်အာဇာန်တွင် အတ်စ်ဆွလာသု ခိုင်ရွန်း မိနန်နောင်းမ် ကြားသောအခါ",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "صَدَقْتَ وَبَرَرْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_05",
    title: "မော်ဇင် အရှ်ဟဒု အန်န မုဟမ္မဒရ် ရစူလွလ္လာဟ် ဆိုပြီးချိန် ဖတ်ရန်",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "وَأَنَا أَشْهَدُ أَنْ لَّا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيْكَ لَهُ، وَأَنَّ مُحَمَّدًا عَبْدُهُ وَرَسُوْلُهُ، رَضِيْتُ بِاللّٰهِ رَبًّا وَبِمُحَمَّدٍ رَسُوْلًا وَبِالْإِسْلَامِ دِيْنًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_06",
    title: "မဂ်ရိဘ်အာဇာန် ကြားသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "اللّٰهُمَّ هٰذَا إِقْبَالُ لَيْلِكَ وَإِدْبَارُ نَهَارِكَ وَأَصْوَاتُ دُعَاتِكَ فَاغْفِرْ لِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_07",
    title: "အိကာမဟ်တွင် ကဒ်ကာမသိစ်ဆွလာဟ် ကြားသောအခါ ပြန်ဖြေရန်",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "أَقَامَهَا اللّٰهُ وَأَدَامَهَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_08",
    title: "အာဇာန်နှင့် အိကာမဟ်ကြား အထူးတောင်းခံရန် ဒုအာ",
    category: "အာဇာန်နှင့် အိကာမဟ်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ الْعَفْوَ وَالْعَافِيَةَ فِيْ الدُّنْيَا وَالْآخِرَةِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_09",
    title: "အိကာမဟ်ဆို၍ စဖ် (တန်း) စီနေချိန်တွင် ဖတ်ရန်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "أَسْتَقِيْمُوْا وَاعْتَدِلُوْا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_10",
    title: "နမာဇ်မစမီ ရှိက်သွန်၏ ဝတ်စ်ဝစဟ်မှ ကာကွယ်ရန်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "أَعُوْذُ بِاللّٰهِ مِنَ الشَّيْطَانِ الرَّجِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_11",
    title: "စနာ (နမားဇ်အစ)",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "سُبْحَانَكَ اللّٰهُمَّ وَبِحَمْدِكَ وَتَبَارَكَ اسْمُكَ وَتَعَالَى جَدُّكَ وَلَا إِلٰهَ غَيْرُكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_12",
    title: "သက်ဘီရ်အပြီး ဖတ်ရန် နောက်ထပ် အိစ်သိဖ်သာဟ် (အဖွင့်) ဒုအာ",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "اللّٰهُمَّ بَاعِدْ بَيْنِيْ وَبَيْنَ خَطَايَايَ كَمَا بَاعَدْتَ بَيْنَ الْمَشْرِقِ وَالْمَغْرِبِ، اللّٰهُمَّ نَقِّنِيْ مِنْ خَطَايَايَ كَمَا يُنَقَّى الثَّوْبُ الْأَبْيَضُ مِنَ الدَّنَسِ، اللّٰهُمَّ اغْسِلْنِيْ مِنْ خَطَايَايَ بِالثَّلْجِ وَالْمَاءِ وَالْبَرَدِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_13",
    title: "ရုကူ ဇိကိရ်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "سُبْحَانَ رَبِّيَ الْعَظِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_14",
    title: "စဂျ်ဒဟ် ဇိကိရ်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "سُبْحَانَ رَبِّيَ الْأَعْلَى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_15",
    title: "စဂျ်ဒဟ်နှစ်ခုကြား ဒုအာ",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "رَبِّ اغْفِرْ لِيْ وَارْحَمْنِيْ وَاهْدِنِيْ وَعَافِنِيْ وَارْزُقْنِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_16",
    title: "စလာမ်မလှည့်မီ (ဒုအာ မအ်ဆူရဟ်)",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "اللّٰهُمَّ إِنِّيْ ظَلَمْتُ نَفْسِيْ ظُلْمًا كَثِيْرًا وَلَا يَغْفِرُ الذُّنُوْبَ إِلَّا أَنْتَ فَاغْفِرْ لِيْ مَغْفِرَةً مِنْ عِنْدِكَ وَارْحَمْنِيْ إِنَّكَ أَنْتَ الْغَفُوْرُ الرَّحِيْمُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_17",
    title: "နမားဇ်ပြီး စလာမ်လှည့်ပြီးနောက်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "أَسْتَغْفِرُ اللّٰهَ (٣x) — اللّٰهُمَّ أَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْإِكْرَامِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_18",
    title: "စလာမ်လှည့်ပြီးနောက် သက်စ်ဘီးဟ် ဖာသွိမဟ်",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "سُبْحَانَ اللّٰهِ (٣٣x) — الْحَمْدُ لِلّٰهِ (٣٣x) — اللّٰهُ أَكْبَرُ (٣٤x)",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_19",
    title: "ဒုအာ ကုနူးသ် (ဝိသိရ်နမားဇ် - ဟနဖီ)",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "اللّٰهُمَّ إِنَّا نَسْتَعِيْنُكَ وَنَسْتَغْفِرُكَ وَنُؤْمِنُ بِكَ وَنَتَوَكَّلُ عَلَيْكَ وَنُثْنِيْ عَلَيْكَ الْخَيْرَ وَنَشْكُرُكَ وَلَا نَكْفُرُكَ وَنَخْلَعُ وَنَتْرُكُ مَنْ يَّفْجُرُكَ، اللّٰهُمَّ إِيَّاكَ نَعْبُدُ وَلَكَ نُصَلِّيْ وَنَسْجُدُ وَإِلَيْكَ نَسْعَى وَنَحْفِدُ وَنَرْجُوْ رَحْمَتَكَ وَنَخْشَى عَذَابَكَ إِنَّ عَذَابَكَ بِالْكُفَّارِ مُلْحِقٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_20",
    title: "ဝိသိရ်နမားဇ် ဒုအာ ကူနူးသ် (Shafi'i / Hanbali / Maliki ပုံစံ)",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "اللّٰهُمَّ اهْدِنِيْ فِيْمَنْ هَدَيْتَ، وَعَافِنِيْ فِيْمَنْ عَافَيْتَ، وَتَوَلَّنِيْ فِيْمَنْ تَوَلَّيْتَ، وَبَارِكْ لِيْ فِيْمَا أَعْطَيْتَ، وَقِنِيْ شَرَّ مَا قَضَيْتَ، فَإِنَّكَ تَقْضِيْ وَلَا يُقْضَى عَلَيْكَ، وَإِنَّهُ لَا يَذِلُّ مَنْ وَّالَيْتَ، وَلَا يَعِزُّ مَنْ عَادَيْتَ، تَبَارَكْتَ رَبَّنَا وَتَعَالَيْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_21",
    title: "ကူနူသေနာဇိလာဟ် (ကပ်ဘေး/အွမ္မသ်အတွက်)",
    category: "နမားဇ်အတွင်းနှင့် နမားဇ်ပြီးနောက်",
    arabic: "اللّٰهُمَّ اهْدِنَا فِيْمَنْ هَدَيْتَ، وَعَافِنَا فِيْمَنْ عَافَيْتَ، وَتَوَلَّنَا فِيْمَنْ تَوَلَّيْتَ، وَبَارِكْ لَنَا فِيْمَا أَعْطَيْتَ، وَقِنَا شَرَّ مَا قَضَيْتَ، إِنَّكَ تَقْضِيْ وَلَا يُقْضَى عَلَيْكَ، إِنَّهُ لَا يَذِلُّ مَنْ وَّالَيْتَ وَلَا يَعِزُّ مَنْ عَادَيْتَ، تَبَارَكْتَ رَبَّنَا وَتَعَالَيْتَ، اللّٰهُمَّ انْصُرِ الْإِسْلَامَ وَالْمُسْلِمِيْنَ وَأَذِلَّ الشِّرْكَ وَالْمُشْرِكِيْنَ، اللّٰهُمَّ فَرِّجْ هَمَّ الْمَهْمُوْمِيْنَ مِنَ الْمُسْلِمِيْنَ وَارْحَمِ الْمُسْتَضْعَفِيْنَ فِيْ كُلِّ مَكَانٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_22",
    title: "သရာဝီးဟ် ၄ ရကအသ်ပြီးတိုင်း ဖတ်ရန် သက်စ်ဘီးဟ် (Tasbih-e-Taraweeh)",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "سُبْحَانَ ذِيْ الْمُلْكِ وَالْمَلَكُوْتِ، سُبْحَانَ ذِيْ الْعِزَّةِ وَالْعَظَمَةِ وَالْهَيْبَةِ وَالْقُدْرَةِ وَالْكِبْرِيَاءِ وَالْجَبَرُوْتِ، سُبْحَانَ الْمَلِكِ الْحَيِّ الَّذِيْ لَا يَنَامُ وَلَا يَمُوْتُ، سُبُّوْحٌ قُدُّوْسٌ رَبُّنَا وَرَبُّ الْمَلَائِكَةِ وَالرُّوْحِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_23",
    title: "သရာဝီးဟ် သက်စ်ဘီးဟ်အဆုံး ဆက်ဖတ်လေ့ရှိသည့် အပိုင်း",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "اللّٰهُمَّ أَجِرْنَا مِنَ النَّارِ، يَا مُجِيْرُ يَا مُجِيْرُ يَا مُجِيْرُ، بِرَحْمَتِكَ يَا أَرْحَمَ الرَّاحِمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_24",
    title: "သရာဝီးဟ်ပြီးဆုံးချိန် ဖတ်လေ့ရှိသည့် ဒုအာ",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "سُبْحَانَ الْحَنَّانِ الْمَنَّانِ، سُبْحَانَ الْمَلِكِ الدَّيَّانِ، اَلْمَعْرُوْفِ بِالْإِحْسَانِ، وَالْمَوْصُوْفِ بِالْغُفْرَانِ، اَلْغَوْثَ الْغَوْثَ خَلِّصْنَا مِنَ النَّارِ، يَا مُجِيْرُ يَا مُجِيْرُ يَا مُجِيْرُ، بِرَحْمَتِكَ يَا أَرْحَمَ الرَّاحِمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_25",
    title: "အိစ်သိခါရဟ် နမားဇ်ပြီး ဖတ်ရန်ဒုအာ",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْتَخِيْرُكَ بِعِلْمِكَ وَأَسْتَقْدِرُكَ بِقُدْرَتِكَ وَأَسْأَلُكَ مِنْ فَضْلِكَ الْعَظِيْمِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_26",
    title: "သဟဂျွဒ် နမားဇ်အတွက် ညဘက်နိုးသောအခါ ဖတ်ရန်",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "الْحَمْدُ لِلّٰهِ الَّذِيْ رَدَّ عَلَيَّ رُوْحِيْ وَعَافَانِيْ فِيْ جَسَدِيْ وَأَذِنَ لِيْ بِذِكْرِهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_27",
    title: "စဂျ်ဒဟ် သိလာဝသ် ဖတ်ရန်ဒုအာ",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "سَجَدَ وَجْهِيَ لِلَّذِيْ خَلَقَهُ وَصَوَّرَهُ وَشَقَّ سَمْعَهُ وَبَصَرَهُ بِحَوْلِهِ وَقُوَّتِهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "10_namaz_adhan_taraweeh_28",
    title: "ဆွလာသုလ် ဟာဂျသ် (လိုအင်ဆန္ဒတစ်ခုရှိလျှင်)",
    category: "သရာဝီးဟ်နှင့် အထူးနမားဇ်များ",
    arabic: "لَا إِلٰهَ إِلَّا اللّٰهُ الْحَلِيْمُ الْكَرِيْمُ سُبْحَانَ اللّٰهِ رَبِّ الْعَرْشِ الْعَظِيْمِ الْحَمْدُ لِلّٰهِ رَبِّ الْعَالَمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_01",
    title: "အရွယ်ရောက်ပြီးသူအတွက် ဒုအာ",
    category: "ဂျနာဇာဟ်",
    arabic: "اللّٰهُمَّ اغْفِرْ لِحَيِّنَا وَمَيِّتِنَا وَشَاهِدِنَا وَغَائِبِنَا وَصَغِيْرِنَا وَكَبِيْرِنَا وَذَكَرِنَا وَأُنْثَانَا، اللّٰهُمَّ مَنْ أَحْيَيْتَهُ مِنَّا فَأَحْيِهِ عَلَى الْإِسْلَامِ وَمَنْ تَوَفَّيْتَهُ مِنَّا فَتَوَفَّهُ عَلَى الْإِيْمَانِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_02",
    title: "ယောက်ျားလေး ကလေးငယ်အတွက် ဒုအာ",
    category: "ဂျနာဇာဟ်",
    arabic: "اللّٰهُمَّ اجْعَلْهُ لَنَا فَرَطًا وَاجْعَلْهُ لَنَا أَجْرًا وَذُخْرًا وَاجْعَلْهُ لَنَا شَافِعًا وَمُشَفَّعًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_03",
    title: "မိန်းကလေး ကလေးငယ်အတွက် ဒုအာ",
    category: "ဂျနာဇာဟ်",
    arabic: "اللّٰهُمَّ اجْعَلْهَا لَنَا فَرَطًا وَاجْعَلْهَا لَنَا أَجْرًا وَذُخْرًا وَاجْعَلْهَا لَنَا شَافِعَةً وَمُشَفَّعَةً",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_04",
    title: "သင်္ချိုင်းကုန်းထဲ ဝင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "ဂျနာဇာဟ်",
    arabic: "السَّلَامُ عَلَيْكُمْ يَا أَهْلَ الْقُبُوْرِ يَغْفِرُ اللّٰهُ لَنَا وَلَكُمْ أَنْتُمْ سَلَفُنَا وَنَحْنُ بِالْأَثَرِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_05",
    title: "ကွယ်လွန်သူ၏ အလောင်းကို ကဘရ် (ဂူ) ထဲချသောအခါ ဖတ်ရန်",
    category: "ဂျနာဇာဟ်",
    arabic: "بِسْمِ اللّٰهِ وَعَلَى مِلَّةِ رَسُوْلِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_06",
    title: "ကဘရ်ပေါ် မြေဖို့သောအခါ (၃ ကြိမ်)",
    category: "ဂျနာဇာဟ်",
    arabic: "مِنْهَا خَلَقْنَاكُمْ وَفِيْهَا نُعِيْدُكُمْ وَمِنْهَا نُخْرِجُكُمْ تَارَةً أُخْرَى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_07",
    title: "သေဆုံးသူ၏ မိသားစုကို နှစ်သိမ့်အားပေးရန် (သအ်ဇိယဟ်)",
    category: "ဂျနာဇာဟ်",
    arabic: "إِنَّ لِلّٰهِ مَا أَخَذَ وَلَهُ مَا أَعْطَى وَكُلُّ شَيْءٍ عِنْدَهُ بِأَجَلٍ مُسَمًّى فَلْتَصْبِرْ وَلْتَحْتَسِبْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "11_janazah_08",
    title: "မိမိအသက်ကြီး၍ သေဘေး/အခက်အခဲ ကြုံသောအခါ",
    category: "ဂျနာဇာဟ်",
    arabic: "اللّٰهُمَّ أَحْيِنِيْ مَا كَانَتِ الْحَيَاةُ خَيْرًا لِيْ وَتَوَفَّنِيْ إِذَا كَانَتِ الْوَفَاةُ خَيْرًا لِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "12_qurbani_01",
    title: "ကုရ်ဗာနီတိရစ္ဆာန် မလှီးမီ ဖတ်ရန်ဒုအာ",
    category: "ကုရ်ဗာနီ",
    arabic: "إِنِّيْ وَجَّهْتُ وَجْهِيَ لِلَّذِيْ فَطَرَ السَّمٰوٰتِ وَالْأَرْضَ حَنِيْفًا وَمَا أَنَا مِنَ الْمُشْرِكِيْنَ، إِنَّ صَلَاتِيْ وَنُسُكِيْ وَمَحْيَايَ وَمَمَاتِيْ لِلّٰهِ رَبِّ الْعٰلَمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "12_qurbani_02",
    title: "လှီးဖြတ်စဉ် ဖတ်ရန်စာသား",
    category: "ကုရ်ဗာနီ",
    arabic: "بِسْمِ اللّٰهِ اللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "12_qurbani_03",
    title: "လှီးဖြတ်ပြီးနောက် (မိမိကိုယ်တိုင်အတွက်)",
    category: "ကုရ်ဗာနီ",
    arabic: "اللّٰهُمَّ تَقَبَّلْهُ مِنِّيْ كَمَا تَقَبَّلْتَ مِنْ حَبِيْبِكَ مُحَمَّدٍ وَخَلِيْلِكَ إِبْرَاهِيْمَ عَلَيْهِمَا السَّلَامُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "12_qurbani_04",
    title: "သူတစ်ပါးအတွက် ကုရ်ဗာနီ လှီးဖြတ်ပြီးနောက် ဖတ်ရန်ဒုအာ",
    category: "ကုရ်ဗာနီ",
    arabic: "اللّٰهُمَّ تَقَبَّلْهُ مِنْ (အမည်) كَمَا تَقَبَّلْتَ مِنْ حَبِيْبِكَ مُحَمَّدٍ وَخَلِيْلِكَ إِبْرَاهِيْمَ عَلَيْهِمَا السَّلَامُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "12_qurbani_05",
    title: "အကီကဟ် (ကလေးမွေး ကုရ်ဗာနီ) လှီးဖြတ်သောအခါ",
    category: "ကုရ်ဗာနီ",
    arabic: "بِسْمِ اللّٰهِ، اللّٰهُمَّ لَكَ وَإِلَيْكَ عَقِيْقَةُ (ကလေးအမည်)",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_01",
    title: "ယာဉ်ပေါ်တက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "လမ်းခရီး",
    arabic: "سُبْحَانَ الَّذِيْ سَخَّرَ لَنَا هٰذَا وَمَا كُنَّا لَهُ مُقْرِنِيْنَ وَإِنَّا إِلٰى رَبِّنَا لَمُنْقَلِبُوْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_02",
    title: "ခရီးထွက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "လမ်းခရီး",
    arabic: "اللّٰهُمَّ إِنَّا نَسْأَلُكَ فِيْ سَفَرِنَا هٰذَا الْبِرَّ وَالتَّقْوَى وَمِنَ الْعَمَلِ مَا تَرْضَى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_03",
    title: "ခရီးမှ ပြန်ရောက်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "လမ်းခရီး",
    arabic: "آيِبُوْنَ تَائِبُوْنَ عَابِدُوْنَ لِرَبِّنَا حَامِدُوْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_04",
    title: "ခရီးသွားစဉ် ကုန်းမြင့်တက်သောအခါ",
    category: "လမ်းခရီး",
    arabic: "اللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_05",
    title: "ခရီးသွားစဉ် ကုန်းဆင်းဆင်းသောအခါ",
    category: "လမ်းခရီး",
    arabic: "سُبْحَانَ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_06",
    title: "ခရီးထွက်သူအား နှုတ်ဆက်ကျန်ရစ်သူက ဖတ်ပေးရန်",
    category: "လမ်းခရီး",
    arabic: "زَوَّدَكَ اللّٰهُ التَّقْوَى وَغَفَرَ ذَنْبَكَ وَيَسَّرَ لَكَ الْخَيْرَ حَيْثُمَا كُنْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_07",
    title: "ခရီးထွက်သူက ကျန်ရစ်သူအား နှုတ်ဆက်ရန်",
    category: "လမ်းခရီး",
    arabic: "أَسْتَوْدِعُكُمُ اللّٰهَ الَّذِيْ لَا تَضِيْعُ وَدَائِعُهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_08",
    title: "ခရီးလမ်းတွင် စခန်းချ/နားနေသောအခါ ဖတ်ရန်ဒုအာ",
    category: "လမ်းခရီး",
    arabic: "أَعُوْذُ بِكَلِمَاتِ اللّٰهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_09",
    title: "လှေ/သင်္ဘော ပေါ်တက်သောအခါ ဖတ်ရန်",
    category: "လမ်းခရီး",
    arabic: "بِسْمِ اللّٰهِ مَجْرَاهَا وَمُرْسَاهَا إِنَّ رَبِّيْ لَغَفُوْرٌ رَّحِيْمٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "13_travel_10",
    title: "မော်တော်ယာဉ်/မြင်း ချော်လဲ/အဆင်မပြေဖြစ်သောအခါ",
    category: "လမ်းခရီး",
    arabic: "بِسْمِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_01",
    title: "သတို့သားနှင့် သတို့သမီးအား ဆုတောင်းပေးရန်ဒုအာ",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "بَارَكَ اللّٰهُ لَكَ وَبَارَكَ عَلَيْكَ وَجَمَعَ بَيْنَكُمَا فِيْ خَيْرٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_02",
    title: "မင်္ဂလာဦးည ဇနီးမောင်နှံ ဖတ်ရန်ဒုအာ",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَهَا وَخَيْرَ مَا جَبَلْتَهَا عَلَيْهِ وَأَعُوْذُ بِكَ مِنْ شَرِّهَا وَشَرِّ مَا جَبَلْتَهَا عَلَيْهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_03",
    title: "ဇနီးမောင်နှံ အတူမနေမီ ဖတ်ရန်ဒုအာ",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "بِسْمِ اللّٰهِ، اللّٰهُمَّ جَنِّبْنَا الشَّيْطَانَ وَجَنِّبِ الشَّيْطَانَ مَا رَزَقْتَنَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_04",
    title: "သာယာချမ်းမြေ့သော အိမ်ထောင်/သားသမီးအတွက် ဒုအာ",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "رَبَّنَا هَبْ لَنَا مِنْ أَزْوَاجِنَا وَذُرِّيَّاتِنَا قُرَّةَ أَعْيُنٍ وَاجْعَلْنَا لِلْمُتَّقِيْنَ إِمَامًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_05",
    title: "သားသမီးရတနာ ထွန်းကားစေရန် ဒုအာ",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "رَبِّ هَبْ لِيْ مِنَ الصَّالِحِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "14_marriage_family_06",
    title: "မွေးကင်းစကလေး မိဘအား ဂုဏ်ပြုဆုတောင်းပေးရန်",
    category: "နိကာဟ်နှင့် မိသားစု",
    arabic: "بَارَكَ اللّٰهُ لَكَ فِيْ الْمَوْهُوْبِ لَكَ وَشَكَرْتَ الْوَاهِبَ وَبَلَغَ أَشُدَّهُ وَرُزِقْتَ بِرَّهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_01",
    title: "သလ်ဘိယဟ် (Talbiyah)",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "لَبَّيْكَ اللّٰهُمَّ لَبَّيْكَ، لَبَّيْكَ لَا شَرِيْكَ لَكَ لَبَّيْكَ، إِنَّ الْحَمْدَ وَالنِّعْمَةَ لَكَ وَالْمُلْكَ لَا شَرِيْكَ لَكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_02",
    title: "အိဟ်ရမ်ဝတ်၍ အွမ်ရဟ်/ဟဂ်ျ နိယသ်ပြုသောအခါ",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "لَبَّيْكَ عُمْرَةً / لَبَّيْكَ حَجًّا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_03",
    title: "ကအ်ဘဟ်ကျောင်းတော်ကို ပထမဆုံး မြင်တွေ့သောအခါ ဖတ်ရန်ဒုအာ",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "اللّٰهُمَّ زِدْ هٰذَا الْبَيْتَ تَشْرِيْفًا وَتَعْظِيْمًا وَتَكْرِيْمًا وَمَهَابَةً",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_04",
    title: "ဟဂျ်ရေအတ်စ်ဝဒ်ကို နှုတ်ဆက်/နမ်းစဉ်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "بِسْمِ اللّٰهِ اللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_05",
    title: "ရုကနုလ်ယမာနီနှင့် ဟဂျ်ရေအတ်စ်ဝဒ်ကြား ဖတ်ရန်ဒုအာ",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_06",
    title: "မကာမေ အိဗ်ရာဟီမ်အနီး သွဝါဖ်အပြီး ဖတ်ရန်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "وَاتَّخِذُوْا مِنْ مَقَامِ إِبْرَاهِيْمَ مُصَلًّى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_07",
    title: "ဆွဖာနှင့် မရ်ဝဟ် တောင်ကုန်းပေါ်တွင်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "إِنَّ الصَّفَا وَالْمَرْوَةَ مِنْ شَعَائِرِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_08",
    title: "ဆွဖာ/မရ်ဝဟ်ပေါ်တွင် ကိဗ်လဟ်ဘက်လှည့်၍ ဖတ်ရန်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "لَا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_09",
    title: "အာရာဖာကွင်းပြင်တွင် အထူးဖတ်ရန်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "لَا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيْكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيْرٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_10",
    title: "ဂျမရာသ် (ကျောက်ခဲပစ်) သည့်အခါ ခဲတစ်လုံးချင်းစီပစ်စဉ်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "بِسْمِ اللّٰهِ اللّٰهُ أَكْبَرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "15_hajj_umrah_11",
    title: "မဒီနာသို့ ရောက်၍ ရောင်ဿွာရှရီးဖ်တွင် စလာမ်ပေးရန်",
    category: "ဟဂ်ျနှင့် အွမ်ရဟ်",
    arabic: "السَّلَامُ عَلَيْكَ يَا رَسُوْلَ اللّٰهِ وَرَحْمَةُ اللّٰهِ وَبَرَكَاتُهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_01",
    title: "တိရစ္ဆာန် / ယာဉ်အသစ် ဝယ်ယူသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَهَا وَخَيْرَ مَا جَبَلْتَهَا عَلَيْهِ وَأَعُوْذُ بِكَ مِنْ شَرِّهَا وَشَرِّ مَا جَبَلْتَهَا عَلَيْهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_02",
    title: "ကောင်းချီးမင်္ဂလာနှင့် ဘရကသ် ရရှိစေရန်",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ بَارِكْ لِيْ فِيْهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_03",
    title: "အလုပ်သမား / အစေခံ အသစ်ခန့်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَهُ وَخَيْرَ مَا جَبَلْتَهُ عَلَيْهِ وَأَعُوْذُ بِكَ مِنْ شَرِّهِ وَشَرِّ مَا جَبَلْتَهُ عَلَيْهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_04",
    title: "ဟလာလ်ရိဇ်က်နှင့် လက်ခံတော်မူသည့် အလုပ်အကိုင်ရရှိရန် (ဖဂျရ်အပြီး)",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ عِلْمًا نَافِعًا وَرِزْقًا طَيِّبًا وَعَمَلًا مُتَقَبَّلًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_05",
    title: "အလုပ်အကိုင် ရှာဖွေနေချိန် / စားဝတ်နေရေး အခက်အခဲကြုံချိန် (28:24)",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "رَبِّ إِنِّيْ لِمَا أَنْزَلْتَ إِلَيَّ مِنْ خَيْرٍ فَقِيْرٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_06",
    title: "အလုပ်ခွင်တွင် အပြောအဆိုနှင့် လုပ်ငန်းဆောင်တာ လွယ်ကူချောမွေ့စေရန် (20:25–28)",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "رَبِّ اشْرَحْ لِيْ صَدْرِيْ ۝ وَيَسِّرْ لِيْ أَمْرِيْ ۝ وَاحْلُلْ عُقْدَةً مِنْ لِسَانِيْ ۝ يَفْقَهُوْا قَوْلِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_07",
    title: "ပျင်းရိမှု၊ စွမ်းအားမရှိမှုနှင့် အလုပ်ဖိစီးမှုမှ ကာကွယ်ရန်",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَعُوْذُ بِكَ مِنَ الْعَجْزِ وَالْكَسَلِ وَالْجُبْنِ وَالْبُخْلِ وَالْهَرَمِ وَعَذَابِ الْقَبْرِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_08",
    title: "မိမိ၏ အလုပ်အကိုင်နှင့် ရိဇ်က်တွင် ဘရကသ်တိုးပွားစေရန်",
    category: "အလုပ်အကိုင်နှင့် ရိဇ်က်",
    arabic: "اللّٰهُمَّ بَارِكْ لِيْ فِيْ عَمَلِيْ وَرِزْقِيْ وَأَوْقَاتِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_07",
    title: "အကြွေးဆပ်နိုင်ရန် ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ اكْفِنِيْ بِحَلَالِكَ عَنْ حَرَامِكَ وَأَغْنِنِيْ بِفَضْلِكَ عَمَّنْ سِوَاكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "03_entering_leaving_09",
    title: "ဈေးထဲဝင်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "لَا إِلٰهَ إِلَّا اللّٰهُ وَحْدَهُ لَا شَرِيْكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ يُحْيِيْ وَيُمِيْتُ وَهُوَ حَيٌّ لَّا يَمُوْتُ، بِيَدِهِ الْخَيْرُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيْرٌ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_09",
    title: "ဆိုင်/လုပ်ငန်း စတင်ဖွင့်လှစ်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "بِسْمِ اللّٰهِ، اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ مِنْ فَضْلِكَ وَرَحْمَتِكَ فَإِنَّهُ لَا يَمْلِكُهَا إِلَّا أَنْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_10",
    title: "ဈေးအဝင် (သို့) စီးပွားရေးလုပ်ငန်းထဲ ဝင်သောအခါ ဘရကသ်တောင်းရန်",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ خَيْرَ هٰذِهِ السُّوْقِ وَخَيْرَ مَا فِيْهَا وَأَعُوْذُ بِكَ مِنْ شَرِّهَا وَشَرِّ مَا فِيْهَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_11",
    title: "ဈေးမှ အထွက် / ဆိုင်သိမ်းသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "أَعُوْذُ بِاللّٰهِ مِنَ الْخُسْرَانِ وَأَسْأَلُ اللّٰهَ الْبَرَكَةَ فِيْ الرِّزْقِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_12",
    title: "အလိမ်အညာ/ဆုံးရှုံးမှု ကင်းဝေးစေရန်နှင့် စီးပွားတိုးတက်ရန်",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ بَارِكْ لِيْ فِيْ تِجَارَتِيْ وَاكْفِنِيْ بِحَلَالِكَ عَنْ حَرَامِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_13",
    title: "ကုန်ပစ္စည်းအသစ် ဝယ်ယူသောအခါ ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ بَارِكْ لَنَا فِيْمَا رَزَقْتَنَا، وَاجْعَلْهُ خَيْرًا لَنَا فِيْ الدُّنْيَا وَالْآخِرَةِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_14",
    title: "အရောင်းအဝယ် ကောင်းမွန်တိုးတက်ရန်နှင့် ဘရကသ်ရရှိရန် (နံနက်စောစော)",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ بَارِكْ لِأُمَّتِيْ فِيْ بُكُوْرِهَا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_15",
    title: "အရောင်းအဝယ် ချောမွေ့ပြီး ဟလာလ်အမြတ်အစွန်း ပေါများစေရန်",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "يَا رَزَّاقُ يَا فَتَّاحُ، اِفْتَحْ لَنَا أَبْوَابَ الْخَيْرِ وَالرِّزْقِ الْحَلَالِ الْوَاسِعِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_16",
    title: "ဆိုင်တံခါးဖွင့်သောအခါ ဖတ်ရန်ဒုအာ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "بِسْمِ اللّٰهِ، رَبَّنَا افْتَحْ بَيْنَنَا وَبَيْنَ قَوْمِنَا بِالْحَقِّ وَأَنْتَ خَيْرُ الْفَاتِحِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_17",
    title: "ဆိုင်အတွင်းသို့ ပထမဆုံးဝင်၍ အလုပ်စတင်သောအခါ",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "بِسْمِ اللّٰهِ، وَمَا تَوْفِيْقِيْ إِلَّا بِاللّٰهِ عَلَيْهِ تَوَكَّلْتُ وَإِلَيْهِ أُنِيْبُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "16_business_workers_assets_18",
    title: "ရောင်းချခြင်း/ဝယ်ယူခြင်း မစတင်မီ ကုသိုလ်နှင့် ဘရကသ်အတွက် တိုတို",
    category: "အရောင်းအဝယ်နှင့် ဆိုင်လုပ်ငန်း",
    arabic: "اللّٰهُمَّ يَسِّرْ وَلَا تُعَسِّرْ، وَتَمِّمْ بِالْخَيْرِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_20",
    title: "ဆိုးသွမ်းမှု/နတ်ဆိုးအန္တရာယ်မှ ကာကွယ်ရန် (နံနက်/ညနေ ၃ ကြိမ်)",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "بِسْمِ اللّٰهِ الَّذِيْ لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِيْ الْأَرْضِ وَلَا فِيْ السَّمَاءِ وَهُوَ السَّمِيْعُ الْعَلِيْمُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_22",
    title: "မိမိနှစ်သက်သော အရာကို မြင်သောအခါ (မျက်လုံးမသင့်စေရန်)",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "مَا شَاءَ اللّٰهُ لَا قُوَّةَ إِلَّا بِاللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_27",
    title: "ကလေးငယ်များအား ကာကွယ်မှုပေးသည့် ဒုအာ",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "أُعِيْذُكُمَا بِكَلِمَاتِ اللّٰهِ التَّامَّةِ مِنْ كُلِّ شَيْطَانٍ وَهَامَّةٍ وَمِنْ كُلِّ عَيْنٍ لَامَّةٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "17_nazar_protection_01",
    title: "နဇရ်ထိခြင်းမှ ကာကွယ်ရန် (နံနက်/ညနေ ၃ ကြိမ်)",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "أَعُوْذُ بِكَلِمَاتِ اللّٰهِ التَّامَّاتِ مِنْ كُلِّ شَيْطَانٍ وَهَامَّةٍ وَمِنْ كُلِّ عَيْنٍ لَامَّةٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "17_nazar_protection_02",
    title: "နဇရ်ထိနေသူအား ဂျိဗ်ရီးလ် (အစ) ဖတ်ပေးခဲ့သည့် ရုက်ယဟ် ဒုအာ",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "بِسْمِ اللّٰهِ أَرْقِيْكَ، مِنْ كُلِّ شَيْءٍ يُؤْذِيْكَ، مِنْ شَرِّ كُلِّ نَفْسٍ أَوْ عَيْنِ حَاسِدٍ، اللّٰهُ يَشْفِيْكَ، بِسْمِ اللّٰهِ أَرْقِيْكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "17_nazar_protection_03",
    title: "နဇရ်ပျောက်ကင်းစေရန် ဖတ်ရန်ဒုအာ",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "اللّٰهُمَّ رَبَّ النَّاسِ أَذْهِبِ الْبَأْسَ، اِشْفِ وَأَنْتَ الشَّافِيْ، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "17_nazar_protection_04",
    title: "မိမိနှစ်သက်သော သူတစ်ပါး၏ အရာ/ကလေးကို မြင်သောအခါ နဇရ်မထိစေရန်",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "اللّٰهُمَّ بَارِكْ فِيْهِ / تَبَارَكَ اللّٰهُ أَحْسَنُ الْخَالِقِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "17_nazar_protection_05",
    title: "မနာလိုမှု/နဇရ်မှ ကာကွယ်ရန် ကုရ်အာန်အာယသ် (68:51–52)",
    category: "နဇရ်နှင့် ရုက်ယဟ်",
    arabic: "وَإِنْ يَكَادُ الَّذِيْنَ كَفَرُوْا لَيُزْلِقُوْنَكَ بِأَبْصَارِهِمْ لَمَّا سَمِعُوا الذِّكْرَ وَيَقُوْلُوْنَ إِنَّهُ لَمَجْنُوْنٌ ۝ وَمَا هُوَ إِلَّا ذِكْرٌ لِلْعٰلَمِيْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_01",
    title: "စိုင်ယိဒွလ် အိစ်သိဂ်ဖာရ် (အကြီးမြတ်ဆုံး ခွင့်လွှတ်မှုတောင်း ဒုအာ)",
    category: "နံနက်နှင့် ညနေ",
    arabic: "اللّٰهُمَّ أَنْتَ رَبِّيْ لَا إِلٰهَ إِلَّا أَنْتَ خَلَقْتَنِيْ وَأَنَا عَبْدُكَ وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوْذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوْءُ لَكَ بِنِعْمَتِكَ عَلَيَّ وَأَبُوْءُ بِذَنْبِيْ فَاغْفِرْ لِيْ فَإِنَّهُ لَا يَغْفِرُ الذُّنُوْبَ إِلَّا أَنْتَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_02",
    title: "နံနက်ခင်း ဒုအာ (ညနေဆိုလျှင် أَمْسَيْنَا / أَصْبَحْنَا ပြောင်းဖတ်ရန်)",
    category: "နံနက်နှင့် ညနေ",
    arabic: "اللّٰهُمَّ بِكَ أَصْبَحْنَا وَبِكَ أَمْسَيْنَا وَبِكَ نَحْيَا وَبِكَ نَمُوْتُ وَإِلَيْكَ النُّشُوْرُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_03",
    title: "နံနက်နှင့် ညနေ ၃ ကြိမ်စီ ဖတ်ရန် (အီမာန်ခိုင်မြဲရန်)",
    category: "နံနက်နှင့် ညနေ",
    arabic: "رَضِيْتُ بِاللّٰهِ رَبًّا وَبِالْإِسْلَامِ دِيْنًا وَبِمُحَمَّدٍ صَلَّى اللّٰهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_02",
    title: "ပညာတိုးပွားရန် ဖတ်ရန်ဒုအာ",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "رَبِّ زِدْنِيْ عِلْمًا",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_04",
    title: "အကူအညီ/အလုပ်ကိစ္စ အဆင်ပြေချောမွေ့စေရန်",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "يَا حَيُّ يَا قَيُّوْمُ بِرَحْمَتِكَ أَسْتَغِيْثُ أَصْلِحْ لِيْ شَأْنِيْ كُلَّهُ وَلَا تَكِلْنِيْ إِلَى نَفْسِيْ طَرْفَةَ عَيْنٍ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_05",
    title: "စိတ်နှလုံး ဒီးန်သာသနာပေါ် တည်ကြည်ခိုင်မြဲရန်",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "يَا مُقَلِّبَ الْقُلُوْبِ ثَبِّتْ قَلْبِيْ عَلَى دِيْنِكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_06",
    title: "ဟိဒါယသ်၊ သက္ကဝါနှင့် ကိုယ်ပိုင်လုံလောက်မှု ရရှိရန်",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "اللّٰهُمَّ إِنِّيْ أَسْأَلُكَ الْهُدَى وَالتُّقَى وَالْعَفَافَ وَالْغِنَى",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_07",
    title: "မှန်ကန်သော လမ်းညွှန်မှုနှင့် တည့်မတ်မှု တောင်းခံရန်",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "اللّٰهُمَّ اهْدِنِيْ وَسَدِّدْنِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_08",
    title: "ကုရ်အာန်ဖတ်ပြီးသောအခါ ဖတ်ရန်ဒုအာ",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "اللّٰهُمَّ ارْحَمْنِيْ بِالْقُرْآنِ وَاجْعَلْهُ لِيْ إِمَامًا وَنُوْرًا وَهُدًى وَرَحْمَةً",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "18_morning_evening_guidance_09",
    title: "ဒုန္ယာနှင့် အာခိရသ် အကောင်းဆုံးအတွက် နေ့စဉ်ဖတ်ရန်",
    category: "ဟိဒါယသ်နှင့် ကုရ်အာန်",
    arabic: "اللّٰهُمَّ أَصْلِحْ لِيْ دِيْنِيْ الَّذِيْ هُوَ عِصْمَةُ أَمْرِيْ وَأَصْلِحْ لِيْ دُنْيَايَ الَّتِيْ فِيْهَا مَعَاشِيْ وَأَصْلِحْ لِيْ آخِرَتِيْ الَّتِيْ فِيْهَا مَعَادِيْ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_23",
    title: "နှစ်လိုဖွယ်/အလှအပ ဘဝစည်းစိမ်ကို မြင်သောအခါ (အာခိရသ်ကို အောက်မေ့ရန်)",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "لَبَّيْكَ إِنَّ الْعَيْشَ عَيْشُ الْآخِرَةِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "02_situational_daily_26",
    title: "မိမိကို ချီးမွမ်းကြသောအခါ ဖတ်ရန်ဒုအာ",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "اللّٰهُمَّ لَا تُؤَاخِذْنِيْ بِمَا يَقُوْلُوْنَ وَاغْفِرْ لِيْ مَا لَا يَعْلَمُوْنَ وَاجْعَلْنِيْ خَيْرًا مِمَّا يَظُنُّوْنَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_01",
    title: "အနာဂတ်အတွက် ကတိပေး/ရည်ရွယ်သောအခါ (Inshallah)",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "إِنْ شَاءَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_02",
    title: "လှပကောင်းမွန်သည့် အရာတစ်ခုကို မြင်တွေ့/ချီးမွမ်းသောအခါ (Mashallah)",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "مَا شَاءَ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_03",
    title: "အံ့ဩဝမ်းသာ/ဘုရားဂုဏ်တော် ချီးမွမ်းသောအခါ",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "سُبْحَانَ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_04",
    title: "အရှင်မြတ်၏ အလိုတော်ဖြင့်/ခွင့်ပြုချက်ဖြင့်",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "بِإِذْنِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_05",
    title: "အရာရာကို အလ္လာဟ်အရှင်မြတ်ထံ အပ်နှံအားကိုးသောအခါ",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "حَسْبُنَا اللّٰهُ وَنِعْمَ الْوَكِيْلُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_06",
    title: "ခွင့်လွှတ်မှု တောင်းခံသောအခါ / အမှားပြုမိလျှင်",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "أَسْتَغْفِرُ اللّٰهَ الْعَظِيْمَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_07",
    title: "အလ္လာဟ်အရှင်မြတ်၏ ကောင်းချီးမင်္ဂလာ ရရှိစေရန် ဆုပေးရန်",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "بَارَكَ اللّٰهُ فِيْكَ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_08",
    title: "နှုတ်ဆက်ထွက်ခွာသောအခါ",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "فِيْ أَمَانِ اللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_09",
    title: "ကွယ်လွန်သူအား ရည်ညွှန်းပြောဆိုသောအခါ",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "رَحِمَهُ اللّٰهُ",
    transliteration: '',
    meaning: '',
  ),
  DuaEntry(
    id: "20_daily_expressions_10",
    title: "သစ္စာပြု/ကတိတည်စွာ ပြောဆိုသောအခါ (အမှန်တကယ်)",
    category: "နေ့စဉ်သုံး အစ္စလာမ့်စကားများ",
    arabic: "وَاللّٰهِ",
    transliteration: '',
    meaning: '',
  ),
];

class MentorApp extends StatelessWidget {
  const MentorApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: Brightness.light,
    ).copyWith(
      primary: emerald,
      onPrimary: mentorCream,
      secondary: emerald,
      onSecondary: mentorCream,
      surface: mentorCream,
      onSurface: emerald,
      surfaceContainerHighest: const Color(0xFFE9E6D7),
      primaryContainer: const Color(0xFFDCE6D9),
      onPrimaryContainer: emerald,
      secondaryContainer: const Color(0xFFDCE6D9),
      onSecondaryContainer: emerald,
      outline: const Color(0xFF8A9B87),
      outlineVariant: const Color(0xFFD6DCCB),
    );
    final appTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: mentorCream,
      canvasColor: mentorCream,
      cardTheme: const CardThemeData(
        color: Color(0xFFF8F5E9),
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        margin: EdgeInsets.zero,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: mentorCream,
        foregroundColor: emerald,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      iconTheme: const IconThemeData(color: emerald),
      textTheme: ThemeData.light().textTheme.apply(bodyColor: emerald, displayColor: emerald),
      primaryTextTheme: ThemeData.light().primaryTextTheme.apply(bodyColor: emerald, displayColor: emerald),
      dividerColor: const Color(0xFFD6DCCB),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: mentorCream,
        indicatorColor: Color(0xFFDCE6D9),
        labelTextStyle: WidgetStatePropertyAll(TextStyle(color: emerald, fontWeight: FontWeight.w600)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8F5E9),
        labelStyle: const TextStyle(color: emerald),
        hintStyle: TextStyle(color: emerald.withValues(alpha: 0.65)),
        enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: emerald.withValues(alpha: 0.35)),
          borderRadius: BorderRadius.circular(12),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: emerald, width: 1.6),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(backgroundColor: emerald, foregroundColor: mentorCream),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: emerald)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(foregroundColor: emerald)),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MENTOR',
      themeMode: ThemeMode.light,
      theme: appTheme,
      darkTheme: appTheme,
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
  static const MethodChannel _notificationSoundChannel =
      MethodChannel('com.mentor.mentor/notification_sound');
  Position? position;
  PrayerTimes? prayerTimes;
  DateTime? tomorrowFajr;
  DateTime? yesterdayIsha;
  String prayerDateKey = '';
  String city = 'Location not selected';
  String error = '';
  bool loading = false;
  int selectedIndex = 0;
  String selectedArabicFont = 'Amiri';
  int selectedArabicFontSize = 1;
  int selectedDuaArabicFontSize = 1;
  int selectedKalimahDuroodSize = 0;
  int duaSection = -1;
  bool showKalimahs = false;
  bool showDuroodIbrahim = false;
  bool showLamAlifTest = false;
  bool showLamAlifEditor = false;
  bool showArabicTextEditor = false;
  bool _notesLoaded = false;
  bool _notesLoadFailed = false;
  bool _isNoteEditorOpen = false;
  List<Map<String, String>> _notes = [];
  String? _editingNoteId;
  final TextEditingController _noteTitleController = TextEditingController();
  final TextEditingController _noteContentController = TextEditingController();
  String _arabicEditorCategory = 'kalimah';
  int _arabicEditorIndex = 0;
  final TextEditingController _arabicEditorController = TextEditingController();
  final TextEditingController _meaningEditorController = TextEditingController();
  final TextEditingController _titleEditorController = TextEditingController();
  final Map<String, String> _arabicTextOverrides = {};
  final Map<String, String> _meaningTextOverrides = {};
  final Map<String, String> _titleTextOverrides = {};

  final TextEditingController _lamRawController =
      TextEditingController(text: 'جَلَا');
  final TextEditingController _lamPresentationController =
      TextEditingController(text: '\uFEA1\uFEFC');
  final TextEditingController _lamCodePointsController =
      TextEditingController(text: '062C 0644 0627');

  int? selectedKalimah;
  int? selectedDuaIndex;
  PageController? duaPageController;
  PageController? kalimahPageController;
  bool showQuranReader = false;
  bool showQuranControls = false;
  int selectedQuranPage = 1;
  PdfController? quranPdfController;
  int quranPdfPageCount = 616;
  int quranPdfPageOffset = 0;
  static const Map<String, int> _quranPdfOffsets = {
    'quran_1': 0,
    'quran_2': 0,
  };
  bool quranPdfLoading = false;
  String selectedQuranEdition = 'quran_1';
  final Map<String, String> quranPdfPaths = {};
  static const Map<String, String> _quranEditions = {
    'quran_1': 'Default Qur’an PDF',
    'quran_2': 'အခြား Qur’an PDF',
  };
  String? selectedMasnoonCategory;
  int? selectedMasnoonDuaIndex;
  PageController? masnoonDuaPageController;
  final TextEditingController quranPageSearchController = TextEditingController();
  Timer? timer;
  DateTime now = DateTime.now();
  Map<String, dynamic> taskData = {};
  Map<String, dynamic> taskHistory = {};
  int? hifzPage;
  bool tasksLoaded = false;
  bool showQiblaFromMore = false;
  bool showHijriCalendarFromMore = false;
  bool showNamazFromMore = false;
  bool showSettingsFromMore = false;
  bool showQuranPdfSelectionFromSettings = false;
  bool showZakatFromMore = false;
  bool showNotificationSettingsFromMore = false;

  bool showIslamicBooksFromMore = false;
  bool showIslamicBookReader = false;
  bool showIslamicChapterList = false;
  bool islamicBooksLoading = false;
  bool _islamicBooksLoaded = false;
  PdfController? islamicBookPdfController;
  String? selectedIslamicBookTitle;
  String? selectedIslamicBookId;
  String? selectedIslamicChapterId;
  int selectedIslamicPdfPage = 1;
  int selectedIslamicChapterStartPage = 1;
  int selectedIslamicChapterEndPage = 945;
  Map<String, int> savedIslamicChapterPages = {};
  Map<String, int> savedIslamicBookPages = {};

  bool showIslamicPdfManager = false;
  bool islamicPdfImporting = false;
  List<Map<String, String>> customIslamicBooks = [];

  List<Map<String, String>> get _allIslamicBooks => [
        ..._islamicBooks,
        ...customIslamicBooks,
      ];

  static const List<Map<String, String>> _islamicBooks = [
    {'id': 'muntakhab', 'title': 'မွန်သခပ်အဟာဒီးဆ်', 'asset': 'assets/islamic_books/muntakhab_ahadith.pdf', 'cover': 'assets/images/islamic_books/muntakhab_cover.jpg'},
    {'id': 'swahaba', 'title': 'ဟေကာယသေဆွဟာဗာဟ်', 'asset': 'assets/islamic_books/haykayathay_swahaba.pdf', 'cover': 'assets/images/islamic_books/swahaba_cover.jpg'},
    {'id': 'ramzan', 'title': 'ဖဇာအေလေ ရမ်ဇာန်', 'asset': 'assets/islamic_books/fazail_ramzan.pdf', 'cover': 'assets/images/islamic_books/ramzan_cover.jpg'},
    {'id': 'hajj', 'title': 'ဖဇာအေလေ ဟဂ်ျ', 'asset': 'assets/islamic_books/fazail_hajj.pdf', 'cover': 'assets/images/islamic_books/hajj_cover.jpg'},
    {'id': 'swadaqa1', 'title': 'ဖဇာအေလေ ဆွဒကာဟ် အတွဲ ၁', 'asset': 'assets/islamic_books/fazail_swadakaat_vol1.pdf', 'cover': 'assets/images/islamic_books/swadaqa1_cover.jpg'},
    {'id': 'swadaqa2', 'title': 'ဖဇာအေလေ ဆွဒကာဟ် အတွဲ ၂', 'asset': 'assets/islamic_books/fazail_swadakaat_vol2.pdf', 'cover': 'assets/images/islamic_books/swadaqa2_cover.jpg'},
    {'id': 'amaal', 'title': 'ဖဇာအေလေ အအ်မာလ်', 'asset': 'assets/islamic_books/fazailil_amaal.pdf', 'cover': 'assets/images/islamic_books/amaal_cover.jpg'},
  ];

  static const List<Map<String, Object>> _fazailAmaalChapters = [
    {'id': 'quran', 'title': 'ကုရ်အာန်', 'start': 23, 'end': 154},
    {'id': 'namaz', 'title': 'နမာဇ်', 'start': 155, 'end': 306},
    {'id': 'tabligh', 'title': 'သဗ်လီဂ်', 'start': 307, 'end': 363},
    {'id': 'zikr', 'title': 'ဇိကိရ်', 'start': 364, 'end': 680},
    {'id': 'wahid', 'title': 'ဝါဟစ်ဒ်အေလာဂ်ျ', 'start': 681, 'end': 719},
  ];

  static const List<Map<String, Object>> _muntakhabChapters = [
    {'id': 'iman', 'title': 'အီမာန်', 'start': 15, 'end': 185},
    {'id': 'namaz', 'title': 'နမားဇ်', 'start': 186, 'end': 346},
    {'id': 'ilm', 'title': 'အိလင်မ်နှင့်ဇိကိရ်', 'start': 347, 'end': 555},
    {'id': 'ikram', 'title': 'အစ်က်ရာမ်', 'start': 556, 'end': 743},
    {'id': 'ikhlas', 'title': 'အစ်ခ်လားဆ်ွ', 'start': 744, 'end': 786},
    {'id': 'tabligh', 'title': 'ဒအ်ဝသ်သဗ်လီဂ်', 'start': 787, 'end': 921},
    {'id': 'layani', 'title': 'လာယာအ်နီမှ ဝေးစွာရှောင်ခြင်း', 'start': 922, 'end': 945},
  ];

  bool prayerNotificationsEnabled = true;
  String? notificationSoundUri;
  String? notificationSoundName;

  String? notificationSoundChannelId;

  // Qur'an MP3 player (separate from prayer notification sounds)
  final AudioPlayer _quranAudioPlayer = AudioPlayer();
  int mp3PlaybackMode = 2; // 0: Repeat, 1: Once, 2: Auto Next
  StreamSubscription<ProcessingState>? _mp3CompletionSubscription;
  bool _mp3HandlingCompletion = false;
  int selectedMp3Surah = 0;
  bool mp3Downloading = false;
  int? downloadingMp3Surah;
  double mp3DownloadProgress = 0;
  String? mp3Error;
  String? mp3NowPlaying;

  final Set<int> downloadedMp3Surahs = {};
  String? mp3StoragePath;

  Future<Directory> _getMp3Directory() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/quran_mp3');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    mp3StoragePath = dir.path;
    return dir;
  }

  Future<File> _mp3FileFor(int index) async {
    final dir = await _getMp3Directory();
    final number = (index + 1).toString().padLeft(3, '0');
    return File('${dir.path}/surah_$number.mp3');
  }

  Future<void> _loadMp3Preferences() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('mentor_downloaded_quran_surahs') ?? [];
    final savedMode = prefs.getInt('mentor_mp3_playback_mode') ?? 2;
    final valid = <int>{};

    for (final value in saved) {
      final index = int.tryParse(value);
      if (index == null || index < 0 || index >= 114) continue;
      final file = await _mp3FileFor(index);
      if (await file.exists() && await file.length() > 0) {
        valid.add(index);
      }
    }

    if (!mounted) return;
    setState(() {
      downloadedMp3Surahs
        ..clear()
        ..addAll(valid);
      selectedMp3Surah = (prefs.getInt('mentor_mp3_selected_surah') ?? 0)
          .clamp(0, 113)
          .toInt();
      mp3PlaybackMode = savedMode.clamp(0, 2).toInt();
    });

      await _quranAudioPlayer.setLoopMode(
        mp3PlaybackMode == 0 ? LoopMode.one : LoopMode.off,
      );

    await prefs.setStringList(
      'mentor_downloaded_quran_surahs',
      valid.map((e) => e.toString()).toList(),
    );
  }

  Future<void> _downloadMp3Surah(int index) async {
    if (index < 0 || index >= 114 || mp3Downloading) return;

    setState(() {
      mp3Downloading = true;
      downloadingMp3Surah = index;
      mp3DownloadProgress = 0;
      mp3Error = null;
    });

    final client = HttpClient();
    File? zipFile;

    try {
      final dir = await _getMp3Directory();
      final number = (index + 1).toString().padLeft(3, '0');
      zipFile = File('${dir.path}/surah_$number.zip');

      final request = await client.getUrl(
        Uri.parse('https://www.assabile.com/download/${_mp3DownloadIds[index]}'),
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'MENTOR Android App');

      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) {
        throw Exception('Download မအောင်မြင်ပါ။ HTTP ${response.statusCode}');
      }

      final sink = zipFile.openWrite();
      var received = 0;

      try {
        await for (final chunk in response) {
          sink.add(chunk);
          received += chunk.length;

          if (mounted && response.contentLength > 0) {
            setState(() {
              mp3DownloadProgress =
                  (received / response.contentLength).clamp(0.0, 1.0);
            });
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      final zipBytes = await zipFile.readAsBytes();
      if (zipBytes.length < 4 ||
          zipBytes[0] != 0x50 ||
          zipBytes[1] != 0x4B) {
        throw Exception('ရရှိလာတဲ့ဖိုင်သည် ZIP ဖိုင်မဟုတ်ပါ။');
      }

      final archive = ZipDecoder().decodeBytes(zipBytes);
      ArchiveFile? audioEntry;

      for (final entry in archive) {
        if (entry.isFile && entry.name.toLowerCase().endsWith('.mp3')) {
          audioEntry = entry;
          break;
        }
      }

      if (audioEntry == null) {
        throw Exception('ZIP ထဲမှာ MP3 ဖိုင် မတွေ့ပါ။');
      }

      final audioBytes = audioEntry.readBytes();
      if (audioBytes == null || audioBytes.isEmpty) {
        throw Exception('MP3 ဖိုင်ကို ဖတ်လို့မရပါ။');
      }

      final output = await _mp3FileFor(index);
      await output.writeAsBytes(audioBytes, flush: true);

      final prefs = await SharedPreferences.getInstance();
      downloadedMp3Surahs.add(index);
      await prefs.setStringList(
        'mentor_downloaded_quran_surahs',
        downloadedMp3Surahs.map((e) => e.toString()).toList(),
      );

      if (mounted) {
        setState(() {
          selectedMp3Surah = index;
          mp3DownloadProgress = 1;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => mp3Error = 'Download အမှား: $e');
      }
    } finally {
      if (zipFile != null && await zipFile.exists()) {
        await zipFile.delete();
      }
      client.close(force: true);

      if (mounted) {
        setState(() {
          mp3Downloading = false;
          downloadingMp3Surah = null;
        });
      }
    }
  }

  Future<void> _setMp3PlaybackMode(int mode) async {
    if (mode < 0 || mode > 2) return;

    setState(() => mp3PlaybackMode = mode);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('mentor_mp3_playback_mode', mode);
    await _quranAudioPlayer.setLoopMode(
      mode == 0 ? LoopMode.one : LoopMode.off,
    );
  }

  void _setupMp3CompletionListener() {
    _mp3CompletionSubscription?.cancel();

    _mp3CompletionSubscription =
        _quranAudioPlayer.processingStateStream.listen((state) async {
      if (state != ProcessingState.completed ||
          mp3PlaybackMode != 2 ||
          _mp3HandlingCompletion) {
        return;
      }

      _mp3HandlingCompletion = true;
      try {
        final next = downloadedMp3Surahs
            .where((index) => index > selectedMp3Surah)
            .toList()
          ..sort();

        if (next.isNotEmpty && mounted) {
          unawaited(_playMp3Surah(next.first));
        }
      } finally {
        _mp3HandlingCompletion = false;
      }
    });
  }

  Future<void> _playMp3Surah(int index) async {
    if (index < 0 || index >= 114) return;

    try {
      final file = await _mp3FileFor(index);
      if (!await file.exists()) {
        throw Exception('ဒီ Surah ကို အရင် Download လုပ်ပါ။');
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('mentor_mp3_selected_surah', index);

      await _quranAudioPlayer.setFilePath(file.path);
      if (!mounted) return;

      setState(() {
        selectedMp3Surah = index;
        mp3NowPlaying = _quranSurahStarts[index].key;
        mp3Error = null;
      });

      await _quranAudioPlayer.play();
    } catch (e) {
      if (mounted) {
        setState(() => mp3Error = 'ဖွင့်မရပါ: $e');
      }
    }
  }

  Future<void> _deleteMp3Surah(int index) async {
    try {
      if (selectedMp3Surah == index) {
        await _quranAudioPlayer.stop();
      }

      final file = await _mp3FileFor(index);
      if (await file.exists()) await file.delete();

      downloadedMp3Surahs.remove(index);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        'mentor_downloaded_quran_surahs',
        downloadedMp3Surahs.map((e) => e.toString()).toList(),
      );

      if (mounted) {
        setState(() {
          if (selectedMp3Surah == index) mp3NowPlaying = null;
          mp3Error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => mp3Error = 'ဖျက်မရပါ: $e');
    }
  }

  Future<void> _playNextMp3Surah() async {
    final next = selectedMp3Surah + 1;
    if (next < 114 && downloadedMp3Surahs.contains(next)) {
      await _playMp3Surah(next);
    }
  }

  Future<void> _playPreviousMp3Surah() async {
    final previous = selectedMp3Surah - 1;
    if (previous >= 0 && downloadedMp3Surahs.contains(previous)) {
      await _playMp3Surah(previous);
    }
  }




  static const Map<String, Map<String, List<double>>> myanmarCities = {
    'ကချင်ပြည်နယ်': {
      'မြစ်ကြီးနား': [25.3833, 97.4000],
      'ဗန်းမော်': [24.2667, 97.2333],
      'ပူတာအို': [27.3333, 97.4167],
    },
    'ကယားပြည်နယ်': {
      'လွိုင်ကော်': [19.6742, 97.2094],
      'ဘောလခဲ': [19.2833, 97.2167],
    },
    'ကရင်ပြည်နယ်': {
      'ဘားအံ': [16.8895, 97.6348],
      'မြဝတီ': [16.6891, 98.5089],
      'ကော့ကရိတ်': [16.5667, 98.2500],
    },
    'ချင်းပြည်နယ်': {
      'ဟားခါး': [22.6500, 93.6167],
      'ဖလမ်း': [22.9167, 93.6833],
      'မင်းတပ်': [21.3833, 93.9667],
    },
    'မွန်ပြည်နယ်': {
      'မော်လမြိုင်': [16.4905, 97.6283],
      'သထုံ': [16.9200, 97.3700],
      'ရေး': [15.2500, 97.8500],
    },
    'ရခိုင်ပြည်နယ်': {
      'စစ်တွေ': [20.1500, 92.9000],
      'ကျောက်ဖြူ': [19.4333, 93.5500],
      'သံတွဲ': [18.4667, 94.3667],
    },
    'ရှမ်းပြည်နယ်': {
      'တောင်ကြီး': [20.7833, 97.0333],
      'လားရှိုး': [22.9333, 97.7500],
      'ကျိုင်းတုံ': [21.2833, 99.6000],
      'တာချီလိတ်': [20.4500, 99.8833],
    },
    'ဧရာဝတီတိုင်းဒေသကြီး': {
      'ပုသိမ်': [16.7792, 94.7321],
      'ဟင်္သာတ': [17.6500, 95.4667],
      'မအူပင်': [16.7333, 95.6500],
    },
    'ပဲခူးတိုင်းဒေသကြီး': {
      'ပဲခူး': [17.3352, 96.4814],
      'ပြည်': [18.8240, 95.2221],
      'တောင်ငူ': [18.9429, 96.4341],
    },
    'မကွေးတိုင်းဒေသကြီး': {
      'မကွေး': [20.1500, 94.9333],
      'ပခုက္ကူ': [21.3333, 95.0833],
      'ချောက်': [20.9000, 94.8167],
    },
    'မန္တလေးတိုင်းဒေသကြီး': {
      'မန္တလေး': [21.9588, 96.0891],
      'ပြင်ဦးလွင်': [22.0333, 96.4667],
      'မြင်းခြံ': [21.4667, 95.3833],
    },
    'စစ်ကိုင်းတိုင်းဒေသကြီး': {
      'မုံရွာ': [22.1167, 95.1333],
      'ကလေး': [23.1880, 94.0750],
      'ရွှေဘို': [22.5667, 95.7000],
    },
    'တနင်္သာရီတိုင်းဒေသကြီး': {
      'ထားဝယ်': [14.0833, 98.2000],
      'မြိတ်': [12.4333, 98.6000],
      'ကော့သောင်း': [9.9833, 98.5500],
    },
    'ရန်ကုန်တိုင်းဒေသကြီး': {
      'ရန်ကုန်': [16.8409, 96.1735],
    },
    'နေပြည်တော် ပြည်ထောင်စုနယ်မြေ': {
      'နေပြည်တော်': [19.7633, 96.0785],
    },
  };
  String hijriCountry = 'Myanmar';
  int hijriAdjustmentDays = 0;
  bool showDuaSearch = false;
  bool showDuaSettings = false;
  final TextEditingController duaSearchController = TextEditingController();
  int hijriMonthOffset = 0;
  DateTime? selectedHijriCalendarDate;
  bool zakatHawlCompleted = false;
  bool zakatCalculated = false;
  final TextEditingController zakatNisabController = TextEditingController(text: '7500000');
  List<Map<String, dynamic>> zakatPayments = [];
  final Map<String, TextEditingController> zakatInputs = {
    'cash': TextEditingController(),
    'bank': TextEditingController(),
    'goldGrams': TextEditingController(),
    'goldPrice': TextEditingController(),
    'silverGrams': TextEditingController(),
    'silverPrice': TextEditingController(),
    'businessStock': TextEditingController(),
    'receivable': TextEditingController(),
    'investments': TextEditingController(),
    'otherAssets': TextEditingController(),
    'shortDebts': TextEditingController(),
  };

  @override
  void initState() {
    super.initState();
    _setupMp3CompletionListener();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => now = DateTime.now());
        if (position != null && prayerDateKey != DateFormat('yyyy-MM-dd').format(now)) {
          _recalculatePrayerTimesForDate();
        }
        updateAutomaticTaskStatuses();
      }
    });
    _loadSavedCityOrGps();
  _loadPrayerNotificationPreferences();
  _loadNotificationSoundPreference();
    loadTaskData();
    _loadHijriPreferences();
    _loadArabicDisplayPreferences();
    _loadKalimahDuroodSize();
    _loadLamAlifEditorPreferences();
    _loadArabicTextOverrides();
    _loadMeaningTextOverrides();
    _loadTitleTextOverrides();
    _loadNotes();
    _loadQuranPdfPreferences();
    _loadMp3Preferences();
    _loadZakatPayments();
    _loadZakatNisab();
  }

  double get _kalimahDuroodArabicSize =>
      const [30.0, 36.0, 40.0][selectedKalimahDuroodSize];

  Future<void> _loadKalimahDuroodSize() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt('mentor_kalimah_durood_size') ?? 0;
    if (!mounted) return;
    setState(() {
      selectedKalimahDuroodSize = saved.clamp(0, 2).toInt();
    });
  }

  Future<void> _saveKalimahDuroodSize() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      'mentor_kalimah_durood_size',
      selectedKalimahDuroodSize,
    );
  }

  double get _quranArabicSize => const [22.0, 25.0, 29.0][selectedArabicFontSize];
  double get _quranHeaderArabicSize => const [19.0, 22.0, 26.0][selectedArabicFontSize];
  double get _quranEndMarkSize => const [16.0, 19.0, 22.0][selectedArabicFontSize];
  double get _duaArabicSize => const [26.0, 30.0, 34.0][selectedDuaArabicFontSize];

  Future<void> _loadArabicDisplayPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedFont = prefs.getString('mentor_arabic_font') ?? 'Amiri';
    final savedSize = prefs.getInt('mentor_arabic_font_size') ?? 1;
    final savedDuaSize = prefs.getInt('mentor_dua_arabic_font_size') ?? 1;
    if (!mounted) return;
    setState(() {
      selectedArabicFont = arabicFontOptions.containsKey(savedFont) ? savedFont : 'Amiri';
      selectedArabicFontSize = savedSize.clamp(0, 2).toInt();
      selectedDuaArabicFontSize = savedDuaSize.clamp(0, 2).toInt();
    });
  }

  Future<void> _saveArabicDisplayPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_arabic_font', selectedArabicFont);
    await prefs.setInt('mentor_arabic_font_size', selectedArabicFontSize);
    await prefs.setInt('mentor_dua_arabic_font_size', selectedDuaArabicFontSize);
  }

  Widget _duaFontSizeControl() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'ဒုအာ အာရဗီစာလုံးအရွယ်',
              style: TextStyle(
                color: emerald,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<int>(value: 0, label: Text('အသေး')),
              ButtonSegment<int>(value: 1, label: Text('အလတ်')),
              ButtonSegment<int>(value: 2, label: Text('အကြီး')),
            ],
            selected: {selectedDuaArabicFontSize},
            onSelectionChanged: (values) {
              setState(() => selectedDuaArabicFontSize = values.first);
              _saveArabicDisplayPreferences();
            },
          ),
        ],
      ),
    );
  }

  Widget _duaSettingsButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Align(
        alignment: Alignment.centerRight,
        child: IconButton(
          tooltip: 'Dua Settings',
          onPressed: () => setState(() => showDuaSettings = true),
          icon: Icon(
            Icons.settings_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }

  Widget duaSettingsPage() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => showDuaSettings = false),
                icon: Icon(
                  Icons.arrow_back,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              Expanded(
                child: Text(
                  'Dua Settings',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: _duaFontSizeControl(),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String get _selectedArabicFontFamily =>
      arabicFontOptions[selectedArabicFont] ?? 'Amiri';

  Future<void> _loadZakatNisab() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble('mentor_zakat_nisab_mmk');
    if (saved != null && mounted) {
      setState(() {
        zakatNisabController.text = NumberFormat('0.##').format(saved);
        zakatCalculated = false;
      });
    }
  }

  Future<void> _saveZakatNisab(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('mentor_zakat_nisab_mmk', value);
  }

  Future<void> _loadZakatPayments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('mentor_zakat_payments') ?? '[]';
    List<Map<String, dynamic>> loaded = [];
    try {
      loaded = (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } catch (_) {}
    if (!mounted) return;
    setState(() => zakatPayments = loaded);
  }

  Future<void> _saveZakatPayments() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_zakat_payments', jsonEncode(zakatPayments));
  }

  double _zakatPaidTotal() => zakatPayments.fold<double>(
      0, (sum, item) => sum + ((item['amount'] as num?)?.toDouble() ?? 0));

  Future<void> _editZakatPayment({int? index}) async {
    final old = index == null ? null : zakatPayments[index];
    final nameController = TextEditingController(text: old?['name']?.toString() ?? '');
    final amountController = TextEditingController(
        text: old == null ? '' : NumberFormat('0.##').format((old['amount'] as num).toDouble()));
    DateTime pickedDate = old == null
        ? DateTime.now()
        : DateTime.tryParse(old['date']?.toString() ?? '') ?? DateTime.now();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) => AlertDialog(
          title: Text(old == null ? 'ဇကားသ် ပေးချေမှုထည့်ရန်' : 'စာရင်းပြင်ရန်'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'လက်ခံသူအမည်'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'အမည်ထည့်ပါ' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'ပေးချေသည့်ငွေ', suffixText: 'MMK'),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '').trim());
                    return n == null || n <= 0 ? 'မှန်ကန်သောငွေပမာဏထည့်ပါ' : null;
                  },
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_month, color: emerald),
                  title: const Text('ပေးချေသည့်နေ့'),
                  subtitle: Text(DateFormat('dd-MM-yyyy').format(pickedDate)),
                  onTap: () async {
                    final chosen = await showDatePicker(
                      context: context,
                      initialDate: pickedDate,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (chosen != null) refreshDialog(() => pickedDate = chosen);
                  },
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('မလုပ်တော့ပါ')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: emerald),
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true);
              },
              child: const Text('သိမ်းမည်'),
            ),
          ],
        ),
      ),
    );
    if (result == true && mounted) {
      final entry = <String, dynamic>{
        'name': nameController.text.trim(),
        'amount': double.parse(amountController.text.replaceAll(',', '').trim()),
        'date': DateFormat('yyyy-MM-dd').format(pickedDate),
      };
      setState(() {
        if (index == null) {
          zakatPayments.add(entry);
        } else {
          zakatPayments[index] = entry;
        }
      });
      await _saveZakatPayments();
    }
    nameController.dispose();
    amountController.dispose();
  }

  Future<void> _deleteZakatPayment(int index) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('စာရင်းဖျက်မလား?'),
        content: const Text('ဒီပေးချေမှုမှတ်တမ်းကို ဖျက်မှာ သေချာပါသလား။'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('မဖျက်ပါ')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ဖျက်မည်')),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => zakatPayments.removeAt(index));
      await _saveZakatPayments();
    }
  }

  Future<void> _showZakatLedger(double zakatDue) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refreshDialog) {
          final paid = _zakatPaidTotal();
          final remaining = math.max(0.0, zakatDue - paid);
          return AlertDialog(
            title: const Text('ဇကားသ်ရှင်းတမ်း'),
            content: SizedBox(
              width: double.maxFinite,
              height: 480,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFFDCE6D9), borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    _ledgerAmountLine('ပေးရမည့်စုစုပေါင်း', zakatDue),
                    _ledgerAmountLine('ပေးပြီးငွေ', paid),
                    const Divider(),
                    _ledgerAmountLine('ကျန်ငွေ', remaining, bold: true),
                  ]),
                ),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerRight, child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: emerald),
                  onPressed: () async {
                    await _editZakatPayment();
                    refreshDialog(() {});
                  },
                  icon: const Icon(Icons.add), label: const Text('စာရင်းထည့်ရန်'),
                )),
                const SizedBox(height: 6),
                Flexible(
                  child: zakatPayments.isEmpty
                      ? const Padding(padding: EdgeInsets.all(18), child: Text('ပေးချေမှုစာရင်း မရှိသေးပါ။'))
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: zakatPayments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final item = zakatPayments[i];
                            final date = DateTime.tryParse(item['date']?.toString() ?? '') ?? DateTime.now();
                            final amount = (item['amount'] as num?)?.toDouble() ?? 0;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(item['name']?.toString() ?? ''),
                              subtitle: Text(DateFormat('dd-MM-yyyy').format(date)),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(_mmk(amount), style: const TextStyle(fontWeight: FontWeight.bold, color: emerald)),
                                PopupMenuButton<String>(
                                  onSelected: (choice) async {
                                    if (choice == 'edit') await _editZakatPayment(index: i);
                                    if (choice == 'delete') await _deleteZakatPayment(i);
                                    refreshDialog(() {});
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(value: 'edit', child: Text('ပြင်ရန်')),
                                    PopupMenuItem(value: 'delete', child: Text('ဖျက်ရန်')),
                                  ],
                                ),
                              ]),
                            );
                          },
                        ),
                ),
              ]),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('ပိတ်မည်'))],
          );
        },
      ),
    );
  }

  Widget _ledgerAmountLine(String label, double amount, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [
      Expanded(child: Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
      Text(_mmk(amount), style: TextStyle(fontWeight: FontWeight.bold, color: bold ? emerald : emerald)),
    ]),
  );


  Future<void> _loadPrayerNotificationPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled =
        prefs.getBool('mentor_prayer_notifications_enabled') ?? true;
    if (!mounted) return;
    setState(() => prayerNotificationsEnabled = enabled);
    if (!enabled) await mentorNotifications.cancelAll();
  }

  Future<void> _setPrayerNotificationsEnabled(bool enabled) async {
    setState(() => prayerNotificationsEnabled = enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('mentor_prayer_notifications_enabled', enabled);
    if (enabled) {
      await _schedulePrayerNotifications();
    } else {
      await mentorNotifications.cancelAll();
    }
  }


  Future<void> _loadNotificationSoundPreference() async {
    final prefs = await SharedPreferences.getInstance();
    final uri = prefs.getString('mentor_notification_sound_uri');
    final name = prefs.getString('mentor_notification_sound_name');
    var channelId =
        prefs.getString('mentor_notification_sound_channel_id');

    if (uri != null && uri.isNotEmpty &&
        (channelId == null || channelId.isEmpty)) {
      channelId =
          'mentor_prayer_custom_${DateTime.now().microsecondsSinceEpoch}';
      await prefs.setString(
        'mentor_notification_sound_channel_id',
        channelId,
      );
    }

    if (!mounted) return;
    setState(() {
      notificationSoundUri = uri;
      notificationSoundName = name;
      notificationSoundChannelId = channelId;
    });

    if (prayerNotificationsEnabled && position != null) {
      await _schedulePrayerNotifications();
    }
  }

  Future<void> _selectNotificationSound() async {
    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['mp3'],
      );

      if (result == null || result.path == null) return;

      final uri = await _notificationSoundChannel.invokeMethod<String>(
        'saveNotificationSound',
        {'path': result.path!},
      );

      if (uri == null || uri.isEmpty) {
        throw Exception('အသံဖိုင် သိမ်းဆည်း၍ မရပါ။');
      }

      final channelId =
          'mentor_prayer_custom_${DateTime.now().microsecondsSinceEpoch}';
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('mentor_notification_sound_uri', uri);
      await prefs.setString('mentor_notification_sound_name', result.name);
      await prefs.setString(
        'mentor_notification_sound_channel_id',
        channelId,
      );

      if (!mounted) return;
      setState(() {
        notificationSoundUri = uri;
        notificationSoundName = result.name;
        notificationSoundChannelId = channelId;
      });

      if (prayerNotificationsEnabled) {
        await _schedulePrayerNotifications();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notification အသံဖိုင် သိမ်းပြီးပါပြီ။')),
      );
    } catch (e) {
      debugPrint('Notification sound selection failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('အသံဖိုင်ရွေးမရပါ: $e')),
      );
    }
  }

  Widget notificationSettingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(children: [
          IconButton(
            onPressed: () => setState(
              () => showNotificationSettingsFromMore = false,
            ),
            icon: const Icon(Icons.arrow_back, color: emerald),
          ),
          const Expanded(
            child: Text(
              'Notification Settings',
              style: TextStyle(
                color: emerald,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: mentorCream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withOpacity(.5)),
          ),
          child: SwitchListTile(
            value: prayerNotificationsEnabled,
            activeColor: emerald,
            title: const Text(
              'နမားဇ် အချိန်အသိပေးချက်',
              style: TextStyle(
                color: emerald,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: const Text(
              'ဖဂျရ်၊ ဇိုဟိုရ်၊ အဆွရ်၊ မဂ်ရိဗ်၊ အိရှာ',
              style: TextStyle(color: emerald),
            ),
            onChanged: _setPrayerNotificationsEnabled,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mentorCream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withOpacity(.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Notification အသံ (MP3)',
                style: TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                notificationSoundName ?? 'MP3 အသံဖိုင် မရွေးရသေးပါ။',
                style: const TextStyle(color: emerald, fontSize: 13),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _selectNotificationSound,
                icon: const Icon(Icons.audio_file),
                label: Text(
                  notificationSoundName == null
                      ? 'MP3 အသံဖိုင် ရွေးရန်'
                      : 'အခြား MP3 ဖိုင် ပြောင်းရွေးရန်',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: emerald,
                  side: const BorderSide(color: emerald),
                ),
              ),
              const Text(
                'ရွေးထားသောအသံကို နမားဇ် ၅ ကြိမ်လုံးတွင် အသုံးပြုပါမည်။',
                style: TextStyle(color: emerald, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _sendTestNotification,
            icon: const Icon(Icons.notifications_active),
            label: const Text('Test Notification စမ်းသပ်ရန်'),
            style: ElevatedButton.styleFrom(
              backgroundColor: emerald,
              foregroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'အသိပေးချက်သည် နေ့စဉ် နမားဇ် ၅ ကြိမ်အတွက်သာ ဖြစ်ပါသည်။',
          style: TextStyle(color: emerald, fontSize: 13),
        ),
      ],
    );
  }

  Future<String> _ensurePrayerNotificationChannel() async {
    final uri = notificationSoundUri;
    final hasCustomSound = uri != null && uri.isNotEmpty;
    final channelId = hasCustomSound
        ? (notificationSoundChannelId ?? 'mentor_prayer_custom')
        : 'mentor_prayer_times';

    final android = mentorNotifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        'နမားဇ် အချိန်အသိပေးချက်',
        description: 'နေ့စဉ် နမားဇ် ၅ ကြိမ်အတွက် အသိပေးချက်',
        importance: Importance.high,
        playSound: true,
        sound: hasCustomSound
            ? UriAndroidNotificationSound(uri)
            : null,
      ),
    );

    return channelId;
  }

  Future<void> _sendTestNotification() async {
    try {
      final android = mentorNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      final granted = await android?.requestNotificationsPermission();

      if (granted == false) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification Permission ပိတ်ထားပါတယ်။')),
        );
        return;
      }

      final channelId = await _ensurePrayerNotificationChannel();

      await mentorNotifications.show(
        999999,
        'MENTOR • Test Notification',
        'အသိပေးချက် စမ်းသပ်မှု အောင်မြင်ပါသည်။',
        NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            'နမားဇ် အချိန်အသိပေးချက်',
            channelDescription: 'နေ့စဉ် နမားဇ် ၅ ကြိမ်အတွက် အသိပေးချက်',
            icon: 'ic_notification',
            importance: Importance.max,
            priority: Priority.max,
            sound: notificationSoundUri != null &&
                    notificationSoundUri!.isNotEmpty
                ? UriAndroidNotificationSound(notificationSoundUri!)
                : null,
          ),
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Test Notification ပို့ပြီးပါပြီ။')),
      );
    } catch (e) {
      debugPrint('MENTOR test notification failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Notification Error: $e')),
      );
    }
  }

  Future<void> _schedulePrayerNotifications() async {
    if (!prayerNotificationsEnabled) {
      await mentorNotifications.cancelAll();
      return;
    }
    final currentPosition = position;
    if (currentPosition == null) return;
    try {
      final android = mentorNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      final channelId = await _ensurePrayerNotificationChannel();

      // Refresh the next 14 days whenever prayer times are recalculated.
      // Inexact alarms avoid requiring the special exact-alarm permission.
      await mentorNotifications.cancelAll();
      final coordinates = Coordinates(
        currentPosition.latitude,
        currentPosition.longitude,
      );
      final params = CalculationMethod.karachi.getParameters()
        ..madhab = Madhab.hanafi;
      const prayerNames = <String>[
        'ဖဂျရ်',
        'ဇိုဟိုရ်',
        'အဆွရ်',
        'မဂ်ရိဗ်',
        'အိရှာ',
      ];
      for (var day = 0; day < 14; day++) {
        final date = DateTime(now.year, now.month, now.day)
            .add(Duration(days: day));
        final times = PrayerTimes(
          coordinates,
          DateComponents(date.year, date.month, date.day),
          params,
        );
        final prayerDates = <DateTime>[
          times.fajr,
          times.dhuhr,
          times.asr,
          times.maghrib.add(const Duration(minutes: 3)),
          times.isha,
        ];
        for (var i = 0; i < prayerDates.length; i++) {
          final prayerDate = prayerDates[i];
          if (!prayerDate.isAfter(DateTime.now())) continue;
          final id = (day * 5) + i + 1;
          await mentorNotifications.zonedSchedule(
            id,
            'MENTOR • နမားဇ်အချိန်',
            '${prayerNames[i]} အချိန် ရောက်ပါပြီ။',
            tz.TZDateTime.from(prayerDate, tz.local),
            NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              'နမားဇ် အချိန်အသိပေးချက်',
              channelDescription: 'နေ့စဉ် နမားဇ် ၅ ကြိမ်အတွက် အသိပေးချက်',
              icon: 'ic_notification',
              importance: Importance.high,
              priority: Priority.high,
              sound: notificationSoundUri != null &&
                      notificationSoundUri!.isNotEmpty
                  ? UriAndroidNotificationSound(notificationSoundUri!)
                  : null,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      }
    } catch (e) {
      debugPrint('MENTOR prayer notification scheduling failed: $e');
    }
  }

  void _recalculatePrayerTimesForDate() {
    final currentPosition = position;
    if (currentPosition == null) return;
    final coordinates = Coordinates(currentPosition.latitude, currentPosition.longitude);
    final params = CalculationMethod.karachi.getParameters()
      ..madhab = Madhab.hanafi;
    final todayTimes = PrayerTimes.today(coordinates, params);
    final tomorrowTimes = PrayerTimes(
      coordinates,
      DateComponents.from(now.add(const Duration(days: 1))),
      params,
    );
    final yesterdayTimes = PrayerTimes(
      coordinates,
      DateComponents.from(now.subtract(const Duration(days: 1))),
      params,
    );
    setState(() {
      prayerTimes = todayTimes;
      tomorrowFajr = tomorrowTimes.fajr;
      yesterdayIsha = yesterdayTimes.isha;
      prayerDateKey = DateFormat('yyyy-MM-dd').format(now);
    });
    _schedulePrayerNotifications();
  }

  @override
  void dispose() {
    timer?.cancel();
    _mp3CompletionSubscription?.cancel();
    unawaited(_quranAudioPlayer.dispose());
    for (final controller in zakatInputs.values) {
      controller.dispose();
    }
    zakatNisabController.dispose();
    duaSearchController.dispose();
    _lamRawController.dispose();
    _lamPresentationController.dispose();
    _lamCodePointsController.dispose();
    _arabicEditorController.dispose();
    _meaningEditorController.dispose();
    _titleEditorController.dispose();
    _noteTitleController.dispose();
    _noteContentController.dispose();
    duaPageController?.dispose();
    kalimahPageController?.dispose();
    quranPdfController?.dispose();
    masnoonDuaPageController?.dispose();
    quranPageSearchController.dispose();
    super.dispose();
  }


  Future<void> _loadSavedCityOrGps() async {
    final prefs = await SharedPreferences.getInstance();
    final region = prefs.getString('mentor_manual_region');
    final selectedCity = prefs.getString('mentor_manual_city');

    if (region != null &&
        selectedCity != null &&
        myanmarCities[region]?[selectedCity] != null) {
      await _applySelectedCity(region, selectedCity);
    } else {
      await getLocation();
    }
  }

  Future<void> _applySelectedCity(String region, String selectedCity) async {
    final coordinates = myanmarCities[region]?[selectedCity];
    if (coordinates == null) return;

    final selectedPosition = Position(
      longitude: coordinates[1],
      latitude: coordinates[0],
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

    if (!mounted) return;
    setState(() {
      position = selectedPosition;
      city = '$selectedCity၊ $region';
      loading = false;
      error = '';
    });
    _recalculatePrayerTimesForDate();
  }

  Future<void> showMyanmarCityPicker() async {
    String selectedRegion = myanmarCities.keys.first;
    String selectedCity = myanmarCities[selectedRegion]!.keys.first;

    final prefs = await SharedPreferences.getInstance();
    final savedRegion = prefs.getString('mentor_manual_region');
    final savedCity = prefs.getString('mentor_manual_city');

    if (savedRegion != null && myanmarCities.containsKey(savedRegion)) {
      selectedRegion = savedRegion;
      if (savedCity != null &&
          myanmarCities[savedRegion]!.containsKey(savedCity)) {
        selectedCity = savedCity;
      } else {
        selectedCity = myanmarCities[savedRegion]!.keys.first;
      }
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, dialogSetState) {
            final cityNames = myanmarCities[selectedRegion]!.keys.toList();
            if (!cityNames.contains(selectedCity)) {
              selectedCity = cityNames.first;
            }

            return AlertDialog(
              backgroundColor: mentorCream,
              title: const Text(
                'မြို့ရွေးချယ်ရန်',
                style: TextStyle(color: emerald, fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedRegion,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'တိုင်းဒေသကြီး / ပြည်နယ်',
                    ),
                    items: myanmarCities.keys.map((region) {
                      return DropdownMenuItem(
                        value: region,
                        child: Text(region),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      dialogSetState(() {
                        selectedRegion = value;
                        selectedCity = myanmarCities[value]!.keys.first;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    value: selectedCity,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'မြို့'),
                    items: cityNames.map((name) {
                      return DropdownMenuItem(
                        value: name,
                        child: Text(name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        dialogSetState(() => selectedCity = value);
                      }
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('မလုပ်တော့ပါ'),
                ),
                FilledButton(
                  onPressed: () async {
                    await prefs.setString('mentor_manual_region', selectedRegion);
                    await prefs.setString('mentor_manual_city', selectedCity);
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    await _applySelectedCity(selectedRegion, selectedCity);
                  },
                  style: FilledButton.styleFrom(backgroundColor: emerald),
                  child: const Text('ရွေးချယ်မည်'),
                ),
              ],
            );
          },
        );
      },
    );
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
      final tomorrowTimes = PrayerTimes(
        coordinates,
        DateComponents.from(DateTime.now().add(const Duration(days: 1))),
        params,
      );
      final yesterdayTimes = PrayerTimes(
        coordinates,
        DateComponents.from(DateTime.now().subtract(const Duration(days: 1))),
        params,
      );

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

      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('mentor_manual_region');
      await prefs.remove('mentor_manual_city');

      if (!mounted) return;
      setState(() {
        position = result;
        prayerTimes = times;
        tomorrowFajr = tomorrowTimes.fajr;
        yesterdayIsha = yesterdayTimes.isha;
        prayerDateKey = DateFormat('yyyy-MM-dd').format(DateTime.now());
        city = cityName;
        loading = false;
      });
      _schedulePrayerNotifications();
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
    final maghrib = prayerTimes!.maghrib.add(const Duration(minutes: 3));
    return [
      MapEntry('Fajr', prayerTimes!.fajr),
      MapEntry('Sunrise', prayerTimes!.sunrise),
      MapEntry('Dhuhr', prayerTimes!.dhuhr),
      MapEntry('Asr', prayerTimes!.asr),
      MapEntry('Maghrib', maghrib),
      MapEntry('Isha', prayerTimes!.isha),
    ];
  }

  List<(String, DateTime?, String)> get prayerTimetableRows {
    final times = prayerTimes;
    if (times == null) {
      return const [
        ('စဲဟ်ရီ', null, 'السحور'),
        ('ဖဂျရ်', null, 'الفجر'),
        ('နေထွက်', null, 'الشروق'),
        ('မွန်းတည့်', null, 'الزوال'),
        ('ဇိုဟိုရ်', null, 'الظهر'),
        ('အဆွရ်', null, 'العصر'),
        ('နေဝင်', null, 'الغروب'),
        ('မဂ်ရိဗ်', null, 'المغرب'),
        ('အိရှာ', null, 'العشاء'),
        ('သဟဂ်ျဂျွတ်', null, 'التهجد'),
      ];
    }
    final fajrTomorrow = tomorrowFajr;
    final maghrib = times.maghrib.add(const Duration(minutes: 3));
    final nightEnd = fajrTomorrow ?? times.fajr.add(const Duration(days: 1));
    final nightDuration = nightEnd.difference(maghrib);
    final tahajjudStart = maghrib.add(Duration(seconds: (nightDuration.inSeconds * 2 / 3).round()));
    return [
      ('စဲဟ်ရီ', times.fajr.subtract(const Duration(minutes: 10)), 'السحور'),
      ('ဖဂျရ်', times.fajr, 'الفجر'),
      ('နေထွက်', times.sunrise, 'الشروق'),
      ('မွန်းတည့်', times.dhuhr.subtract(const Duration(minutes: 5)), 'الزوال'),
      ('ဇိုဟိုရ်', times.dhuhr, 'الظهر'),
      ('အဆွရ်', times.asr, 'العصر'),
      ('နေဝင်', times.maghrib, 'الغروب'),
      ('မဂ်ရိဗ်', maghrib, 'المغرب'),
      ('အိရှာ', times.isha, 'العشاء'),
      ('သဟဂ်ျဂျွတ်', tahajjudStart, 'التهجد'),
    ];
  }

  MapEntry<String, DateTime>? get activePrayerWindow {
    final times = prayerTimes;
    if (times == null) return null;
    final maghrib = times.maghrib.add(const Duration(minutes: 3));

    // Isha remains the current prayer window after midnight until today's Fajr.
    if (yesterdayIsha != null &&
        !now.isBefore(yesterdayIsha!) && now.isBefore(times.fajr)) {
      return MapEntry('Isha', times.fajr);
    }
    if (!now.isBefore(times.fajr) && now.isBefore(times.sunrise)) {
      return MapEntry('Fajr', times.sunrise);
    }
    if (!now.isBefore(times.dhuhr) && now.isBefore(times.asr)) {
      return MapEntry('Dhuhr', times.asr);
    }
    if (!now.isBefore(times.asr) && now.isBefore(maghrib)) {
      return MapEntry('Asr', maghrib);
    }
    if (!now.isBefore(maghrib) && now.isBefore(times.isha)) {
      return MapEntry('Maghrib', times.isha);
    }
    if (!now.isBefore(times.isha) && tomorrowFajr != null && now.isBefore(tomorrowFajr!)) {
      return MapEntry('Isha', tomorrowFajr!);
    }
    return null;
  }

  MapEntry<String, DateTime>? get nextPrayer {
    final times = prayerTimes;
    if (times == null) return null;
    final maghrib = times.maghrib.add(const Duration(minutes: 3));
    final candidates = <MapEntry<String, DateTime>>[
      MapEntry('Fajr', times.fajr),
      MapEntry('Dhuhr', times.dhuhr),
      MapEntry('Asr', times.asr),
      MapEntry('Maghrib', maghrib),
      MapEntry('Isha', times.isha),
      if (tomorrowFajr != null) MapEntry('Fajr', tomorrowFajr!),
    ];
    for (final prayer in candidates) {
      if (prayer.value.isAfter(now)) return prayer;
    }
    return null;
  }

  MapEntry<String, DateTime>? get displayedPrayer => activePrayerWindow ?? nextPrayer;
  bool get isPrayerWindowActive => activePrayerWindow != null;
  DateTime? get prayerCountdownTarget => activePrayerWindow?.value ?? nextPrayer?.value;

  String get countdown {
    final target = prayerCountdownTarget;
    if (target == null) return '--:--:--';
    final difference = target.difference(now);
    final hours = difference.inHours;
    final minutes = difference.inMinutes % 60;
    final seconds = difference.inSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Future<bool> _handleSystemBack() async {
    if (selectedIndex == 5 && showIslamicBooksFromMore) {
      if (showIslamicPdfManager) {
        setState(() => showIslamicPdfManager = false);
      } else if (showIslamicBookReader) {
        await _closeIslamicBookReader();
      } else if (showIslamicChapterList) {
        await _closeIslamicChapterList();
      } else if (selectedIslamicBookId != null) {
        _closeIslamicBookCover();
      } else {
        islamicBookPdfController?.dispose();
        islamicBookPdfController = null;
        setState(() {
          showIslamicBooksFromMore = false;
          showIslamicChapterList = false;
          _islamicBooksLoaded = false;
        });
      }
      return false;
    }

    if (selectedIndex == 3) {
      if (showQuranReader) {
        if (showQuranControls) { setState(() => showQuranControls = false); return false; }
        quranPdfController?.dispose();
        quranPdfController = null;
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
        setState(() { showQuranReader = false; });
        return false;
      }
    }
    if (selectedIndex == 2) {
      if (showDuaSettings) { setState(() => showDuaSettings = false); return false; }
      if (showDuaSearch) { setState(() => showDuaSearch = false); return false; }
      if (showLamAlifTest) {
        setState(() {
          if (_isNoteEditorOpen) {
            _isNoteEditorOpen = false;
          } else {
            showLamAlifTest = false;
          }
        });
        return false;
      }
      if (showDuroodIbrahim) {
        setState(() => showDuroodIbrahim = false);
        return false;
      }
      if (showKalimahs) {
        if (selectedKalimah != null) {
          setState(() { selectedKalimah = null; kalimahPageController?.dispose(); kalimahPageController = null; });
          return false;
        }
        setState(() => showKalimahs = false);
        return false;
      }
      if (selectedDuaIndex != null) { setState(() => selectedDuaIndex = null); return false; }
      if (duaSection != -1) { setState(() => duaSection = -1); return false; }
    }
    if (selectedIndex == 5 && showQuranPdfSelectionFromSettings) {
      setState(() => showQuranPdfSelectionFromSettings = false);
      return false;
    }
    if (selectedIndex == 5 && (showIslamicBooksFromMore || showQiblaFromMore || showHijriCalendarFromMore || showNamazFromMore || showSettingsFromMore || showZakatFromMore || showNotificationSettingsFromMore)) {
      setState(() { showIslamicBooksFromMore = false; showQiblaFromMore = false; showHijriCalendarFromMore = false; showNamazFromMore = false; showSettingsFromMore = false; showZakatFromMore = false; showNotificationSettingsFromMore = false; });
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _handleSystemBack,
      child: Scaffold(
      body: SafeArea(top: !(selectedIndex == 3 && showQuranReader), bottom: !(selectedIndex == 3 && showQuranReader),
        child: IndexedStack(
          index: selectedIndex,
          children: [
            homePage(),
            mp3Page(),
            duaPage(),
            quranPage(),
            dailyTasksPage(),
            showIslamicBooksFromMore ? islamicBooksPage() :
          showNotificationSettingsFromMore ? notificationSettingsPage() : showZakatFromMore ? zakatPage() : showQiblaFromMore
                ? qiblaPage()
                : showHijriCalendarFromMore
                    ? hijriCalendarPage()
                    : showNamazFromMore
                        ? namazGuidePage()
                        : showQuranPdfSelectionFromSettings
                            ? quranPdfSelectionPage()
                            : showSettingsFromMore
                                ? settingsPage()
                                : morePage(),
          ],
        ),
      ),
        bottomNavigationBar: (selectedIndex == 3 && showQuranReader && !showQuranControls) ? null : NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          if (selectedIndex == 5 && showIslamicBooksFromMore) {
            islamicBookPdfController?.dispose();
            islamicBookPdfController = null;
            selectedIslamicBookId = null;
            selectedIslamicBookTitle = null;
            selectedIslamicChapterId = null;
            showIslamicBookReader = false;
            showIslamicChapterList = false;
            _islamicBooksLoaded = false;
          }
          setState(() {
            selectedIndex = index;
            showIslamicBooksFromMore = false;
            showQiblaFromMore = false;
            showHijriCalendarFromMore = false;
            showZakatFromMore = false;
            showNamazFromMore = false;
            showSettingsFromMore = false;
          showDuaSettings = false;
          showQuranPdfSelectionFromSettings = false;
            showNotificationSettingsFromMore = false;
          });
        },
        backgroundColor: Theme.of(context).colorScheme.surface,
        indicatorColor: Theme.of(context).colorScheme.secondaryContainer,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.headphones_outlined),
            label: 'MP3',
          ),
          NavigationDestination(
            icon: Icon(Icons.volunteer_activism_outlined),
            label: 'Dua',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: 'Qur’an',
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
    ));
  }


  Future<void> _loadHijriPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      hijriCountry = prefs.getString('mentor_hijri_country') ?? 'Myanmar';
      hijriAdjustmentDays = prefs.getInt('mentor_hijri_adjustment_$hijriCountry') ?? 0;
    });
  }

  Future<void> _saveHijriPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_hijri_country', hijriCountry);
    await prefs.setInt('mentor_hijri_adjustment_$hijriCountry', hijriAdjustmentDays);
  }

  HijriCalendar _hijriFor(DateTime date) =>
      HijriCalendar.fromDate(date.add(Duration(days: hijriAdjustmentDays)));

  HijriCalendar _currentHijriForNow() {
    final today = DateTime(now.year, now.month, now.day);
    final maghrib = prayerTimes?.maghrib;
    final afterMaghrib = maghrib != null &&
        DateUtils.isSameDay(maghrib, now) &&
        !now.isBefore(maghrib);
    return _hijriFor(
      afterMaghrib ? today.add(const Duration(days: 1)) : today,
    );
  }

  HijriCalendar _hijriForCalendarDate(DateTime date) =>
      DateUtils.isSameDay(date, now)
          ? _currentHijriForNow()
          : _hijriFor(date);

  String? _islamicEventLabel(HijriCalendar h) {
    if (h.hMonth == 1 && h.hDay == 1) return 'အစ္စလာမ်နှစ်သစ်ကူး';
    if (h.hMonth == 1 && h.hDay == 10) return 'အာရှုရာဟ်နေ့';
    if (h.hMonth == 7 && h.hDay == 27) return 'မေ့ရာဂျ်ည';
    if (h.hMonth == 8 && h.hDay == 15) return 'ရှာဗေဗရာအသ်';
    if (h.hMonth == 10 && h.hDay == 1) return 'အီးဒွလ်ဖိသိရ်';
    if (h.hMonth == 12 && h.hDay == 9) return 'အာရဖသ်';
    if (h.hMonth == 12 && h.hDay == 10) return 'အီးဒွလ်အဒ်ွဟာ';
    return null;
  }

  bool _isRamadanOddNight(HijriCalendar h) =>
      h.hMonth == 9 &&
      h.hDay >= 21 &&
      h.hDay <= 29 &&
      h.hDay.isOdd;

  String? _islamicDateMarker(HijriCalendar h) {
    if (_isRamadanOddNight(h)) return '✓';
    if (_islamicEventLabel(h) != null) return '⭐';
    return null;
  }

  String? _islamicDateDescription(HijriCalendar h) {
    if (_isRamadanOddNight(h)) {
      return 'ရမ်ဇာန် ${h.hDay} ရက်ည — လိုက်လသွလ်ကဒရ်ကို ရှာဖွေသောည';
    }
    return _islamicEventLabel(h);
  }

  String get _todayKey => DateFormat('yyyy-MM-dd').format(now);
  String get _yesterdayKey => DateFormat('yyyy-MM-dd').format(now.subtract(const Duration(days: 1)));

  Future<void> loadTaskData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('mentor_task_history') ?? '{}';
    Map<String, dynamic> history = {};
    try {
      history = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {}
    final today = Map<String, dynamic>.from(history[_todayKey] ?? {});
    if (!mounted) return;
    setState(() {
      taskHistory = history;
      taskData = today;
      hifzPage = (today['hifzPage'] as num?)?.toInt();
      tasksLoaded = true;
    });
    updateAutomaticTaskStatuses();
  }

  Future<void> saveTaskData() async {
    taskData['hifzPage'] = hifzPage;
    taskHistory[_todayKey] = Map<String, dynamic>.from(taskData);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_task_history', jsonEncode(taskHistory));
  }

  DateTime? _prayerDeadline(String key) {
    if (prayerTimes == null) return null;
    switch (key) {
      case 'Fajr': return prayerTimes!.sunrise;
      case 'Dhuhr': return prayerTimes!.asr;
      case 'Jumuah': return prayerTimes!.asr;
      case 'Asr': return prayerTimes!.maghrib.add(const Duration(minutes: 3));
      case 'Maghrib': return prayerTimes!.isha;
      case 'Isha': return DateTime(now.year, now.month, now.day, 23, 59, 59);
    }
    return null;
  }

  void updateAutomaticTaskStatuses() {
    if (!tasksLoaded) return;
    bool changed = false;
    for (final name in ['Fajr', if (now.weekday == DateTime.friday) 'Jumuah' else 'Dhuhr', 'Asr', 'Maghrib', 'Isha']) {
      if (taskData[name] == null) {
        final deadline = _prayerDeadline(name);
        if (deadline != null && now.isAfter(deadline)) {
          taskData[name] = false;
          changed = true;
        }
      }
    }
    for (final name in ['Yaseen', 'Waqiah', 'Mulk', 'Kahf', 'Muntakhab', 'Hikayat']) {
      if (taskData[name] == null && now.hour == 23 && now.minute >= 59) {
        taskData[name] = false;
        changed = true;
      }
    }
    if (changed) saveTaskData();
  }

  Future<void> setTaskStatus(String name, bool? value) async {
    setState(() => taskData[name] = value);
    await saveTaskData();
  }

  Widget _taskCheckRow(String title, String key, {String? subtitle}) {
    final value = taskData[key] as bool?;
    final missed = value == false;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (missed) const Padding(
            padding: EdgeInsets.only(right: 6),
            child: Text('မပြီးသေး', style: TextStyle(color: emerald, fontSize: 11)),
          ),
          Checkbox(
            value: value == true,
            tristate: false,
            activeColor: emerald,
            onChanged: (v) => setTaskStatus(key, v),
          ),
        ],
      ),
    );
  }

  Widget _taskCard({required String title, required IconData icon, required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: mentorCream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD6DCCB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: emerald),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  String _historyStatus(Map<String, dynamic> data, String key) {
    if (data[key] == true) return 'ပြီး';
    if (data[key] == false) return 'မပြီး';
    return 'မှတ်တမ်းမရှိ';
  }

  Widget dailyTasksPage() {
    if (!tasksLoaded) return const Center(child: CircularProgressIndicator());
    final isFriday = now.weekday == DateTime.friday;
    final completed = ['Fajr', if (isFriday) 'Jumuah' else 'Dhuhr', 'Asr','Maghrib','Isha','Yaseen','Waqiah','Mulk','Muntakhab','Hikayat', if (isFriday) 'Kahf']
        .where((k) => taskData[k] == true).length;
    final total = isFriday ? 11 : 10;
    final previousPage = (taskHistory[_yesterdayKey] as Map?)?['hifzPage'] as num?;
    final pagesRead = hifzPage != null
        ? (hifzPage! - (previousPage?.toInt() ?? 0)).clamp(0, 616)
        : 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
      children: [
        Row(children: [
          const Expanded(child: Text('Daily Tasks', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: emerald))),
          Text(DateFormat('EEE, dd MMM').format(now), style: const TextStyle(color: const Color(0xFF55745F))),
        ]),
        const SizedBox(height: 14),
        _taskCard(
          title: 'Today Progress',
          icon: Icons.track_changes,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$completed / $total completed', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: total == 0 ? 0 : completed / total, minHeight: 9, color: emerald, backgroundColor: const Color(0xFFDCE6D9)),
            ),
          ]),
        ),
        _taskCard(
          title: 'Namaz',
          icon: Icons.access_time,
          child: Column(children: [
            _taskCheckRow('Fajr', 'Fajr', subtitle: 'ဖဂျရ်'),
            if (isFriday) _taskCheckRow('Jumu‘ah', 'Jumuah', subtitle: 'ဂျူမုအဟ်') else _taskCheckRow('Dhuhr', 'Dhuhr', subtitle: 'ဇုဟ်ရ်'),
            _taskCheckRow('Asr', 'Asr', subtitle: 'အဆ်ရ်'),
            _taskCheckRow('Maghrib', 'Maghrib', subtitle: 'မဂ်ရိဗ်'),
            _taskCheckRow('Isha', 'Isha', subtitle: 'အိရှာ'),
            const Text('အမှန်ခြစ်ကို နောက်မှလည်း ပြန်ပြင်နိုင်ပါတယ်။', style: TextStyle(color: const Color(0xFF55745F), fontSize: 12)),
          ]),
        ),
        _taskCard(
          title: 'Qur\'an Tilawat',
          icon: Icons.menu_book,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('မနေ့က သိမ်းထားသော နောက်ဆုံးစာမျက်နှာ: ${previousPage?.toInt() ?? '-'}'),
            const SizedBox(height: 6),
            Text('ဒီနေ့ သိမ်းထားသော စာမျက်နှာ: ${hifzPage ?? '-'}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: emerald, fontSize: 17)),
            const SizedBox(height: 6),
            Text('ဒီနေ့ ဖတ်ရှုထားသော စာမျက်နှာအရေအတွက်: $pagesRead',
                style: const TextStyle(color: emerald)),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: () => setState(() { selectedIndex = 3; showQuranReader = false; }),
              icon: const Icon(Icons.menu_book),
              label: const Text('Qur\'an ဖတ်ရန်'),
            )),
          ]),
        ),
        _taskCard(
          title: 'Daily Surah',
          icon: Icons.auto_stories,
          child: Column(children: [
            _taskCheckRow('Surah Yaseen', 'Yaseen'),
            _taskCheckRow('Surah Waqiah', 'Waqiah'),
            _taskCheckRow('Surah Mulk', 'Mulk'),
            if (isFriday) _taskCheckRow('Surah Al-Kahf', 'Kahf'),
          ]),
        ),
        _taskCard(
          title: 'Taleem',
          icon: Icons.menu_book_outlined,
          child: Column(children: [
            _taskCheckRow('Muntakhab Ahadith (Taleem)', 'Muntakhab'),
            _taskCheckRow('Hikayat-e-Sahabah (Taleem)', 'Hikayat'),
          ]),
        ),
        _taskCard(
          title: 'Task History',
          icon: Icons.history,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (taskHistory.isEmpty)
              const Text('မှတ်တမ်း မရှိသေးပါ။')
            else
              ...taskHistory.keys.toList().reversed.take(14).map((day) {
                final data = Map<String, dynamic>.from(taskHistory[day] as Map);
                final done = data.values.where((v) => v == true).length;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(day),
                  subtitle: Text(
                    'ပြီးစီးသော task: $done\n'
                    'Yaseen: ${_historyStatus(data, 'Yaseen')}  •  '
                    'Waqiah: ${_historyStatus(data, 'Waqiah')}  •  '
                    'Mulk: ${_historyStatus(data, 'Mulk')}  •  '
                    'Muntakhab: ${_historyStatus(data, 'Muntakhab')}  •  '
                    'Hikayat: ${_historyStatus(data, 'Hikayat')}',
                    maxLines: 2,
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(day),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: data.entries.map((e) => ListTile(
                            dense: true,
                            title: Text(e.key == 'hifzPage' ? 'Hifz Page' : e.key),
                            trailing: e.key == 'hifzPage'
                                ? Text('${e.value}')
                                : Icon(e.value == true ? Icons.check_circle : Icons.cancel,
                                    color: e.value == true ? emerald : emerald),
                          )).toList(),
                        ),
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                    ),
                  ),
                );
              }),
          ]),
        ),
      ],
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
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: emerald,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.nightlight_round,
                    color: gold,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'NAMAZ TIME TABLE',
                    style: TextStyle(
                      color: emerald,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: .7,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh GPS location',
                  onPressed: getLocation,
                  icon: const Icon(Icons.refresh, color: emerald),
                ),
                IconButton(
                  tooltip: 'Notification Settings',
                  onPressed: () {
                    setState(() {
                      selectedIndex = 5;
                      showNotificationSettingsFromMore = true;
                      showSettingsFromMore = false;
                      showQiblaFromMore = false;
                      showHijriCalendarFromMore = false;
                      showNamazFromMore = false;
                      showZakatFromMore = false;
                    });
                  },
                  icon: const Icon(Icons.notifications_none, color: emerald),
                ),
                IconButton(
                  tooltip: 'Settings',
                  onPressed: () {
                    setState(() {
                      selectedIndex = 5;
                      showSettingsFromMore = true;
                      showNotificationSettingsFromMore = false;
                      showQiblaFromMore = false;
                      showHijriCalendarFromMore = false;
                      showNamazFromMore = false;
                      showZakatFromMore = false;
                    });
                  },
                  icon: const Icon(Icons.settings_outlined, color: emerald),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'Assalamu Alaikum',
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.bold,
                color: emerald,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFDCE6D9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: gold.withOpacity(.55)),
              ),
              child: Column(children: [
                Row(
  crossAxisAlignment: CrossAxisAlignment.center,
  children: [
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat('dd MMM').format(now).toUpperCase(),
            style: const TextStyle(color: emerald, fontWeight: FontWeight.bold, fontSize: 17),
          ),
          Text(
            DateFormat('yyyy').format(now),
            style: const TextStyle(color: emerald, fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ],
      ),
    ),
    Expanded(
      child: Text(
        DateFormat('EEEE').format(now),
        textAlign: TextAlign.center,
        style: const TextStyle(color: emerald, fontWeight: FontWeight.bold, fontSize: 17),
      ),
    ),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${_currentHijriForNow().hDay} ${_currentHijriForNow().getLongMonthName().toUpperCase()}',
            textAlign: TextAlign.right,
            style: const TextStyle(color: emerald, fontWeight: FontWeight.bold, fontSize: 17),
          ),
          Text(
            '${_currentHijriForNow().hYear}',
            textAlign: TextAlign.right,
            style: const TextStyle(color: emerald, fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ],
      ),
    ),
  ],
),
                const SizedBox(height: 7),
                InkWell(
              onTap: showMyanmarCityPicker,
              borderRadius: BorderRadius.circular(8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.location_on_outlined, color: emerald, size: 15),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      city,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: emerald, fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_drop_down, color: emerald, size: 18),
                ],
              ),
            ),
              ]),
            ),
            if (_islamicDateDescription(_currentHijriForNow()) != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: mentorCream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFD6DCCB)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isRamadanOddNight(_currentHijriForNow())
                            ? Icons.nightlight_round
                            : Icons.star_rounded,
                        color: const Color(0xFFD4AF37),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _islamicDateDescription(_currentHijriForNow())!,
                          style: const TextStyle(
                            color: emerald,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 22),
            const Text(
              'နမားဇ် အချိန်ဇယား',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: emerald),
            ),
            const SizedBox(height: 12),
            if (loading && prayerTimes == null)
              const Center(child: CircularProgressIndicator())
            else if (error.isNotEmpty && prayerTimes == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: mentorCream,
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
                  color: mentorCream,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: gold.withOpacity(.45)),
                ),
                child: Column(
                  children: prayerTimetableRows.map((row) {
                  final activeName = <String, String>{
                    'Fajr': 'ဖဂျရ်',
                    'Dhuhr': 'ဇိုဟိုရ်',
                    'Asr': 'အဆွရ်',
                    'Maghrib': 'မဂ်ရိဗ်',
                    'Isha': 'အိရှာ',
                  }[activePrayerWindow?.key];
                  final isActive = activeName != null && row.$1 == activeName;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(
                      color: isActive ? const Color(0xFFDCE6D9) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: isActive ? Border.all(color: gold, width: 1) : null,
                    ),
                    child: Row(children: [
                      Expanded(flex: 4, child: Text(row.$1,
                        style: TextStyle(color: emerald,
                          fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                          fontSize: 13))),
                      Expanded(flex: 3, child: Text(
                        row.$2 == null ? '--:--' : formatTime(row.$2!),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: emerald,
                          fontWeight: FontWeight.bold, fontSize: 13))),
                      Expanded(flex: 3, child: Text(row.$3,
                        textDirection: ui.TextDirection.rtl,
                        textAlign: TextAlign.right,
                        style: TextStyle(color: emerald,
                            fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                            fontSize: 14))),
                      ]),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 25),
              if (error.isNotEmpty)
                Text(error, style: const TextStyle(color: emerald)),
              const Center(
                child: Text(
                  'MENTOR • YOUR TIME. YOUR DIRECTION.',
                  style: TextStyle(
                    color: Color(0xFF55745F),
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

    Future<void> _loadIslamicBooks() async {
    if (islamicBooksLoading || _islamicBooksLoaded) return;
    setState(() => islamicBooksLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('mentor_muntakhab_saved_pages_v1');
      final savedBooks = prefs.getString('mentor_islamic_book_pages_v1');
      final savedCustomBooks =
          prefs.getString('mentor_custom_islamic_books_v1');

      final Map<String, int> loadedPages = {};
      final Map<String, int> loadedBookPages = {};
      final List<Map<String, String>> loadedCustomBooks = [];

      if (savedBooks != null && savedBooks.isNotEmpty) {
        final decodedBooks = jsonDecode(savedBooks);
        if (decodedBooks is Map) {
          for (final entry in decodedBooks.entries) {
            final page = int.tryParse(entry.value.toString());
            if (page != null) {
              loadedBookPages[entry.key.toString()] = page;
            }
          }
        }
      }

      if (saved != null && saved.isNotEmpty) {
        final decoded = jsonDecode(saved);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final page = int.tryParse(entry.value.toString());
            if (page != null) {
              loadedPages[entry.key.toString()] = page;
            }
          }
        }
      }

      if (savedCustomBooks != null && savedCustomBooks.isNotEmpty) {
        final decodedCustomBooks = jsonDecode(savedCustomBooks);
        if (decodedCustomBooks is List) {
          for (final item in decodedCustomBooks) {
            if (item is Map) {
              final book = <String, String>{};
              for (final entry in item.entries) {
                if (entry.value != null) {
                  book[entry.key.toString()] = entry.value.toString();
                }
              }
              if (book['id'] != null &&
                  book['title'] != null &&
                  book['path'] != null) {
                loadedCustomBooks.add(book);
              }
            }
          }
        }
      }

      if (!mounted) return;

      setState(() {
        savedIslamicChapterPages = loadedPages;
        savedIslamicBookPages = loadedBookPages;
        customIslamicBooks = loadedCustomBooks;
        islamicBookPdfController?.dispose();
        islamicBookPdfController = null;
        selectedIslamicBookId = null;
        selectedIslamicBookTitle = null;
        selectedIslamicChapterId = null;
        selectedIslamicPdfPage = 1;
        showIslamicBookReader = false;
        showIslamicChapterList = false;
        showIslamicPdfManager = false;
        _islamicBooksLoaded = true;
      });
    } catch (e) {
      debugPrint('Islamic Books load error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('စာအုပ်စာရင်း ဖွင့်မရပါ။')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => islamicBooksLoading = false);
      }
    }
  }

  Future<void> _openIslamicBook(
    String bookId, {
    bool resumeSavedPage = true,
  }) async {
    final book = _allIslamicBooks.firstWhere(
      (item) => item['id'] == bookId,
    );

    setState(() => islamicBooksLoading = true);

    try {
      final filePath = book['path'];
      final document = filePath != null && filePath.isNotEmpty
          ? await PdfDocument.openFile(filePath)
          : await PdfDocument.openAsset(book['asset']!);

      if (!mounted) {
        await document.close();
        return;
      }

      final savedPage = resumeSavedPage
          ? savedIslamicBookPages[bookId]
          : null;

      final hasSavedPage = bookId != 'muntakhab' &&
          bookId != 'amaal' &&
          savedPage != null &&
          savedPage >= 1 &&
          savedPage <= document.pagesCount;

      final initialPage = hasSavedPage ? savedPage! : 1;

      islamicBookPdfController?.dispose();

      setState(() {
        islamicBookPdfController = PdfController(
          document: Future.value(document),
          initialPage: initialPage,
        );
        selectedIslamicBookId = bookId;
        selectedIslamicBookTitle = book['title'];
        selectedIslamicChapterId = null;
        selectedIslamicPdfPage = initialPage;
        selectedIslamicChapterStartPage = 1;
        selectedIslamicChapterEndPage = document.pagesCount;
        showIslamicBookReader = hasSavedPage;
        showIslamicChapterList = false;
      });
    } catch (e) {
      debugPrint('Islamic Book open error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('စာအုပ်ဖွင့်မရပါ။')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => islamicBooksLoading = false);
      }
    }
  }

  Future<void> _openIslamicChapter(
    Map<String, Object> chapter,
  ) async {
    final bookId = selectedIslamicBookId;
    if (bookId != 'muntakhab' && bookId != 'amaal') return;

    final id = chapter['id'].toString();
    final savedKey = bookId == 'amaal' ? 'amaal_$id' : id;
    final title = chapter['title'].toString();
    final startPage = chapter['start'] as int;
    final endPage = chapter['end'] as int;
    final savedPage = savedIslamicChapterPages[savedKey];
    final initialPage = savedPage != null &&
            savedPage >= startPage &&
            savedPage <= endPage
        ? savedPage
        : startPage;

    try {
      final book = _islamicBooks.firstWhere(
        (item) => item['id'] == bookId,
      );
      final document = await PdfDocument.openAsset(book['asset']!);

      if (!mounted) {
        document.close();
        return;
      }

      islamicBookPdfController?.dispose();
      setState(() {
        islamicBookPdfController = PdfController(
          document: Future.value(document),
          initialPage: initialPage,
        );
        selectedIslamicBookTitle = '${book['title']} - $title';
        selectedIslamicChapterId = savedKey;
        selectedIslamicChapterStartPage = startPage;
        selectedIslamicChapterEndPage = endPage;
        selectedIslamicPdfPage = initialPage;
        showIslamicChapterList = false;
        showIslamicBookReader = true;
      });
    } catch (e) {
      debugPrint('Open Islamic chapter error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF ဖွင့်မရပါ။')),
      );
    }
  }

  Future<void> _saveCurrentIslamicChapterPage() async {
    final id = selectedIslamicChapterId;
    if (id == null) return;

    final page = selectedIslamicPdfPage;
    if (page < selectedIslamicChapterStartPage ||
        page > selectedIslamicChapterEndPage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ဤစာမျက်နှာသည် ရွေးထားသောအခန်းတွင် မပါဝင်ပါ။')),
      );
      return;
    }

    final updatedPages = Map<String, int>.from(savedIslamicChapterPages);
    updatedPages[id] = page;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'mentor_muntakhab_saved_pages_v1',
        jsonEncode(updatedPages),
      );

      if (!mounted) return;
      setState(() => savedIslamicChapterPages = updatedPages);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('စာမျက်နှာ $page ကို သိမ်းပြီးပါပြီ။')),
      );
    } catch (e) {
      debugPrint('Save Islamic chapter page error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('စာမျက်နှာ သိမ်းမရပါ။')),
      );
    }
  }

  Future<void> _importIslamicBookPdf() async {
    if (islamicPdfImporting) return;

    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.path == null) return;

      setState(() => islamicPdfImporting = true);

      final source = File(result.path!);
      final directory = await getApplicationDocumentsDirectory();
      final bookDirectory =
          Directory('${directory.path}/islamic_books');

      if (!await bookDirectory.exists()) {
        await bookDirectory.create(recursive: true);
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final id = 'custom_$timestamp';
      final fileName = 'islamic_$timestamp.pdf';
      final destination = '${bookDirectory.path}/$fileName';
      final coverPath =
          '${bookDirectory.path}/islamic_${timestamp}_cover.jpg';

      await source.copy(destination);

      String title = result.name.replaceAll(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      );

      if (title.trim().isEmpty) {
        title = 'Islamic Book $timestamp';
      }

      String? savedCoverPath;

      try {
        final document = await PdfDocument.openFile(destination);
        try {
          final page = await document.getPage(1);
          try {
            final pageImage = await page.render(
              width: page.width * 1.2,
              height: page.height * 1.2,
              format: PdfPageImageFormat.jpeg,
              backgroundColor: '#F4F1E2',
            );

            if (pageImage != null) {
              await File(coverPath).writeAsBytes(
                pageImage.bytes,
                flush: true,
              );
              savedCoverPath = coverPath;
            }
          } finally {
            await page.close();
          }
        } finally {
          await document.close();
        }
      } catch (e) {
        debugPrint('Islamic PDF cover render error: $e');
      }

      final newBook = <String, String>{
        'id': id,
        'title': title,
        'path': destination,
        if (savedCoverPath != null) 'cover': savedCoverPath,
      };

      final updatedBooks = [
        ...customIslamicBooks,
        newBook,
      ];

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'mentor_custom_islamic_books_v1',
        jsonEncode(updatedBooks),
      );

      if (!mounted) return;

      setState(() {
        customIslamicBooks = updatedBooks;
        showIslamicPdfManager = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('PDF စာအုပ် ထည့်သွင်းပြီးပါပြီ။'),
        ),
      );
    } catch (e) {
      debugPrint('Islamic PDF import error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('PDF ထည့်သွင်း၍ မရပါ။'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => islamicPdfImporting = false);
      }
    }
  }

  Future<void> _deleteImportedIslamicBook(String bookId) async {
    final index = customIslamicBooks.indexWhere(
      (book) => book['id'] == bookId,
    );
    if (index == -1) return;

    final book = customIslamicBooks[index];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PDF စာအုပ်ဖျက်ရန်'),
        content: Text('"${book['title']}" ကို ဖျက်မှာ သေချာပါသလား။'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('မဖျက်ပါ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ဖျက်မည်'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final updatedBooks = customIslamicBooks
          .where((item) => item['id'] != bookId)
          .toList();

      final updatedPages = Map<String, int>.from(savedIslamicBookPages);
      updatedPages.remove(bookId);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'mentor_custom_islamic_books_v1',
        jsonEncode(updatedBooks),
      );
      await prefs.setString(
        'mentor_islamic_book_pages_v1',
        jsonEncode(updatedPages),
      );

      for (final key in ['path', 'cover']) {
        final filePath = book[key];
        if (filePath != null && filePath.isNotEmpty) {
          final file = File(filePath);
          if (await file.exists()) {
            await file.delete();
          }
        }
      }

      if (!mounted) return;

      setState(() {
        customIslamicBooks = updatedBooks;
        savedIslamicBookPages = updatedPages;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF စာအုပ် ဖျက်ပြီးပါပြီ။')),
      );
    } catch (e) {
      debugPrint('Delete Islamic PDF error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF စာအုပ် ဖျက်မရပါ။')),
        );
      }
    }
  }

  Future<void> _saveCurrentIslamicBookPage() async {
    final bookId = selectedIslamicBookId;
    if (bookId == null ||
        bookId == 'muntakhab' ||
        bookId == 'amaal') {
      return;
    }

    final updatedPages = Map<String, int>.from(savedIslamicBookPages);
    updatedPages[bookId] = selectedIslamicPdfPage;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'mentor_islamic_book_pages_v1',
        jsonEncode(updatedPages),
      );

      if (!mounted) return;
      setState(() => savedIslamicBookPages = updatedPages);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('စာမျက်နှာ $selectedIslamicPdfPage ကို သိမ်းပြီးပါပြီ။'),
        ),
      );
    } catch (e) {
      debugPrint('Save Islamic book page error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('စာမျက်နှာ သိမ်းမရပါ။')),
      );
    }
  }

  Future<void> _closeIslamicBookReader() async {
    final chapterId = selectedIslamicChapterId;
    final bookId = selectedIslamicBookId;

    if (chapterId != null) {
      islamicBookPdfController?.dispose();
      setState(() {
        islamicBookPdfController = null;
        showIslamicBookReader = false;
        showIslamicChapterList = true;
        selectedIslamicChapterId = null;
      selectedIslamicBookTitle = _islamicBooks.firstWhere(
        (book) => book['id'] == bookId,
      )['title'];
      });
      return;
    }

    if (bookId != null) {
      await _openIslamicBook(bookId, resumeSavedPage: false);
    }
  }

  Future<void> _closeIslamicChapterList() async {
    final bookId = selectedIslamicBookId;
    if (bookId != null) {
      await _openIslamicBook(bookId);
    }
  }

  void _closeIslamicBookCover() {
    islamicBookPdfController?.dispose();
    setState(() {
      islamicBookPdfController = null;
      selectedIslamicBookId = null;
      selectedIslamicBookTitle = null;
      selectedIslamicChapterId = null;
      selectedIslamicPdfPage = 1;
      showIslamicBookReader = false;
      showIslamicChapterList = false;
    });
  }

  Widget _muntakhabPdfView({required bool cover}) {
    final controller = islamicBookPdfController;
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: emerald),
      );
    }

    return PdfView(
      key: ValueKey(
        '${selectedIslamicBookId ?? 'none'}-${cover ? 'cover' : selectedIslamicChapterId}',
      ),
      controller: controller,
      scrollDirection: Axis.horizontal,
      reverse: true,
      pageSnapping: true,
      physics: cover
          ? const NeverScrollableScrollPhysics()
          : const PageScrollPhysics(),
      renderer: (page) => page.render(
        width: page.width * 2.0,
        height: page.height * 2.0,
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#F4F1E2',
      ),
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        documentLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(color: emerald),
        ),
        pageLoaderBuilder: (_) => const Center(
          child: CircularProgressIndicator(color: emerald),
        ),
        errorBuilder: (_, error) => const Center(
          child: Text('PDF ဖတ်ရှုရာတွင် အမှားရှိနေပါသည်။'),
        ),
      ),
      onPageChanged: (page) {
        if (mounted && page != selectedIslamicPdfPage) {
          setState(() => selectedIslamicPdfPage = page);
        }
      },
    );
  }

  Widget islamicBooksPage() {
    if (islamicBooksLoading) {
      return const Center(
        child: CircularProgressIndicator(color: emerald),
      );
    }

    if (showIslamicPdfManager) {
      return Column(
        children: [
          Material(
            color: mentorCream,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: emerald),
                  onPressed: () => setState(() {
                    showIslamicPdfManager = false;
                  }),
                ),
                const Expanded(
                  child: Text(
                    'PDF စာအုပ်များ',
                    style: TextStyle(
                      color: emerald,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'PDF ထည့်ရန်',
                  icon: islamicPdfImporting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: emerald,
                          ),
                        )
                      : const Icon(Icons.add, color: emerald),
                  onPressed: islamicPdfImporting
                      ? null
                      : _importIslamicBookPdf,
                ),
              ],
            ),
          ),
          Expanded(
            child: customIslamicBooks.isEmpty
                ? const Center(
                    child: Text(
                      'ထည့်ထားသော PDF စာအုပ် မရှိသေးပါ။',
                      style: TextStyle(color: emerald),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: customIslamicBooks.length,
                    itemBuilder: (context, index) {
                      final book = customIslamicBooks[index];
                      return Card(
                        color: mentorCream,
                        child: ListTile(
                          leading: const Icon(
                            Icons.picture_as_pdf_outlined,
                            color: emerald,
                          ),
                          title: Text(
                            book['title'] ?? 'PDF စာအုပ်',
                            style: const TextStyle(
                              color: emerald,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: 'ဖျက်ရန်',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () =>
                                _deleteImportedIslamicBook(book['id']!),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    }

    if (showIslamicBookReader &&
        islamicBookPdfController != null) {
      return Column(
        children: [
          Material(
            color: mentorCream,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: emerald),
                  onPressed: _closeIslamicBookReader,
                ),
                Expanded(
                  child: Text(
                    selectedIslamicBookTitle ?? 'Islamic Book',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: emerald,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '$selectedIslamicPdfPage',
                  style: const TextStyle(
                    color: emerald,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (selectedIslamicChapterId != null)
                  IconButton(
                    tooltip: 'စာမျက်နှာ သိမ်းရန်',
                    icon: const Icon(
                      Icons.bookmark_add_outlined,
                      color: emerald,
                    ),
                    onPressed: _saveCurrentIslamicChapterPage,
                  ),
                if (selectedIslamicChapterId == null &&
                    selectedIslamicBookId != 'muntakhab' &&
                    selectedIslamicBookId != 'amaal')
                  IconButton(
                    tooltip: 'စာမျက်နှာ သိမ်းရန်',
                    icon: const Icon(
                      Icons.bookmark_add_outlined,
                      color: emerald,
                    ),
                    onPressed: _saveCurrentIslamicBookPage,
                  ),
              ],
            ),
          ),
          Expanded(child: _muntakhabPdfView(cover: false)),
        ],
      );
    }

    if (showIslamicChapterList) {
      final chapters = selectedIslamicBookId == 'amaal'
          ? _fazailAmaalChapters
          : _muntakhabChapters;

      return Column(
        children: [
          Material(
            color: mentorCream,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: emerald),
                  onPressed: _closeIslamicChapterList,
                ),
                Expanded(
                  child: Text(
                    '${selectedIslamicBookTitle ?? ''} အခန်းများ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: emerald,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              itemCount: chapters.length,
              itemBuilder: (context, index) {
                final chapter = chapters[index];
                final rawId = chapter['id'].toString();
                final savedKey = selectedIslamicBookId == 'amaal'
                    ? 'amaal_$rawId'
                    : rawId;
                final savedPage = savedIslamicChapterPages[savedKey];

                return Card(
                  color: mentorCream,
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: emerald.withValues(alpha: 0.12),
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          color: emerald,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    title: Text(
                      chapter['title'].toString(),
                      style: const TextStyle(
                        color: emerald,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      savedPage == null
                          ? 'PDF စာမျက်နှာ ${chapter['start']}–${chapter['end']}'
                          : 'သိမ်းထားသော စာမျက်နှာ - $savedPage',
                      style: const TextStyle(color: emerald),
                    ),
                    trailing: Icon(
                      savedPage == null
                          ? Icons.chevron_right
                          : Icons.bookmark,
                      color: emerald,
                    ),
                    onTap: () => _openIslamicChapter(chapter),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    if (selectedIslamicBookId != null &&
        islamicBookPdfController != null) {
      final hasChapters = selectedIslamicBookId == 'muntakhab' ||
          selectedIslamicBookId == 'amaal';

      return Column(
        children: [
          Material(
            color: mentorCream,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: emerald),
                  onPressed: _closeIslamicBookCover,
                ),
                Expanded(
                  child: Text(
                    selectedIslamicBookTitle ?? 'Islamic Book',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: emerald,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() {
                  if (hasChapters) {
                    showIslamicChapterList = true;
                  } else {
                    showIslamicBookReader = true;
                  }
                });
              },
              child: _muntakhabPdfView(cover: true),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 14, top: 8),
            child: Text(
              hasChapters
                  ? 'မျက်နှာဖုံးကို နှိပ်ပြီး အခန်းရွေးပါ'
                  : 'မျက်နှာဖုံးကို နှိပ်ပြီး စာအုပ်ဖတ်ပါ',
              style: const TextStyle(color: emerald),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Islamic Books',
                  style: TextStyle(
                    color: emerald,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'PDF စာအုပ်များ ထည့်ရန်',
                icon: const Icon(
                  Icons.picture_as_pdf_outlined,
                  color: emerald,
                ),
                onPressed: () => setState(() {
                  showIslamicPdfManager = true;
                }),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
            itemCount: _allIslamicBooks.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 16,
              childAspectRatio: 0.57,
            ),
            itemBuilder: (context, index) {
              final book = _allIslamicBooks[index];
              return InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _openIslamicBook(book['id']!),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: book['asset'] != null
                            ? Image.asset(
                                book['cover'] ?? book['asset']!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: mentorCream,
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.menu_book, color: emerald, size: 40),
                                  );
                                },
                              )
                            : book['cover'] != null
                                ? Image.file(
                                    File(book['cover']!),
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        color: mentorCream,
                                        alignment: Alignment.center,
                                        child: const Icon(Icons.menu_book, color: emerald, size: 40),
                                      );
                                    },
                                  )
                                : Container(
                                    color: mentorCream,
                                    alignment: Alignment.center,
                                    child: const Icon(Icons.menu_book, color: emerald, size: 40),
                                  ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      book['title']!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: emerald,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget morePage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('More', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 25, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _moreTile(
          'Islamic Book',
          'အစ္စလာမ့်စာအုပ် PDF ဖတ်ရန်',
          Icons.menu_book_outlined,
          () {
            setState(() {
              showIslamicBooksFromMore = true;
              showIslamicBookReader = false;
              showIslamicChapterList = false;
            });
            _loadIslamicBooks();
          },
        ),
        const SizedBox(height: 8),
        _moreTile('Qibla Direction', 'Compass and direction to the Kaaba', Icons.explore_outlined, () {
          setState(() { showQiblaFromMore = true; showHijriCalendarFromMore = false; showNamazFromMore = false; showSettingsFromMore = false; showZakatFromMore = false; });
        }),
        _moreTile('Hijri Calendar', 'Islamic date and Hijri month view', Icons.calendar_month_outlined, () {
          setState(() { showHijriCalendarFromMore = true; showQiblaFromMore = false; showNamazFromMore = false; showSettingsFromMore = false; showZakatFromMore = false; hijriMonthOffset = 0; });
        }),
        _moreTile('Namaz Rakats', 'နမားဇ်ရကအသ်ဇယား', Icons.menu_book_outlined, () {
          setState(() { showNamazFromMore = true; showQiblaFromMore = false; showHijriCalendarFromMore = false; showSettingsFromMore = false; });
        }),
          _moreTile('Zakat Calculator', 'Calculate and manage Zakat', Icons.calculate_outlined, () { setState(() { showZakatFromMore = true; showQiblaFromMore = false; showHijriCalendarFromMore = false; showNamazFromMore = false; showSettingsFromMore = false; }); }),
      ],
    );
  }

  Widget hijriCalendarPage() {
    final todayHijri = _currentHijriForNow();
    var targetYear = todayHijri.hYear;
    var targetMonth = todayHijri.hMonth + hijriMonthOffset;

    while (targetMonth > 12) {
      targetMonth -= 12;
      targetYear++;
    }
    while (targetMonth < 1) {
      targetMonth += 12;
      targetYear--;
    }

    final matches = <DateTime>[];
    final scanStart = DateTime(now.year - 2, 1, 1);
    final scanEnd = DateTime(now.year + 3, 1, 1);

    for (var d = scanStart; d.isBefore(scanEnd); d = d.add(const Duration(days: 1))) {
      final h = _hijriForCalendarDate(d);
      if (h.hYear == targetYear && h.hMonth == targetMonth) {
        matches.add(d);
      }
    }

    final monthLength = matches.length;
    final firstGregorian = monthLength > 0 ? matches.first : null;
    final leadingBlanks = firstGregorian == null ? 0 : firstGregorian.weekday - 1;
    final monthName = monthLength > 0
        ? _hijriForCalendarDate(firstGregorian!).getLongMonthName()
        : 'Hijri month';

    final selectedDate = selectedHijriCalendarDate;
    final selectedHijri = selectedDate == null ? null : _hijriForCalendarDate(selectedDate);
    final selectedDescription = selectedHijri == null
        ? null
        : _islamicDateDescription(selectedHijri);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 16, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => showHijriCalendarFromMore = false),
                icon: const Icon(Icons.arrow_back),
              ),
              const Expanded(
                child: Text(
                  'Hijri Calendar',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                onPressed: () => setState(() {
                  hijriMonthOffset--;
                  selectedHijriCalendarDate = null;
                }),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                onPressed: () => setState(() {
                  hijriMonthOffset++;
                  selectedHijriCalendarDate = null;
                }),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DropdownButtonFormField<String>(
            value: hijriCountry,
            decoration: const InputDecoration(
              labelText: 'Country / moon-sighting region',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Myanmar', child: Text('Myanmar')),
              DropdownMenuItem(value: 'Saudi Arabia', child: Text('Saudi Arabia')),
              DropdownMenuItem(value: 'Malaysia', child: Text('Malaysia')),
              DropdownMenuItem(value: 'Indonesia', child: Text('Indonesia')),
            ],
            onChanged: (v) async {
              if (v == null) return;
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('mentor_hijri_country', v);
              setState(() {
                hijriCountry = v;
                hijriMonthOffset = 0;
                selectedHijriCalendarDate = null;
                hijriAdjustmentDays =
                    prefs.getInt('mentor_hijri_adjustment_$v') ?? 0;
              });
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(
            children: [
              const Text(
                'Manual date adjustment',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              IconButton(
                onPressed: hijriAdjustmentDays > -2
                    ? () async {
                        setState(() {
                          hijriAdjustmentDays--;
                          selectedHijriCalendarDate = null;
                        });
                        await _saveHijriPreferences();
                      }
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text(
                '${hijriAdjustmentDays > 0 ? '+' : ''}$hijriAdjustmentDays day(s)',
              ),
              IconButton(
                onPressed: hijriAdjustmentDays < 2
                    ? () async {
                        setState(() {
                          hijriAdjustmentDays++;
                          selectedHijriCalendarDate = null;
                        });
                        await _saveHijriPreferences();
                      }
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          width: double.infinity,
          decoration: BoxDecoration(
            color: mentorCream,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Text(
                '$monthName $targetYear AH',
                style: const TextStyle(
                  color: emerald,
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Today • ${todayHijri.hDay} ${todayHijri.getLongMonthName()} ${todayHijri.hYear} AH',
                style: const TextStyle(color: emerald, fontSize: 13),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: monthLength == 0
              ? const Center(
                  child: Text('Calendar data is unavailable for this month.'),
                )
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    childAspectRatio: 0.9,
                  ),
                  itemCount: leadingBlanks + monthLength,
                  itemBuilder: (context, index) {
                    if (index < leadingBlanks) {
                      return const SizedBox.shrink();
                    }

                    final date = matches[index - leadingBlanks];
                    final h = _hijriForCalendarDate(date);
                    final isToday = DateUtils.isSameDay(date, now);
                    final isSelected = selectedDate != null &&
                        DateUtils.isSameDay(date, selectedDate);
                    final marker = _islamicDateMarker(h);

                    return GestureDetector(
                      onTap: marker == null
                          ? null
                          : () {
                              setState(() {
                                selectedHijriCalendarDate =
                                    isSelected ? null : date;
                              });
                            },
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: isToday ? emerald : mentorCream,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFD4AF37)
                                : isToday
                                    ? const Color(0xFFD4AF37)
                                    : const Color(0xFFD6DCCB),
                            width: isSelected || isToday ? 2 : 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${h.hDay}',
                              style: TextStyle(
                                color: isToday ? mentorCream : emerald,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              '${date.day}',
                              style: TextStyle(
                                color: isToday
                                    ? const Color(0xFFFFD98A)
                                    : const Color(0xFF55745F),
                                fontSize: 9,
                                fontWeight: isToday
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                            if (marker != null)
                              Text(
                                marker,
                                style: TextStyle(
                                  fontSize: marker == '⭐' ? 10 : 13,
                                  height: 1,
                                  color: marker == '✓'
                                      ? (isToday
                                          ? const Color(0xFFB7F7C8)
                                          : const Color(0xFF168A45))
                                      : isToday
                                          ? const Color(0xFFFFD98A)
                                          : const Color(0xFFD4AF37),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (selectedDescription != null && selectedHijri != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: mentorCream,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD4AF37)),
            ),
            child: Row(
              children: [
                Icon(
                  _isRamadanOddNight(selectedHijri)
                      ? Icons.nightlight_round
                      : Icons.star_rounded,
                  color: const Color(0xFFD4AF37),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    selectedDescription,
                    style: const TextStyle(
                      color: emerald,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() {
                    selectedHijriCalendarDate = null;
                  }),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text(
            'Estimated calendar. Local moon-sighting announcements may differ. Use manual adjustment to match your local announcement.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF55745F),
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }


  Widget namazGuidePage() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
          child: Row(children: [
            IconButton(
              onPressed: () => setState(() => showNamazFromMore = false),
              icon: const Icon(Icons.arrow_back),
            ),
            const Expanded(
              child: Text('Namaz Rakats', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            ),
          ]),
        ),
        Expanded(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: Image.asset(
                'assets/images/namaz_chart.jpg',
                fit: BoxFit.contain,
                width: double.infinity,
                errorBuilder: (context, error, stackTrace) => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Namaz ဇယားပုံကို ဖွင့်မရပါ။ assets ဖိုင်ကို စစ်ဆေးပါ။'),
                ),
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Text(
            'မူရင်း Namaz ဇယားပုံဖြစ်ပြီး ပုံကို ချဲ့ကြည့်နိုင်ပါသည်။',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: const Color(0xFF55745F)),
          ),
        ),
      ],
    );
  }

  Widget _moreTile(String title, String subtitle, IconData icon, VoidCallback onTap) {
    return Card(
      color: mentorCream,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFD6DCCB))),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(backgroundColor: const Color(0xFFDCE6D9), child: Icon(icon, color: emerald)),
        title: Text(title, style: const TextStyle(color: emerald, fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.secondary),
      ),
    );
  }

  double _zakatValue(String key) => double.tryParse(zakatInputs[key]?.text.replaceAll(',', '').trim() ?? '') ?? 0;
  String _mmk(double value) => '${NumberFormat('#,##0.##').format(value)} MMK';

  Widget _moneyField(String key, String label, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: TextField(
        controller: zakatInputs[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => zakatCalculated = false),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint ?? '0',
          suffixText: 'MMK',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }

  Widget _numberField(String key, String label, {String? suffix}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: TextField(
        controller: zakatInputs[key],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => setState(() => zakatCalculated = false),
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          hintText: '0',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          isDense: true,
        ),
      ),
    );
  }
  Widget mp3Page() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          "Qur’an MP3",
          style: TextStyle(
            color: emerald,
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          "Sheikh Abdul Rahman Al-Sudais",
          style: TextStyle(color: emerald, fontSize: 14),
        ),
        const SizedBox(height: 16),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: mentorCream,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: emerald.withOpacity(.35)),
          ),
          child: Column(
            children: [
              const Icon(Icons.headphones, color: emerald, size: 36),
              const SizedBox(height: 8),
              Text(
                mp3NowPlaying ?? "Surah မရွေးရသေးပါ",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.bold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Repeat',
                    onPressed: () => _setMp3PlaybackMode(0),
                    icon: const Icon(Icons.repeat),
                    color: mp3PlaybackMode == 0 ? emerald : Colors.grey,
                  ),
                  IconButton(
                    tooltip: 'Only One Time',
                    onPressed: () => _setMp3PlaybackMode(1),
                    icon: const Icon(Icons.repeat_one),
                    color: mp3PlaybackMode == 1 ? emerald : Colors.grey,
                  ),
                  IconButton(
                    tooltip: 'Auto Next',
                    onPressed: () => _setMp3PlaybackMode(2),
                    icon: const Icon(Icons.playlist_play),
                    color: mp3PlaybackMode == 2 ? emerald : Colors.grey,
                  ),
                ],
              ),
              StreamBuilder<PlayerState>(
                stream: _quranAudioPlayer.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  final ready = snapshot.data?.processingState ==
                      ProcessingState.ready;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: _playPreviousMp3Surah,
                        icon: const Icon(Icons.skip_previous),
                        color: emerald,
                        iconSize: 34,
                      ),
                      IconButton(
                        onPressed: mp3NowPlaying == null
                            ? null
                            : () async {
                                if (playing) {
                                  await _quranAudioPlayer.pause();
                                } else if (ready) {
                                  await _quranAudioPlayer.play();
                                } else {
                                  await _playMp3Surah(selectedMp3Surah);
                                }
                              },
                        icon: Icon(
                          playing ? Icons.pause_circle : Icons.play_circle,
                        ),
                        color: emerald,
                        iconSize: 54,
                      ),
                      IconButton(
                        onPressed: _playNextMp3Surah,
                        icon: const Icon(Icons.skip_next),
                        color: emerald,
                        iconSize: 34,
                      ),
                    ],
                  );
                },
              ),
              StreamBuilder<Duration>(
                stream: _quranAudioPlayer.positionStream,
                initialData: Duration.zero,
                builder: (context, snapshot) {
                  final position = snapshot.data ?? Duration.zero;
                  final duration =
                      _quranAudioPlayer.duration ?? Duration.zero;
                  final maxValue = duration.inMilliseconds > 0
                      ? duration.inMilliseconds.toDouble()
                      : 1.0;
                  final value = position.inMilliseconds
                      .toDouble()
                      .clamp(0.0, maxValue);
                  return Column(
                    children: [
                      Slider(
                        value: value,
                        max: maxValue,
                        activeColor: emerald,
                        onChanged: duration.inMilliseconds <= 0
                            ? null
                            : (v) => _quranAudioPlayer.seek(
                                  Duration(milliseconds: v.round()),
                                ),
                      ),
                      Text(
                        "${position.toString().split('.').first} / "
                        "${duration.toString().split('.').first}",
                        style: const TextStyle(color: emerald, fontSize: 12),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),

        if (mp3Error != null) ...[
          const SizedBox(height: 10),
          Text(mp3Error!, style: const TextStyle(color: Colors.red)),
        ],

        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Surah စာရင်း",
              style: TextStyle(
                color: emerald,
                fontWeight: FontWeight.bold,
                fontSize: 19,
              ),
            ),
            Text(
              "${downloadedMp3Surahs.length}/114 Download",
              style: const TextStyle(color: emerald, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (mp3Downloading) ...[
          LinearProgressIndicator(
            value: mp3DownloadProgress > 0 ? mp3DownloadProgress : null,
            color: emerald,
          ),
          const SizedBox(height: 6),
          const Text(
            "Download လုပ်နေပါသည်။ ပြီးဆုံးသည်အထိ စောင့်ပါ။",
            style: TextStyle(color: emerald, fontSize: 12),
          ),
          const SizedBox(height: 8),
        ],

        ...List.generate(_quranSurahStarts.length, (index) {
          final entry = _quranSurahStarts[index];
          final downloaded = downloadedMp3Surahs.contains(index);
          final selected = selectedMp3Surah == index;
          final isDownloading = downloadingMp3Surah == index;

          return Container(
            margin: const EdgeInsets.only(bottom: 7),
            decoration: BoxDecoration(
              color: selected
                  ? emerald.withOpacity(.10)
                  : mentorCream,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? emerald
                    : emerald.withOpacity(.18),
              ),
            ),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 17,
                backgroundColor: emerald.withOpacity(.12),
                child: Text(
                  "${index + 1}",
                  style: const TextStyle(
                    color: emerald,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(
                entry.key,
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                downloaded ? "Offline အသုံးပြုနိုင်သည်" : "Download မလုပ်ရသေးပါ",
                style: const TextStyle(fontSize: 11),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (downloaded)
                    IconButton(
                      tooltip: "Play",
                      onPressed: () => _playMp3Surah(index),
                      icon: const Icon(Icons.play_circle_fill),
                      color: emerald,
                    )
                  else
                    IconButton(
                      tooltip: "Download",
                      onPressed: mp3Downloading
                          ? null
                          : () => _downloadMp3Surah(index),
                      icon: isDownloading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.download),
                      color: emerald,
                    ),
                  if (downloaded)
                    IconButton(
                      tooltip: "Delete",
                      onPressed: () => _deleteMp3Surah(index),
                      icon: const Icon(Icons.delete_outline),
                      color: Colors.red.shade400,
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }


    Widget _zakatSection(String title, IconData icon, List<Widget> children) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: mentorCream, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFD6DCCB))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(icon, color: emerald), const SizedBox(width: 9), Text(title, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 16))]),
        const SizedBox(height: 13),
        ...children,
      ]),
    );
  }

  Widget zakatPage() {
    final goldGrams = _zakatValue('goldGrams');
    final goldPrice = _zakatValue('goldPrice');
    final silverGrams = _zakatValue('silverGrams');
    final silverPrice = _zakatValue('silverPrice');
    final goldValue = goldGrams * goldPrice;
    final silverValue = silverGrams * silverPrice;
    final otherAssets = _zakatValue('cash') + _zakatValue('bank') + _zakatValue('businessStock') +
        _zakatValue('receivable') + _zakatValue('investments') + _zakatValue('otherAssets');
    final totalAssets = otherAssets + goldValue + silverValue;
    final shortDebts = _zakatValue('shortDebts');
    final netAssets = math.max(0.0, totalAssets - shortDebts);
    final nisabValue = double.tryParse(zakatNisabController.text.replaceAll(',', '').trim()) ?? 0;
    final eligible = nisabValue > 0 && netAssets >= nisabValue && zakatHawlCompleted;
    final due = eligible ? netAssets * 0.025 : 0.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
      children: [
        const Text('Zakat Calculator', style: TextStyle(color: emerald, fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Hanafi estimate • MMK', style: TextStyle(color: const Color(0xFF55745F))),
        const SizedBox(height: 16),
        _zakatSection('ယခုနှစ် Zakat Nisab သတ်မှတ်ပမာဏ', Icons.tune, [
          const Text('အိုလမာများ ကြေညာထားသော ယခုနှစ် Nisab ပမာဏကို ဤနေရာတွင် ကိုယ်တိုင်ပြင်ဆင်ထည့်နိုင်ပါသည်။ ဥပမာ ၇၅ သိန်း သို့မဟုတ် ၈၀ သိန်း။', style: TextStyle(color: const Color(0xFF55745F), fontSize: 12, height: 1.5)),
          const SizedBox(height: 10),
          TextField(
            controller: zakatNisabController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() => zakatCalculated = false),
            decoration: InputDecoration(
              labelText: 'Zakat Nisab ပမာဏ',
              hintText: 'ဥပမာ 8000000',
              suffixText: 'MMK',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () async {
              final value = double.tryParse(zakatNisabController.text.replaceAll(',', '').trim()) ?? 0;
              if (value <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Nisab ပမာဏကို မှန်ကန်စွာ ထည့်ပါ။')));
                return;
              }
              await _saveZakatNisab(value);
              if (!mounted) return;
              setState(() => zakatCalculated = false);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ယခုနှစ် Nisab ပမာဏကို သိမ်းဆည်းပြီးပါပြီ။')));
            },
            icon: const Icon(Icons.save_outlined),
            label: const Text('Nisab ပမာဏ သိမ်းမည်'),
          )),
        ]),
        _zakatSection('Cash & Savings', Icons.account_balance_wallet, [
          _moneyField('cash', 'လက်ထဲရှိ ငွေသား'),
          _moneyField('bank', 'ဘဏ် / Mobile Wallet ငွေ'),
        ]),
        _zakatSection('Gold & Silver', Icons.workspace_premium, [
          _numberField('goldGrams', 'ရွှေအလေးချိန်', suffix: 'grams'),
          _numberField('goldPrice', 'ရွှေ တစ်ဂရမ် လက်ရှိတန်ဖိုး', suffix: 'MMK/g'),
          _numberField('silverGrams', 'ငွေအလေးချိန်', suffix: 'grams'),
          _numberField('silverPrice', 'ငွေ တစ်ဂရမ် လက်ရှိတန်ဖိုး', suffix: 'MMK/g'),
          Text('ရွှေတန်ဖိုး: ${_mmk(goldValue)}', style: const TextStyle(color: emerald, fontWeight: FontWeight.w600)),
          Text('ငွေတန်ဖိုး: ${_mmk(silverValue)}', style: const TextStyle(color: emerald, fontWeight: FontWeight.w600)),
        ]),
        _zakatSection('Business & Other Assets', Icons.storefront, [
          _moneyField('businessStock', 'ရောင်းချရန် လုပ်ငန်းကုန်ပစ္စည်းတန်ဖိုး'),
          _moneyField('receivable', 'ပြန်ရနိုင်မည့် ရရန်ရှိငွေ'),
          _moneyField('investments', 'ရောင်းဝယ်ရေး ရင်းနှီးမြှုပ်နှံမှု'),
          _moneyField('otherAssets', 'အခြား Zakat ဝင်ပစ္စည်းများ'),
        ]),
        _zakatSection('Deductible Liabilities', Icons.receipt_long, [
          _moneyField('shortDebts', 'လက်ရှိပေးဆပ်ရမည့် ရေတိုကြွေးမြီ'),
          const Text('အနာဂတ်နှစ်ရှည်ပေးဆပ်ရမည့် အကြွေးအားလုံးကို တစ်ခါတည်း မနုတ်ပါနှင့်။ လက်ရှိပေးရန်ကျသင့်သည့်ပမာဏကိုသာ ထည့်ပါ။', style: TextStyle(color: const Color(0xFF55745F), fontSize: 12)),
        ]),
        _zakatSection('Nisab & Hawl', Icons.verified_outlined, [
          Text('သတ်မှတ်ထားသော Nisab: ${_mmk(nisabValue)}', style: const TextStyle(fontWeight: FontWeight.bold, color: emerald)),
          const SizedBox(height: 6),
          const Text('အထက်ပါ Nisab ပမာဏကို ယခုနှစ်အတွက် အိုလမာများ ကြေညာထားသော သတ်မှတ်ချက်အတိုင်း ကိုယ်တိုင်ပြင်ဆင်နိုင်ပါသည်။', style: TextStyle(fontSize: 12, color: const Color(0xFF55745F))),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: zakatHawlCompleted,
            activeColor: emerald,
            onChanged: (v) => setState(() {
              zakatHawlCompleted = v ?? false;
              zakatCalculated = false;
            }),
            title: const Text('Nisab ပမာဏပြည့်ပြီး ဟိဂျရီတစ်နှစ်ပြည့်ပြီ'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
        ]),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFFE9E6D7), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFFD6DCCB))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('CALCULATION SUMMARY', style: TextStyle(color: emerald, fontWeight: FontWeight.bold, letterSpacing: 1)),
            const SizedBox(height: 12),
            _summaryLine('စုစုပေါင်းပိုင်ဆိုင်မှု', _mmk(totalAssets)),
            _summaryLine('နုတ်မည့် ရေတိုကြွေးမြီ', _mmk(shortDebts)),
            _summaryLine('Zakat ဝင် အသားတင်ပမာဏ', _mmk(netAssets)),
            Divider(color: emerald.withValues(alpha: 0.35), height: 22),
            Text(eligible ? 'ပေးရန် Zakat (2.5%): ${_mmk(due)}' : 'ပေးရန် Zakat: ${_mmk(0)}', style: const TextStyle(color: emerald, fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7),
            Text(nisabValue <= 0 ? 'Nisab ပမာဏကို အရင်ထည့်ပါ။' : (!zakatHawlCompleted ? 'ဟိဂျရီတစ်နှစ်ပြည့်ကြောင်း အမှန်ခြစ်ပါ။' : (netAssets < nisabValue ? 'သတ်မှတ်ထားသော Nisab မပြည့်သေးပါ။' : 'Nisab နှင့် Hawl ပြည့်မီပါသည်။')), style: const TextStyle(color: emerald, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 14),
        _zakatSection('စုစုပေါင်းပေးရမည့် ဇကားသ် Amount', Icons.account_balance_wallet, [
          const Text('ဇကားသ်နှုန်း: ၄၀ ပုံ ၁ ပုံ (၂.၅%)', style: TextStyle(color: const Color(0xFF55745F))),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: emerald, padding: const EdgeInsets.symmetric(vertical: 13)),
              onPressed: () => setState(() => zakatCalculated = true),
              icon: const Icon(Icons.calculate_outlined),
              label: const Text('တွက်ချက်မည် (Calculate)'),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            zakatCalculated ? _mmk(due) : '— MMK',
            style: const TextStyle(color: emerald, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          Text(
            !zakatCalculated
                ? 'ပိုင်ဆိုင်မှုများထည့်ပြီး တွက်ချက်မည်ကို နှိပ်ပါ။'
                : (eligible ? 'တွက်ချက်ထားသော ဇကားသ်ပမာဏ (၂.၅%)' : (nisabValue <= 0 ? 'Nisab ပမာဏကို အရင်ထည့်ပါ။' : (!zakatHawlCompleted ? 'ဟိဂျရီတစ်နှစ်ပြည့်ကြောင်း အမှန်ခြစ်ပါ။' : 'သတ်မှတ်ထားသော Nisab ပမာဏ မပြည့်မီသေးပါ။'))),
            style: const TextStyle(color: const Color(0xFF55745F), fontSize: 12),
          ),
        ]),
        _zakatSection('ဇကားသ်ရှင်းတမ်း', Icons.receipt_long, [
          _ledgerAmountLine('ပေးပြီးငွေ', _zakatPaidTotal()),
          _ledgerAmountLine('ကျန်ငွေ', math.max(0.0, (zakatCalculated ? due : 0.0) - _zakatPaidTotal()).toDouble(), bold: true),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: emerald),
            onPressed: zakatCalculated ? () => _showZakatLedger(due) : null,
            icon: const Icon(Icons.list_alt), label: const Text('ဇကားသ်ရှင်းတမ်း ကြည့်ရန်'),
          )),
          if (!zakatCalculated)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('ဇကားသ်ပမာဏကို အရင်တွက်ချက်ပါ။', style: TextStyle(color: const Color(0xFF55745F), fontSize: 12)),
            ),
        ]),
        const SizedBox(height: 12),
        const Text('မှတ်ချက်: ရွှေဝတ်ဆင်အသုံးပြုမှု၊ အကြွေး၊ အစုရှယ်ယာနှင့် ပိုင်ဆိုင်မှုအမျိုးအစားအလိုက် ပညာရှင်များအကြား သဘောထားကွဲပြားနိုင်သည်။ ဤရလဒ်သည် ကိုယ်တိုင်ထည့်သွင်းသော ဈေးနှုန်းများအပေါ် အခြေခံသည့် ခန့်မှန်းတွက်ချက်မှုသာဖြစ်ပြီး အတည်ပြု Fatwa မဟုတ်ပါ။', style: TextStyle(color: const Color(0xFF55745F), fontSize: 12, height: 1.6)),
      ],
    );
  }

  Widget _summaryLine(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [Expanded(child: Text(label, style: const TextStyle(color: emerald))), Text(value, style: const TextStyle(color: emerald, fontWeight: FontWeight.w600))]),
  );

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
        color: mentorCream,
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
                  style: TextStyle(color: const Color(0xFF55745F), fontSize: 11),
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

  Widget settingsPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => showSettingsFromMore = false),
              icon: const Icon(Icons.arrow_back, color: emerald),
            ),
            const Expanded(
              child: Text(
                'Settings',
                style: TextStyle(
                  color: emerald,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Quran PDF',
              onPressed: () => setState(
                () => showQuranPdfSelectionFromSettings = true,
              ),
              icon: const Icon(
                Icons.menu_book_outlined,
                color: emerald,
                size: 25,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget quranPdfSelectionPage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(
                () => showQuranPdfSelectionFromSettings = false,
              ),
              icon: const Icon(Icons.arrow_back, color: emerald),
            ),
            const Expanded(
              child: Text(
                'Quran PDF',
                style: TextStyle(
                  color: emerald,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'Quran PDF ရွေးချယ်ရန်',
          style: TextStyle(
            color: emerald,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Default Quran PDF ကို App ထဲတွင် ထည့်ထားသည်။ ဒုတိယနေရာတွင် မိမိ PDF ကို Import လုပ်နိုင်ပြီး ဖျက်ပါက Default သို့ ပြန်ပြောင်းမည်။',
          style: TextStyle(color: emerald, fontSize: 12),
        ),
        const SizedBox(height: 10),
        ..._quranEditions.entries.map((entry) {
          final ready = quranPdfPaths[entry.key] != null &&
              File(quranPdfPaths[entry.key]!).existsSync();
          final selected = selectedQuranEdition == entry.key;
          return Card(
            color: mentorCream,
            child: ListTile(
              leading: Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.menu_book_outlined,
                color: emerald,
              ),
              title: Text(
                entry.value,
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                ready
                    ? (selected ? 'ရွေးချယ်ထားသည်' : 'PDF ထည့်ပြီး')
                    : 'PDF မထည့်ရသေးပါ',
                style: const TextStyle(color: emerald, fontSize: 12),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (ready && entry.key != 'quran_1')
                    IconButton(
                      tooltip: 'ထည့်ထားသော PDF ဖျက်ရန်',
                      onPressed: () => _deleteQuranPdf(entry.key),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: emerald,
                      ),
                    ),
                  if (ready)
                    IconButton(
                      tooltip: 'PDF အစားထိုးရန်',
                      onPressed: () => _selectQuranPdf(entry.key),
                      icon: const Icon(Icons.refresh, color: emerald),
                    ),
                  TextButton(
                    onPressed: () => ready
                        ? _chooseQuranEdition(entry.key)
                        : _selectQuranPdf(entry.key),
                    child: Text(ready ? 'ရွေးမည်' : 'PDF ထည့်မည်'),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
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
            Row(
              children: [
                if (showQiblaFromMore)
                  IconButton(
                    onPressed: () => setState(() => showQiblaFromMore = false),
                    icon: const Icon(Icons.arrow_back, color: emerald),
                  ),
                const Expanded(
                  child: Text(
                    'Qibla Compass',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: emerald, fontSize: 25, fontWeight: FontWeight.bold),
                  ),
                ),
                if (showQiblaFromMore) const SizedBox(width: 48),
              ],
            ),
            const SizedBox(height: 8),
            Text(city, style: const TextStyle(color: const Color(0xFF55745F))),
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
                            color: mentorCream,
                            border: Border.all(color: gold, width: 3),
                          ),
                          child: const Icon(Icons.explore, color: emerald, size: 100),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Compass sensor is unavailable on this device.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: const Color(0xFF55745F)),
                        ),
                      ],
                    );
                  }
                  final relativeDegrees = ((bearing - heading + 540) % 360) - 180;
                  final relativeAngle = relativeDegrees * math.pi / 180;
                  final isAligned = relativeDegrees.abs() <= 5;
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
                                color: mentorCream,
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
                              child: const Align(
                                alignment: Alignment.topCenter,
                                child: Padding(
                                  padding: EdgeInsets.only(top: 43),
                                  child: Icon(
                                    Icons.navigation,
                                    color: Colors.red,
                                    size: 76,
                                  ),
                                ),
                              ),
                            ),
                            const Positioned(
                              bottom: 7,
                              child: _KaabaMarker(),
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
                        isAligned ? 'Qibla direction aligned' : 'Turn phone toward the red needle',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isAligned ? emerald : const Color(0xFF55745F),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Phone heading: ${heading.toStringAsFixed(0)}°',
                        style: const TextStyle(color: const Color(0xFF55745F)),
                      ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 24),
            const Text(
              'Keep your phone flat and away from magnetic objects for a better compass reading.',
              textAlign: TextAlign.center,
              style: TextStyle(color: const Color(0xFF55745F), fontSize: 12),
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

  Widget quranPage() {
    if (showQuranReader) return _quranReaderPage();
    return _quranHomePage();
  }

  Widget _duroodIbrahimPage() {
    const durood1 =
        'اَللّٰهُمَّ صَلِّ عَلٰى مُحَمَّدٍ وَّعَلٰى اٰلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلٰى إِبْرَاهِيْمَ وَعَلٰى اٰلِ إِبْرَاهِيْمَ إِنَّكَ حَمِيْدٌ مَّجِيْدٌ';
    const durood2 =
        'اَللّٰهُمَّ بَارِكْ عَلٰى مُحَمَّدٍ وَّعَلٰى اٰلِ مُحَمَّدٍ كَمَا بَارَكْتَ عَلٰى إِبْرَاهِيْمَ وَعَلٰى اٰلِ إِبْرَاهِيْمَ إِنَّكَ حَمِيْدٌ مَّجِيْدٌ';

    Widget arabicText(String value) {
      return Directionality(
        textDirection: ui.TextDirection.rtl,
        child: Text(
          _applyLamAlifPresentation(value),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'AlQuranIndoPak',
            fontSize: _kalimahDuroodArabicSize,
            height: 2.3,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => showDuroodIbrahim = false),
                icon: Icon(
                  Icons.arrow_back,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const Expanded(
                child: Text(
                  'Durood Ibrahim',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                arabicText(durood1),
                const SizedBox(height: 24),
                Divider(color: Theme.of(context).colorScheme.outlineVariant),
                const SizedBox(height: 24),
                arabicText(durood2),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _loadNotes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('mentor_notepad_notes_v1');
      final loaded = <Map<String, String>>[];

      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is! List) {
          throw const FormatException('Invalid notes data');
        }

        for (final item in decoded) {
          if (item is! Map ||
              item['id'] is! String ||
              item['title'] is! String ||
              item['content'] is! String) {
            throw const FormatException('Invalid note entry');
          }
          loaded.add({
            'id': item['id'] as String,
            'title': item['title'] as String,
            'content': item['content'] as String,
          });
        }
      }

      if (!mounted) return;
      setState(() {
        _notes = loaded;
        _notesLoaded = true;
        _notesLoadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _notesLoaded = true;
        _notesLoadFailed = true;
      });
    }
  }

  void _createNote() {
    setState(() {
      _editingNoteId = null;
      _noteTitleController.clear();
      _noteContentController.clear();
      _isNoteEditorOpen = true;
    });
  }

  void _openNote(Map<String, String> note) {
    setState(() {
      _editingNoteId = note['id'];
      _noteTitleController.text = note['title'] ?? '';
      _noteContentController.text = note['content'] ?? '';
      _isNoteEditorOpen = true;
    });
  }

  Future<void> _saveNote() async {
    if (_notesLoadFailed) return;

    final content = _noteContentController.text.trim();
    if (content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('မှတ်စုစာသား ဖြည့်ပေးပါ။')),
      );
      return;
    }

    var title = _noteTitleController.text.trim();
    if (title.isEmpty) {
      title = content.split('\n').first.trim();
      if (title.isEmpty) title = 'မှတ်စုအသစ်';
    }

    final id = _editingNoteId ??
        DateTime.now().microsecondsSinceEpoch.toString();

    final updated = _notes
        .map((note) => Map<String, String>.from(note))
        .toList();

    final index = updated.indexWhere((note) => note['id'] == id);
    final entry = <String, String>{
      'id': id,
      'title': title,
      'content': content,
    };

    if (index >= 0) {
      updated[index] = entry;
    } else {
      updated.insert(0, entry);
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final success = await prefs.setString(
        'mentor_notepad_notes_v1',
        jsonEncode(updated),
      );
      if (!success) throw Exception('Could not save notes');

      if (!mounted) return;
      setState(() {
        _notes = updated;
        _editingNoteId = id;
        _isNoteEditorOpen = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('မှတ်စု သိမ်းပြီးပါပြီ။')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('သိမ်းဆည်းလို့ မရပါ။ ထပ်ကြိုးစားပါ။')),
      );
    }
  }

  Future<void> _deleteNote(String id) async {
    if (_notesLoadFailed) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('မှတ်စုဖျက်မလား?'),
        content: const Text('ဒီမှတ်စုကို ဖျက်မှာ သေချာပါသလား။'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('မဖျက်တော့ပါ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ဖျက်မည်'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final updated = _notes
        .where((note) => note['id'] != id)
        .map((note) => Map<String, String>.from(note))
        .toList();

    try {
      final prefs = await SharedPreferences.getInstance();
      final success = await prefs.setString(
        'mentor_notepad_notes_v1',
        jsonEncode(updated),
      );
      if (!success) throw Exception('Could not delete note');

      if (!mounted) return;
      setState(() {
        _notes = updated;
        if (_editingNoteId == id) {
          _editingNoteId = null;
          _isNoteEditorOpen = false;
          _noteTitleController.clear();
          _noteContentController.clear();
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('မှတ်စု ဖျက်ပြီးပါပြီ။')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ဖျက်လို့ မရပါ။ ထပ်ကြိုးစားပါ။')),
      );
    }
  }

  Widget _lamAlifTestPage() {
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  if (_isNoteEditorOpen) {
                    setState(() => _isNoteEditorOpen = false);
                  } else {
                    setState(() => showLamAlifTest = false);
                  }
                },
                icon: Icon(
                  Icons.arrow_back,
                  color: theme.colorScheme.primary,
                ),
              ),
              Expanded(
                child: Text(
                  _isNoteEditorOpen ? 'Edit Note' : 'Note Pad',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_isNoteEditorOpen && _editingNoteId != null)
                IconButton(
                  tooltip: 'Delete note',
                  onPressed: _notesLoadFailed
                      ? null
                      : () => _deleteNote(_editingNoteId!),
                  icon: const Icon(Icons.delete_outline),
                ),
              if (_isNoteEditorOpen)
                IconButton(
                  tooltip: 'Save note',
                  onPressed: _notesLoadFailed ? null : _saveNote,
                  icon: Icon(
                    Icons.save_outlined,
                    color: theme.colorScheme.primary,
                  ),
                )
              else
                IconButton(
                  tooltip: 'New note',
                  onPressed: _notesLoadFailed ? null : _createNote,
                  icon: Icon(
                    Icons.add,
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: !_notesLoaded
              ? const Center(child: CircularProgressIndicator())
              : _notesLoadFailed
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'မှတ်စုဖိုင်ကို ဖတ်လို့မရပါ။ မူလဒေတာကို မပျက်စီးစေရန် ပြင်ဆင်ခြင်းနှင့် ဖျက်ခြင်းကို ပိတ်ထားပါတယ်။',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : _isNoteEditorOpen
                      ? ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            TextField(
                              controller: _noteTitleController,
                              decoration: const InputDecoration(
                                labelText: 'ခေါင်းစဉ် (မဖြည့်လည်းရသည်)',
                                border: OutlineInputBorder(),
                              ),
                              textCapitalization: TextCapitalization.sentences,
                            ),
                            const SizedBox(height: 16),
                            TextField(
                              controller: _noteContentController,
                              minLines: 12,
                              maxLines: null,
                              keyboardType: TextInputType.multiline,
                              textAlign: TextAlign.start,
                              decoration: const InputDecoration(
                                labelText: 'မှတ်စုရေးရန်',
                                hintText: 'မြန်မာ / English / العربية',
                                alignLabelWithHint: true,
                                border: OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _saveNote,
                              icon: const Icon(Icons.save_outlined),
                              label: const Text('သိမ်းမည်'),
                            ),
                          ],
                        )
                      : _notes.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.note_alt_outlined,
                                    size: 52,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text('မှတ်စု မရှိသေးပါ။'),
                                  const SizedBox(height: 12),
                                  FilledButton.icon(
                                    onPressed: _createNote,
                                    icon: const Icon(Icons.add),
                                    label: const Text('မှတ်စုအသစ်'),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(16),
                              itemCount: _notes.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final note = _notes[index];
                                return Card(
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.note_alt_outlined,
                                      color: theme.colorScheme.primary,
                                    ),
                                    title: Text(
                                      note['title'] ?? '',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      note['content'] ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing:
                                        const Icon(Icons.chevron_right),
                                    onTap: () => _openNote(note),
                                  ),
                                );
                              },
                            ),
        ),
      ],
    );
  }

  String _arabicOverrideKey(String category, int index) {
    if (category == 'masnoon' &&
        index >= 0 &&
        index < masnoonDuas.length &&
        masnoonDuas[index].id.isNotEmpty) {
      return 'mentor_arabic_override_masnoon_${masnoonDuas[index].id}';
    }
    return 'mentor_arabic_override_${category}_$index';
  }

  Future<void> _loadArabicTextOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final loaded = <String, String>{};
    for (final key in prefs.getKeys()) {
      if (key.startsWith('mentor_arabic_override_')) {
        final value = prefs.getString(key);
        if (value != null) loaded[key] = value;
      }
    }
    if (!mounted) return;
    setState(() {
      _arabicTextOverrides
        ..clear()
        ..addAll(loaded);
    });
  }

  String _meaningOverrideKey(String category, int index) {
    if (category == 'masnoon' &&
        index >= 0 &&
        index < masnoonDuas.length &&
        masnoonDuas[index].id.isNotEmpty) {
      return 'mentor_meaning_override_masnoon_${masnoonDuas[index].id}';
    }
    return 'mentor_meaning_override_${category}_$index';
  }

  Future<void> _loadMeaningTextOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final loaded = <String, String>{};
    for (final key in prefs.getKeys()) {
      if (key.startsWith('mentor_meaning_override_')) {
        final value = prefs.getString(key);
        if (value != null) loaded[key] = value;
      }
    }
    if (!mounted) return;
    setState(() {
      _meaningTextOverrides
        ..clear()
        ..addAll(loaded);
    });
  }

  String _titleOverrideKey(String category, int index) {
    if (category == 'masnoon' &&
        index >= 0 &&
        index < masnoonDuas.length &&
        masnoonDuas[index].id.isNotEmpty) {
      return 'mentor_title_override_masnoon_${masnoonDuas[index].id}';
    }
    return 'mentor_title_override_${category}_$index';
  }

  Future<void> _loadTitleTextOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final loaded = <String, String>{};
    for (final key in prefs.getKeys()) {
      if (key.startsWith('mentor_title_override_')) {
        final value = prefs.getString(key);
        if (value != null) loaded[key] = value;
      }
    }
    if (!mounted) return;
    setState(() {
      _titleTextOverrides
        ..clear()
        ..addAll(loaded);
    });
  }

  String _titleTextFor(String category, int index, String original) =>
      _titleTextOverrides[_titleOverrideKey(category, index)] ?? original;

  String _titleTextForDua(DuaEntry dua) {
    final index = masnoonDuas.indexOf(dua);
    if (index >= 0) {
      return _titleTextFor('masnoon', index, dua.title);
    }
    return dua.title;
  }

  String get _meaningEditorOriginal {
    if (_arabicEditorCategory == 'kalimah') {
      return kalimahMeanings[_arabicEditorIndex];
    }
    if (_arabicEditorCategory == 'rabbana') {
      return rabbanaDuas[_arabicEditorIndex].meaning;
    }
    return masnoonDuas[_arabicEditorIndex].meaning;
  }

  String get _meaningEditorKey =>
      _meaningOverrideKey(_arabicEditorCategory, _arabicEditorIndex);

  String _meaningTextFor(String category, int index, String original) =>
      _meaningTextOverrides[_meaningOverrideKey(category, index)] ?? original;

  String _meaningTextForDua(DuaEntry dua) {
    final rabbanaIndex = rabbanaDuas.indexOf(dua);
    if (rabbanaIndex >= 0) {
      return _meaningTextFor('rabbana', rabbanaIndex, dua.meaning);
    }
    final masnoonIndex = masnoonDuas.indexOf(dua);
    if (masnoonIndex >= 0) {
      return _meaningTextFor('masnoon', masnoonIndex, dua.meaning);
    }
    return dua.meaning;
  }

  List<String> get _arabicEditorItems {
    if (_arabicEditorCategory == 'kalimah') return kalimahTitles;
    if (_arabicEditorCategory == 'rabbana') {
      return rabbanaDuas
          .asMap()
          .entries
          .map((e) => e.value.title.isEmpty ? 'Rabbana Dua ${e.key + 1}' : e.value.title)
          .toList();
    }
    return masnoonDuas
        .asMap()
        .entries
        .map((e) {
          final title = _titleTextFor('masnoon', e.key, e.value.title);
          return title.isEmpty ? 'Masnoon Dua ${e.key + 1}' : title;
        })
        .toList();
  }

  String get _arabicEditorOriginal {
    if (_arabicEditorCategory == 'kalimah') {
      return kalimahTexts[_arabicEditorIndex];
    }
    if (_arabicEditorCategory == 'rabbana') {
      return rabbanaDuas[_arabicEditorIndex].arabic;
    }
    return masnoonDuas[_arabicEditorIndex].arabic;
  }

  String get _arabicEditorKey =>
      _arabicOverrideKey(_arabicEditorCategory, _arabicEditorIndex);

  String _arabicTextFor(String category, int index, String original) =>
      _arabicTextOverrides[_arabicOverrideKey(category, index)] ?? original;

  String _arabicTextForDua(DuaEntry dua) {
    final rabbanaIndex = rabbanaDuas.indexOf(dua);
    if (rabbanaIndex >= 0) {
      return _arabicTextFor('rabbana', rabbanaIndex, dua.arabic);
    }
    final masnoonIndex = masnoonDuas.indexOf(dua);
    if (masnoonIndex >= 0) {
      return _arabicTextFor('masnoon', masnoonIndex, dua.arabic);
    }
    return dua.arabic;
  }

  void _selectArabicEditorItem(String category, int index) {
    setState(() {
      _arabicEditorCategory = category;
      _arabicEditorIndex = index;
      _arabicEditorController.text = _arabicTextFor(
        category,
        index,
        category == 'kalimah'
            ? kalimahTexts[index]
            : category == 'rabbana'
                ? rabbanaDuas[index].arabic
                : masnoonDuas[index].arabic,
      );
      _meaningEditorController.text = _meaningTextFor(
        category,
        index,
        category == 'kalimah'
            ? kalimahMeanings[index]
            : category == 'rabbana'
                ? rabbanaDuas[index].meaning
                : masnoonDuas[index].meaning,
      );
      _titleEditorController.text = category == 'masnoon'
          ? _titleTextFor('masnoon', index, masnoonDuas[index].title)
          : '';
    });
  }

  void _insertArabicMark(String mark) {
    final value = _arabicEditorController.value;
    final selection = value.selection;
    final start = selection.isValid ? selection.start : value.text.length;
    final end = selection.isValid ? selection.end : value.text.length;
    final updated = value.text.replaceRange(start, end, mark);
    _arabicEditorController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: start + mark.length),
    );
    setState(() {});
  }

  Future<void> _saveArabicTextOverride() async {
    final prefs = await SharedPreferences.getInstance();
    final arabicValue = _arabicEditorController.text;
    final meaningValue = _meaningEditorController.text;
    await prefs.setString(_arabicEditorKey, arabicValue);
    await prefs.setString(_meaningEditorKey, meaningValue);

    final titleKey = _titleOverrideKey(_arabicEditorCategory, _arabicEditorIndex);
    final titleValue = _titleEditorController.text;
    if (_arabicEditorCategory == 'masnoon') {
      await prefs.setString(titleKey, titleValue);
    }
    if (!mounted) return;
    setState(() {
      _arabicTextOverrides[_arabicEditorKey] = arabicValue;
      _meaningTextOverrides[_meaningEditorKey] = meaningValue;
      if (_arabicEditorCategory == 'masnoon') {
        _titleTextOverrides[titleKey] = titleValue;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Arabic စာသားနှင့် မြန်မာအဓိပ္ပာယ် သိမ်းပြီးပါပြီ')),
    );
  }

  Future<void> _resetArabicTextOverride() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_arabicEditorKey);
    await prefs.remove(_meaningEditorKey);
    final titleKey = _titleOverrideKey(_arabicEditorCategory, _arabicEditorIndex);
    if (_arabicEditorCategory == 'masnoon') {
      await prefs.remove(titleKey);
    }
    if (!mounted) return;
    setState(() {
      _arabicTextOverrides.remove(_arabicEditorKey);
      _meaningTextOverrides.remove(_meaningEditorKey);
      _arabicEditorController.text = _arabicEditorOriginal;
      _meaningEditorController.text = _meaningEditorOriginal;
      if (_arabicEditorCategory == 'masnoon') {
        _titleTextOverrides.remove(titleKey);
        _titleEditorController.text = masnoonDuas[_arabicEditorIndex].title;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Arabic နှင့် မြန်မာ မူရင်းစာသားများ ပြန်ထားပြီးပါပြီ')),
    );
  }

  Widget _arabicTextEditorPage() {
    final items = _arabicEditorItems;
    final currentText = _arabicEditorController.text;
    final marks = <MapEntry<String, String>>[
      const MapEntry('ဇဗရ်', '\u064E'),
      const MapEntry('ဇေရ်', '\u0650'),
      const MapEntry('ပေရှ်', '\u064F'),
      const MapEntry('စူကွန်', '\u0652'),
      const MapEntry('ရှဒ်ဒါ', '\u0651'),
      const MapEntry('မဒ်ဒါ', '\u0653'),
      const MapEntry('အလစ်', '\u0670'),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () =>
                    setState(() => showArabicTextEditor = false),
                icon: const Icon(Icons.arrow_back),
              ),
              const Expanded(
                child: Text(
                  'Arabic & Myanmar Editor',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Save',
                onPressed: _saveArabicTextOverride,
                icon: const Icon(Icons.save_outlined),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'အမျိုးအစား ရွေးပါ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _arabicEditorCategory,
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'kalimah', child: Text('Kalimah')),
                  DropdownMenuItem(
                    value: 'rabbana',
                    child: Text('Rabbana Dua'),
                  ),
                  DropdownMenuItem(
                    value: 'masnoon',
                    child: Text('Masnoon Dua'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) _selectArabicEditorItem(value, 0);
                },
              ),
              const SizedBox(height: 16),
              const Text(
                'ပြင်လိုသော စာသား ရွေးပါ',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: _arabicEditorIndex,
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                ),
                items: List.generate(
                  items.length,
                  (index) => DropdownMenuItem(
                    value: index,
                    child: Text(
                      '${index + 1}. ${items[index]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) {
                    _selectArabicEditorItem(_arabicEditorCategory, value);
                  }
                },
              ),
              if (_arabicEditorCategory == 'masnoon') ...[
                const Text(
                  'မြန်မာခေါင်းစဉ် ပြင်ရန်',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _titleEditorController,
                  textDirection: ui.TextDirection.ltr,
                  textAlign: TextAlign.left,
                  minLines: 1,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 16),
                  decoration: const InputDecoration(
                    hintText: 'ဒုအာခေါင်းစဉ်ကို ဒီနေရာမှာ ပြင်ပါ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              const Text(
                'Arabic စာသား ပြင်ရန်',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _arabicEditorController,
                textDirection: ui.TextDirection.rtl,
                textAlign: TextAlign.right,
                minLines: 3,
                maxLines: 8,
                style: const TextStyle(
                  fontFamily: 'AlQuranIndoPak',
                  fontSize: 25,
                  height: 2,
                ),
                decoration: const InputDecoration(
                  hintText: 'Arabic စာသားကို ဒီနေရာမှာ ပြင်ပါ',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              const Text(
                'Harakat ထည့်ရန် (Cursor ထားသည့်နေရာတွင် ထည့်မည်)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: marks.map((entry) {
                  return OutlinedButton(
                    onPressed: () => _insertArabicMark(entry.value),
                    child: Text('${entry.key}  ${entry.value}'),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Arabic Preview',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Directionality(
                        textDirection: ui.TextDirection.rtl,
                        child: SelectableText(
                          _applyLamAlifPresentation(currentText),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'AlQuranIndoPak',
                            fontSize: 29,
                            height: 2.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'မြန်မာအဓိပ္ပာယ် ပြင်ရန်',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _meaningEditorController,
                textDirection: ui.TextDirection.ltr,
                textAlign: TextAlign.left,
                minLines: 4,
                maxLines: 10,
                style: const TextStyle(fontSize: 16, height: 1.8),
                decoration: const InputDecoration(
                  hintText: 'မြန်မာအဓိပ္ပာယ်ကို ဒီနေရာမှာ ပြင်ပါ',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'မြန်မာအဓိပ္ပာယ် Preview',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        _meaningEditorController.text,
                        style: const TextStyle(fontSize: 16, height: 1.8),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saveArabicTextOverride,
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _resetArabicTextOverride,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('မူရင်းပြန်ထား'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Arabic စာသားနှင့် မြန်မာအဓိပ္ပာယ်ကို သီးခြားသိမ်းပါမည်။ '
                'မူရင်းစာသားများကို မပြောင်းပါ။',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _loadLamAlifEditorPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _lamRawController.text =
        prefs.getString('mentor_lamalif_raw') ?? 'جَلَا';
    _lamPresentationController.text =
        prefs.getString('mentor_lamalif_presentation') ??
        '\uFEA1\uFEFC';
    _lamCodePointsController.text =
        prefs.getString('mentor_lamalif_codepoints') ?? '062C 0644 0627';
    setState(() {});
  }

  String _lamCodePointPreview() {
    final tokens = _lamCodePointsController.text
        .replaceAll(',', ' ')
        .replaceAll(RegExp(r'U\+', caseSensitive: false), '')
        .split(RegExp(r'\s+'));
    final output = StringBuffer();
    for (final token in tokens) {
      if (token.isEmpty) continue;
      final cp = int.tryParse(token, radix: 16);
      if (cp == null || cp < 0 || cp > 0x10FFFF ||
          (cp >= 0xD800 && cp <= 0xDFFF)) {
        continue;
      }
      output.write(String.fromCharCode(cp));
    }
    return output.toString();
  }

  Future<void> _saveLamAlifEditor() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_lamalif_raw', _lamRawController.text);
    await prefs.setString(
      'mentor_lamalif_presentation',
      _lamPresentationController.text,
    );
    await prefs.setString(
      'mentor_lamalif_codepoints',
      _lamCodePointsController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Lam-Alif samples saved')),
    );
  }

  Future<void> _copyLamAlifEditorText(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied')),
    );
  }

  Widget _lamAlifEditorPage() {
    final codePointText = _lamCodePointPreview();

    Widget preview(String heading, String value, {bool applyShape = false}) {
      final shown = applyShape ? _applyLamAlifPresentation(value) : value;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(heading,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Directionality(
                textDirection: ui.TextDirection.rtl,
                child: SelectableText(
                  shown,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'AlQuranIndoPak',
                    fontSize: 34,
                    height: 2.2,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _copyLamAlifEditorText(value),
                  icon: const Icon(Icons.copy, size: 17),
                  label: const Text('Copy'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    const inputBorder = OutlineInputBorder();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => showLamAlifEditor = false),
                icon: const Icon(Icons.arrow_back),
              ),
              const Expanded(
                child: Text(
                  'Lam-Alif Font Editor',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Save',
                onPressed: _saveLamAlifEditor,
                icon: const Icon(Icons.save_outlined),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('1. Raw Arabic Unicode',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _lamRawController,
                textDirection: ui.TextDirection.rtl,
                maxLines: 2,
                style: const TextStyle(
                  fontFamily: 'AlQuranIndoPak',
                  fontSize: 24,
                ),
                decoration: const InputDecoration(
                  labelText: 'Raw Unicode text',
                  hintText: 'جَلَا',
                  border: inputBorder,
                ),
                onChanged: (_) => setState(() {}),
              ),
              preview('Raw Unicode Preview',
                  _lamRawController.text, applyShape: true),
              const SizedBox(height: 20),
              const Text('2. Presentation Forms',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _lamPresentationController,
                textDirection: ui.TextDirection.rtl,
                maxLines: 2,
                style: const TextStyle(
                  fontFamily: 'AlQuranIndoPak',
                  fontSize: 24,
                ),
                decoration: const InputDecoration(
                  labelText: 'Presentation Forms',
                  hintText: 'ﻻ',
                  border: inputBorder,
                ),
                onChanged: (_) => setState(() {}),
              ),
              preview('Presentation Forms Preview',
                  _lamPresentationController.text),
              const SizedBox(height: 20),
              const Text('3. Hex Unicode Code Points',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextField(
                controller: _lamCodePointsController,
                textDirection: ui.TextDirection.ltr,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Hex values (space or comma separated)',
                  hintText: '062C 0644 0627',
                  border: inputBorder,
                ),
                onChanged: (_) => setState(() {}),
              ),
              preview('Code Point Preview', codePointText,
                  applyShape: true),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saveLamAlifEditor,
                      icon: const Icon(Icons.save),
                      label: const Text('Save'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _lamRawController.text = 'جَلَا';
                          _lamPresentationController.text =
                              '\uFEA1\uFEFC';
                          _lamCodePointsController.text = '062C 0644 0627';
                        });
                      },
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Hex တန်ဖိုးများကို space သို့မဟုတ် comma ခြား၍ ရိုက်ထည့်နိုင်ပါတယ်။ U+062C ပုံစံလည်း အသုံးပြုနိုင်ပါတယ်။',
                style: TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget duaPage() {
    if (showDuaSettings) return duaSettingsPage();
    if (showArabicTextEditor) return _arabicTextEditorPage();
    if (showLamAlifEditor) return _lamAlifEditorPage();
    if (showLamAlifTest) return _lamAlifTestPage();
    if (showDuaSearch) return duaSearchPage();
    if (showDuroodIbrahim) return _duroodIbrahimPage();
    if (showKalimahs) {
      if (selectedKalimah == null) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
              child: Row(children: [
                IconButton(onPressed: () => setState(() => showKalimahs = false), icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary)),
                Expanded(child: Text('7 Kalimahs', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 22, fontWeight: FontWeight.bold))),
              ]),
            ),
            _duaFontSizeControl(),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: kalimahTitles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) => InkWell(
                  onTap: () => setState(() { selectedKalimah = index; kalimahPageController?.dispose(); kalimahPageController = PageController(initialPage: index); }),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                    child: Row(children: [
                      Container(width: 38, height: 38, alignment: Alignment.center, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)), child: Text('${index + 1}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 16))),
                      const SizedBox(width: 14),
                      Expanded(child: Text(kalimahTitles[index], style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 15, fontWeight: FontWeight.bold))),
                      Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.secondary),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      final itemTitle = kalimahTitles[selectedKalimah!];
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          child: Row(children: [
            IconButton(onPressed: () => setState(() { selectedKalimah = null; kalimahPageController?.dispose(); kalimahPageController = null; }), icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary)),
            Expanded(child: Text(itemTitle, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 19, fontWeight: FontWeight.bold))),
          ]),
        ),
        _duaFontSizeControl(),
        Expanded(child: PageView.builder(
          controller: kalimahPageController ??= PageController(initialPage: selectedKalimah!),
          itemCount: kalimahTitles.length,
          onPageChanged: (index) => setState(() => selectedKalimah = index),
          itemBuilder: (context, index) {

            final pageWidth = MediaQuery.of(context).size.width - 8;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(4, 0, 4, index == 4 ? 20 : 10),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: pageWidth,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection: ui.TextDirection.rtl,
                          child: Text(
                            _applyLamAlifPresentation(_arabicTextFor('kalimah', index, kalimahTexts[index])),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'AlQuranIndoPak',
                              fontSize: _duaArabicSize,
                              height: 2.3,
                              color: emerald,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _meaningTextFor('kalimah', index, kalimahMeanings[index]),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: const [18.0, 20.0, 22.0][selectedKalimahDuroodSize],
                            height: 1.7,
                            color: emerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        )),
        Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          OutlinedButton.icon(onPressed: selectedKalimah! > 0 ? () => kalimahPageController?.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_left), label: const Text('ရှေ့')),
          Text('${selectedKalimah! + 1} / ${kalimahTitles.length}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
          OutlinedButton.icon(onPressed: selectedKalimah! < kalimahTitles.length - 1 ? () => kalimahPageController?.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_right), label: const Text('နောက်')),
        ])),
      ]);
    }
    if (duaSection == -1) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text('Dua', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 27, fontWeight: FontWeight.bold)),
                ),
                IconButton(onPressed: () => setState(() { showDuaSearch = true; duaSearchController.clear(); }), icon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary)),
                IconButton(onPressed: () => setState(() => showLamAlifTest = true), tooltip: 'Note Pad', icon: Icon(Icons.note_alt_outlined, color: Theme.of(context).colorScheme.primary)),
IconButton(onPressed: () {
  _selectArabicEditorItem('kalimah', 0);
  setState(() => showArabicTextEditor = true);
}, tooltip: 'Arabic Text Editor', icon: Icon(Icons.edit_note, color: Theme.of(context).colorScheme.primary)),
                  ],
            ),
            const SizedBox(height: 8),
            _duaSettingsButton(),
            const Text(
              'နေ့စဉ်ဖတ်ရွတ်နိုင်သော ဒုအာများ',
              style: TextStyle(color: const Color(0xFF55745F), fontSize: 14),
            ),
            const SizedBox(height: 24),
            _duaCategoryCard(
              title: 'Masnoon Dua',
              subtitle: 'အမျိုးအစားခွဲထားသော ဒုအာများ',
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
            const SizedBox(height: 16),
            _duaCategoryCard(
              title: '7 Kalimahs',
              subtitle: 'ကလေမာဟ် ခုနစ်ပုဒ်',
              icon: Icons.auto_awesome_outlined,
              onTap: () => setState(() { showKalimahs = true; selectedKalimah = null; }),
            ),
            const SizedBox(height: 16),
            _duaCategoryCard(
              title: 'Durood Ibrahim',
              subtitle: 'ဒရူးဒ်အိဗ်ရာဟီမ်',
              icon: Icons.text_fields_outlined,
              onTap: () => setState(() => showDuroodIbrahim = true),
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
    if (duaSection == 1) return _rabbanaPage();
    if (duaSection == 0) return _masnoonTextPage();
    final entries = hadithDuas;
    if (selectedDuaIndex != null) return _duaDetailPage(entries);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => duaSection = -1),
                icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary),
              ),
              Expanded(
                child: Text(
                  sectionTitle,
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(onPressed: () => setState(() { showDuaSearch = true; duaSearchController.clear(); }), icon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary)),
              ],
          ),
        ),
        _duaSettingsButton(),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final dua = entries[index];
              final showGroup = duaSection == 0 && (index == 0 || entries[index - 1].category != dua.category);
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (showGroup) Padding(
                  padding: EdgeInsets.only(bottom: 9, top: index == 0 ? 0 : 10),
                  child: Text(dua.category, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 15, fontWeight: FontWeight.bold)),
                ),
                _duaEntryCard(dua, index + 1, onTap: () {
                  setState(() {
                    selectedDuaIndex = index;
                    duaPageController?.dispose();
                    duaPageController = PageController(initialPage: index);
                  });
                }),
              ]);
            },
          ),
        ),
      ],
    );
  }



  Widget _masnoonTextPage() {
    if (selectedMasnoonDuaIndex != null) {
      return _masnoonDuaDetailPage();
    }

    final categories = masnoonDuas
        .map((dua) => dua.category)
        .where((category) => category.isNotEmpty)
        .toSet()
        .toList();

    final selectedCategory = selectedMasnoonCategory;

    if (selectedCategory != null) {
      final categoryEntries = <int>[];
      for (var i = 0; i < masnoonDuas.length; i++) {
        if (masnoonDuas[i].category == selectedCategory) {
          categoryEntries.add(i);
        }
      }

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => setState(() {
                    selectedMasnoonCategory = null;
                  }),
                  icon: const Icon(Icons.arrow_back, color: emerald),
                ),
                Expanded(
                  child: Text(
                    selectedCategory,
                    style: const TextStyle(
                      color: emerald,
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${categoryEntries.length} ခု',
                  style: TextStyle(
                    color: emerald.withOpacity(.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          _duaSettingsButton(),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: categoryEntries.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final globalIndex = categoryEntries[index];
                final dua = masnoonDuas[globalIndex];

                return Material(
                  color: mentorCream,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      masnoonDuaPageController?.dispose();
                      setState(() {
                        selectedMasnoonDuaIndex = globalIndex;
                        masnoonDuaPageController =
                            PageController(initialPage: index);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: emerald.withOpacity(.30),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: emerald.withOpacity(.10),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: emerald,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _titleTextFor('masnoon', globalIndex, dua.title),
                              style: const TextStyle(
                                color: emerald,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: emerald),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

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
              const Expanded(
                child: Text(
                  'မဆ်နူးန် ဒုအာများ',
                  style: TextStyle(
                    color: emerald,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${masnoonDuas.length} ခု',
                style: TextStyle(
                  color: emerald.withOpacity(.8),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        _duaSettingsButton(),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final category = categories[index];
              final count = masnoonDuas
                  .where((dua) => dua.category == category)
                  .length;

              return Material(
                color: mentorCream,
                borderRadius: BorderRadius.circular(15),
                child: InkWell(
                  borderRadius: BorderRadius.circular(15),
                  onTap: () => setState(() {
                    selectedMasnoonCategory = category;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 17,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: emerald.withOpacity(.35),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: emerald.withOpacity(.10),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(
                              color: emerald,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Text(
                            category,
                            style: const TextStyle(
                              color: emerald,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          '$count ခု',
                          style: TextStyle(
                            color: emerald.withOpacity(.75),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Icon(Icons.chevron_right, color: emerald),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _masnoonDuaDetailPage() {
    final currentIndex = selectedMasnoonDuaIndex ?? 0;
    final selectedCategory = masnoonDuas[currentIndex].category;
    final categoryEntries = <int>[];

    for (var i = 0; i < masnoonDuas.length; i++) {
      if (masnoonDuas[i].category == selectedCategory) {
        categoryEntries.add(i);
      }
    }

    final foundPageIndex = categoryEntries.indexOf(currentIndex);
    final currentPageIndex = foundPageIndex < 0 ? 0 : foundPageIndex;
    final controller = masnoonDuaPageController ??=
        PageController(initialPage: currentPageIndex);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  masnoonDuaPageController?.dispose();
                  setState(() {
                    masnoonDuaPageController = null;
                    selectedMasnoonDuaIndex = null;
                  });
                },
                icon: const Icon(Icons.arrow_back, color: emerald),
              ),
              Expanded(
                child: Text(
                  _titleTextFor(
                    'masnoon',
                    currentIndex,
                    masnoonDuas[currentIndex].title,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: emerald,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '${currentPageIndex + 1}/${categoryEntries.length}',
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        _duaSettingsButton(),
        Expanded(
          child: PageView.builder(
            controller: controller,
            itemCount: categoryEntries.length,
            onPageChanged: (pageIndex) {
              if (mounted && pageIndex < categoryEntries.length) {
                setState(() {
                  selectedMasnoonDuaIndex = categoryEntries[pageIndex];
                });
              }
            },
            itemBuilder: (context, pageIndex) {
              final globalIndex = categoryEntries[pageIndex];
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: _duaEntryCard(
                  masnoonDuas[globalIndex],
                  pageIndex + 1,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  static const List<MapEntry<String, int>> _quranParaStarts = [
    MapEntry('ပါရာဟ် ၁', 3), MapEntry('ပါရာဟ် ၂', 23),
    MapEntry('ပါရာဟ် ၃', 43), MapEntry('ပါရာဟ် ၄', 63),
    MapEntry('ပါရာဟ် ၅', 83), MapEntry('ပါရာဟ် ၆', 103),
    MapEntry('ပါရာဟ် ၇', 123), MapEntry('ပါရာဟ် ၈', 143),
    MapEntry('ပါရာဟ် ၉', 163), MapEntry('ပါရာဟ် ၁၀', 183),
    MapEntry('ပါရာဟ် ၁၁', 203), MapEntry('ပါရာဟ် ၁၂', 223),
    MapEntry('ပါရာဟ် ၁၃', 243), MapEntry('ပါရာဟ် ၁၄', 263),
    MapEntry('ပါရာဟ် ၁၅', 283), MapEntry('ပါရာဟ် ၁၆', 303),
    MapEntry('ပါရာဟ် ၁၇', 323), MapEntry('ပါရာဟ် ၁၈', 343),
    MapEntry('ပါရာဟ် ၁၉', 363), MapEntry('ပါရာဟ် ၂၀', 383),
    MapEntry('ပါရာဟ် ၂၁', 403), MapEntry('ပါရာဟ် ၂၂', 423),
    MapEntry('ပါရာဟ် ၂၃', 443), MapEntry('ပါရာဟ် ၂၄', 463),
    MapEntry('ပါရာဟ် ၂၅', 483), MapEntry('ပါရာဟ် ၂၆', 503),
    MapEntry('ပါရာဟ် ၂၇', 523), MapEntry('ပါရာဟ် ၂၈', 543),
    MapEntry('ပါရာဟ် ၂၉', 563), MapEntry('ပါရာဟ် ၃၀', 587),
  ];

  static const List<int> _mp3DownloadIds = [
    3218, 3216, 3217, 3225, 3226, 3227, 3219, 3220, 3221, 3222,
    3223, 3224, 3228, 3232, 3233, 3234, 3229, 3230, 3231, 3244,
    3245, 3246, 3247, 3248, 3182, 3183, 3184, 3040, 3041, 3042,
    3043, 3044, 3045, 3046, 3047, 3048, 3049, 3050, 3051, 3052,
    3185, 3186, 3187, 3188, 3189, 3190, 3191, 3192, 3029, 3030,
    3031, 3032, 3033, 3034, 3035, 3036, 3037, 3038, 3039, 3249,
    3250, 3251, 3252, 3253, 3254, 3255, 3256, 3193, 3194, 3195,
    3196, 3197, 3198, 3199, 3200, 3201, 3202, 3203, 3204, 3205,
    3206, 3207, 3208, 3209, 3210, 3211, 3212, 3213, 3214, 3215,
    3167, 3168, 3169, 3170, 3171, 3172, 3173, 3174, 3175, 3176,
    3177, 3178, 3179, 3180, 3181, 3235, 3236, 3237, 3238, 3239,
    3240, 3241, 3242, 3243,
  ];

  static const List<MapEntry<String, int>> _quranSurahStarts = [
    MapEntry('1. Al-Fatihah', 2),
    MapEntry('2. Al-Baqarah', 3),
    MapEntry('3. Aal-Imran', 51),
    MapEntry('4. An-Nisa', 78),
    MapEntry('5. Al-Maidah', 107),
    MapEntry('6. Al-Anam', 129),
    MapEntry('7. Al-Araf', 152),
    MapEntry('8. Al-Anfal', 178),
    MapEntry('9. At-Tawbah', 188),
    MapEntry('10. Yunus', 209),
    MapEntry('11. Hud', 222),
    MapEntry('12. Yusuf', 236),
    MapEntry('13. Ar-Rad', 250),
    MapEntry('14. Ibrahim', 256),
    MapEntry('15. Al-Hijr', 262),
    MapEntry('16. An-Nahl', 268),
    MapEntry('17. Al-Isra', 283),
    MapEntry('18. Al-Kahf', 294),
    MapEntry('19. Maryam', 306),
    MapEntry('20. Ta-Ha', 313),
    MapEntry('21. Al-Anbiya', 323),
    MapEntry('22. Al-Hajj', 332),
    MapEntry('23. Al-Muminun', 343),
    MapEntry('24. An-Nur', 351),
    MapEntry('25. Al-Furqan', 360),
    MapEntry('26. Ash-Shuara', 367),
    MapEntry('27. An-Naml', 377),
    MapEntry('28. Al-Qasas', 386),
    MapEntry('29. Al-Ankabut', 397),
    MapEntry('30. Ar-Rum', 405),
    MapEntry('31. Luqman', 412),
    MapEntry('32. As-Sajdah', 416),
    MapEntry('33. Al-Ahzab', 419),
    MapEntry('34. Saba', 429),
    MapEntry('35. Fatir', 435),
    MapEntry('36. Ya-Sin', 441),
    MapEntry('37. As-Saffat', 446),
    MapEntry('38. Sad', 453),
    MapEntry('39. Az-Zumar', 459),
    MapEntry('40. Ghafir', 468),
    MapEntry('41. Fussilat', 478),
    MapEntry('42. Ash-Shura', 484),
    MapEntry('43. Az-Zukhruf', 490),
    MapEntry('44. Ad-Dukhan', 496),
    MapEntry('45. Al-Jathiyah', 499),
    MapEntry('46. Al-Ahqaf', 503),
    MapEntry('47. Muhammad', 507),
    MapEntry('48. Al-Fath', 512),
    MapEntry('49. Al-Hujurat', 516),
    MapEntry('50. Qaf', 519),
    MapEntry('51. Adh-Dhariyat', 521),
    MapEntry('52. At-Tur', 524),
    MapEntry('53. An-Najm', 527),
    MapEntry('54. Al-Qamar', 529),
    MapEntry('55. Ar-Rahman', 532),
    MapEntry('56. Al-Waqiah', 535),
    MapEntry('57. Al-Hadid', 538),
    MapEntry('58. Al-Mujadilah', 543),
    MapEntry('59. Al-Hashr', 546),
    MapEntry('60. Al-Mumtahanah', 550),
    MapEntry('61. As-Saff', 552),
    MapEntry('62. Al-Jumuah', 554),
    MapEntry('63. Al-Munafiqun', 555),
    MapEntry('64. At-Taghabun', 557),
    MapEntry('65. At-Talaq', 559),
    MapEntry('66. At-Tahrim', 561),
    MapEntry('67. Al-Mulk', 563),
    MapEntry('68. Al-Qalam', 565),
    MapEntry('69. Al-Haqqah', 568),
    MapEntry('70. Al-Maarij', 570),
    MapEntry('71. Nuh', 572),
    MapEntry('72. Al-Jinn', 574),
    MapEntry('73. Al-Muzzammil', 577),
    MapEntry('74. Al-Muddaththir', 579),
    MapEntry('75. Al-Qiyamah', 581),
    MapEntry('76. Al-Insan', 583),
    MapEntry('77. Al-Mursalat', 585),
    MapEntry('78. An-Naba', 587),
    MapEntry('79. An-Naziat', 588),
    MapEntry('80. Abasa', 590),
    MapEntry('81. At-Takwir', 591),
    MapEntry('82. Al-Infitar', 592),
    MapEntry('83. Al-Mutaffifin', 593),
    MapEntry('84. Al-Inshiqaq', 595),
    MapEntry('85. Al-Buruj', 596),
    MapEntry('86. At-Tariq', 597),
    MapEntry('87. Al-Ala', 598),
    MapEntry('88. Al-Ghashiyah', 598),
    MapEntry('89. Al-Fajr', 599),
    MapEntry('90. Al-Balad', 601),
    MapEntry('91. Ash-Shams', 601),
    MapEntry('92. Al-Layl', 602),
    MapEntry('93. Ad-Duha', 603),
    MapEntry('94. Ash-Sharh', 603),
    MapEntry('95. At-Tin', 604),
    MapEntry('96. Al-Alaq', 604),
    MapEntry('97. Al-Qadr', 605),
    MapEntry('98. Al-Bayyinah', 605),
    MapEntry('99. Az-Zalzalah', 606),
    MapEntry('100. Al-Adiyat', 606),
    MapEntry('101. Al-Qariah', 607),
    MapEntry('102. At-Takathur', 607),
    MapEntry('103. Al-Asr', 608),
    MapEntry('104. Al-Humazah', 608),
    MapEntry('105. Al-Fil', 608),
    MapEntry('106. Quraysh', 609),
    MapEntry('107. Al-Maun', 609),
    MapEntry('108. Al-Kawthar', 609),
    MapEntry('109. Al-Kafirun', 609),
    MapEntry('110. An-Nasr', 610),
    MapEntry('111. Al-Masad', 610),
    MapEntry('112. Al-Ikhlas', 610),
    MapEntry('113. Al-Falaq', 611),
    MapEntry('114. An-Nas', 611),
  ];

  int get _lastSavedQuranPage {
    final entries = taskHistory.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    for (final entry in entries) {
      final value = (entry.value as Map?)?['hifzPage'];
      if (value is num && value.toInt() >= 1 && value.toInt() <= 616) {
        return value.toInt();
      }
    }
    return hifzPage ?? 1;
  }

  int? _parseQuranPage(String raw) {
    const burmese = '၀၁၂၃၄၅၆၇၈၉';
    var normalized = raw.trim();
    for (var i = 0; i < burmese.length; i++) {
      normalized = normalized.replaceAll(burmese[i], '$i');
    }
    return int.tryParse(normalized);
  }

  Future<void> _loadQuranPdfPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    var edition = prefs.getString('mentor_quran_pdf_edition') ?? 'quran_1';
    const defaultPdfVersion = 'indopak_15line_616_v1';
    final refreshDefaultPdf =
        prefs.getString('mentor_quran_default_version') != defaultPdfVersion;
    final paths = <String, String>{};
    final directory = await getApplicationDocumentsDirectory();
    final quranDirectory = Directory('${directory.path}/quran_pdfs');
    if (!await quranDirectory.exists()) {
      await quranDirectory.create(recursive: true);
    }
    for (final key in _quranEditions.keys) {
      final savedPath = prefs.getString('mentor_quran_pdf_$key');
      if (!(key == 'quran_1' && refreshDefaultPdf) &&
          savedPath != null &&
          savedPath.isNotEmpty &&
          await File(savedPath).exists()) {
        paths[key] = savedPath;
        continue;
      }
      // Install the bundled PDF into private app storage on first launch.
      final bundledPath = 'assets/quran/$key.pdf';
      try {
        final data = await rootBundle.load(bundledPath);
        final destination = '${quranDirectory.path}/$key.pdf';
        await File(destination).writeAsBytes(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          flush: true,
        );
        paths[key] = destination;
        await prefs.setString('mentor_quran_pdf_$key', destination);
      } catch (e) {
        debugPrint('Bundled Quran PDF unavailable ($key): $e');
      }
    }
    if (refreshDefaultPdf && paths.containsKey('quran_1')) {
      await prefs.setString('mentor_quran_default_version', defaultPdfVersion);
      edition = 'quran_1';
      await prefs.setString('mentor_quran_pdf_edition', edition);
    }
    if (!mounted) return;
    setState(() {
      selectedQuranEdition = (paths.containsKey(edition) && _quranEditions.containsKey(edition)) ? edition : 'quran_1';
      quranPdfPaths
        ..clear()
        ..addAll(paths);
    });
  }

  Future<void> _selectQuranPdf(String edition) async {
    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
      if (result == null || result.path == null) return;
      final source = File(result.path!);
      final directory = await getApplicationDocumentsDirectory();
      final quranDirectory = Directory('${directory.path}/quran_pdfs');
      if (!await quranDirectory.exists()) await quranDirectory.create(recursive: true);
      final safeName = '${edition}_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final destination = '${quranDirectory.path}/$safeName';
      await source.copy(destination);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('mentor_quran_pdf_$edition', destination);
      await prefs.setString('mentor_quran_pdf_edition', edition);
      if (!mounted) return;
      setState(() {
        quranPdfPaths[edition] = destination;
        selectedQuranEdition = edition;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_quranEditions[edition]} PDF ထည့်သွင်းပြီးပါပြီ။')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF ထည့်မရပါ: $error')),
      );
    }
  }

  Future<void> _deleteQuranPdf(String edition) async {
    if (edition == 'quran_1') return; // Keep the bundled default protected.
    final path = quranPdfPaths[edition];
    final prefs = await SharedPreferences.getInstance();
    if (path != null) {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } catch (e) {
        debugPrint('Could not delete alternate Qur’an PDF: $e');
      }
    }
    await prefs.remove('mentor_quran_pdf_$edition');
    final wasSelected = selectedQuranEdition == edition;
    if (wasSelected) {
      await prefs.setString('mentor_quran_pdf_edition', 'quran_1');
    }
    if (!mounted) return;
    setState(() {
      quranPdfPaths.remove(edition);
      if (wasSelected) selectedQuranEdition = 'quran_1';
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(wasSelected
          ? 'PDF ဖျက်ပြီး Default Qur’an PDF သို့ ပြန်ပြောင်းလိုက်ပါပြီ။'
          : 'ထည့်ထားသော PDF ကို ဖျက်ပြီးပါပြီ။')),
    );
  }

  Future<void> _chooseQuranEdition(String edition) async {
    final path = quranPdfPaths[edition];
    if (path == null || !File(path).existsSync()) {
      await _selectQuranPdf(edition);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mentor_quran_pdf_edition', edition);
    if (!mounted) return;
    setState(() => selectedQuranEdition = edition);
  }

  Future<void> _openQuranPage(int page) async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final path = quranPdfPaths[selectedQuranEdition];
    if (path == null || !File(path).existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_quranEditions[selectedQuranEdition]} PDF ကို Settings မှာ အရင်ရွေးထည့်ပါ။')),
      );
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      setState(() { selectedIndex = 5; showSettingsFromMore = true; });
      return;
    }
    final safePage = page.clamp(1, 616).toInt();
    final pageOffset = _quranPdfOffsets[selectedQuranEdition] ?? 0;
    quranPdfController?.dispose();
    setState(() {
      quranPdfLoading = true;
      showQuranReader = true;
      showQuranControls = true;
      selectedQuranPage = safePage;
    });
    try {
      final document = await PdfDocument.openFile(path);
      if (!mounted) { await document.close(); return; }
      final count = document.pagesCount;
      final availablePages = (count - pageOffset).clamp(1, count).toInt();
      final actualPage = safePage.clamp(1, availablePages).toInt();
      setState(() {
        quranPdfPageOffset = pageOffset;
        quranPdfPageCount = availablePages;
        selectedQuranPage = actualPage;
        quranPdfController = PdfController(document: Future.value(document), initialPage: actualPage + pageOffset);
        quranPdfLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() { quranPdfLoading = false; showQuranReader = false; });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Qur’an PDF ဖွင့်မရပါ: $error')));
    }
  }

  Future<void> _showQuranIndex(bool para) async {
    final entries = para ? _quranParaStarts : _quranSurahStarts;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: mentorCream,
        title: Text(para ? 'ပါရာဟ်အလိုက် ရွေးရန်' : 'စူရာဟ်အလိုက် ရွေးရန်',
            style: const TextStyle(color: emerald, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.62,
          child: ListView.separated(
            itemCount: entries.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) => ListTile(
              title: Text(entries[index].key, style: const TextStyle(color: emerald)),
              trailing: Text('စာမျက်နှာ ${entries[index].value}', style: const TextStyle(color: emerald, fontWeight: FontWeight.w600)),
              onTap: () { Navigator.pop(dialogContext); _openQuranPage(entries[index].value); },
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('ပိတ်မည်'))],
      ),
    );
  }

  Widget _quranHomePage() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        Row(children: [
          const Expanded(child: Text('ကုရ်အာန်ကျမ်းမြတ်', style: TextStyle(color: emerald, fontSize: 22, fontWeight: FontWeight.bold))),
        IconButton(
          tooltip: 'Quran PDF ရွေးချယ်ရန်',
          onPressed: () => setState(() {
            selectedIndex = 5;
            showQuranPdfSelectionFromSettings = true;
            showSettingsFromMore = false;
          }),
          icon: const Icon(Icons.menu_book_rounded, color: emerald, size: 26),
        ),
        ]),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFFE9E6D7), borderRadius: BorderRadius.circular(18)),
          child: Column(children: [
            const Text('الْقُرْآنُ الْكَرِيمُ', textDirection: ui.TextDirection.rtl, style: TextStyle(fontSize: 28, color: emerald, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('ရွေးချယ်ထားသော မူရှဖ် • ${_quranEditions[selectedQuranEdition]}', style: const TextStyle(color: emerald, fontWeight: FontWeight.w600)),
            const Text('ပါရာဟ် ၃၀ • စူရာဟ် ၁၁၄ • မဒီနာစာမျက်နှာ ၆၀၄', style: TextStyle(color: emerald, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 18),

        TextField(
          controller: quranPageSearchController,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'ကုရ်အာန် PDF စာမျက်နှာ ရှာရန်',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () {
              final page = _parseQuranPage(quranPageSearchController.text);
              if (page == null || page < 1 || page > 616) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('စာမျက်နှာ ၁ မှ ၆၁၆ အတွင်း ထည့်ပါ။')));
              } else { _openQuranPage(page); }
            }),
          ),
          onSubmitted: (value) {
            final page = _parseQuranPage(value);
            if (page != null && page >= 1 && page <= 616) _openQuranPage(page);
          },
        ),
        const SizedBox(height: 14),
        _duaCategoryCard(title: 'ပါရာဟ်အလိုက် ဖတ်ရန်', subtitle: 'ပါရာဟ် ၃၀ ခုထဲမှ ရွေးချယ်ရန်', icon: Icons.menu_book_rounded, onTap: () => _showQuranIndex(true)),
        const SizedBox(height: 12),
        _duaCategoryCard(title: 'စူရာဟ်အလိုက် ဖတ်ရန်', subtitle: 'စူရာဟ် ၁၁၄ ခုထဲမှ ရွေးချယ်ရန်', icon: Icons.list_alt_rounded, onTap: () => _showQuranIndex(false)),
        const SizedBox(height: 12),
        _duaCategoryCard(title: 'နောက်ဆုံးဖတ်ခဲ့သော စာမျက်နှာ', subtitle: 'စာမျက်နှာ $_lastSavedQuranPage မှ ဆက်ဖတ်ရန်', icon: Icons.history_rounded, onTap: () => _openQuranPage(_lastSavedQuranPage)),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () async { await launchUrl(Uri.parse('https://tanzil.net'), mode: LaunchMode.externalApplication); },
          icon: const Icon(Icons.open_in_new, size: 16),
          label: const Text('Arabic Text Source: Tanzil Project'),
          style: TextButton.styleFrom(foregroundColor: emerald),
        ),
      ],
    );
  }

  Future<void> _saveQuranTilawat() async {
    hifzPage = selectedQuranPage;
    taskData['hifzPage'] = selectedQuranPage;
    await saveTaskData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ယနေ့ Qur\'an Tilawat စာမျက်နှာ $selectedQuranPage ကို သိမ်းပြီးပါပြီ။')));
    setState(() {});
  }

  Widget _quranReaderPage() {
    final controller = quranPdfController;
    return Column(children: [
      if (showQuranControls)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
          child: Row(children: [
            IconButton(
              onPressed: () {
                quranPdfController?.dispose();
                quranPdfController = null;
                SystemChrome.setEnabledSystemUIMode(
                  SystemUiMode.edgeToEdge,
                );
                setState(() => showQuranReader = false);
              },
              icon: const Icon(Icons.arrow_back, color: emerald),
            ),
            Expanded(
              child: Text(
                '${_quranEditions[selectedQuranEdition]} • '
                '$selectedQuranPage / $quranPdfPageCount',
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                  SystemChrome.setEnabledSystemUIMode(
                    SystemUiMode.immersiveSticky,
                  );
                  setState(() => showQuranControls = false);
                },
              icon: const Icon(Icons.fullscreen, color: emerald),
            ),
          ]),
        ),
      Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(
            () => showQuranControls = !showQuranControls,
          ),
          child: Container(
            color: mentorCream,
            child: quranPdfLoading || controller == null
                ? const Center(
                    child: CircularProgressIndicator(color: emerald),
                  )
                 : PdfView(
                      key: ValueKey('quran-pdf-$selectedQuranEdition'),
                      controller: controller,
                      scrollDirection: Axis.horizontal,
                      reverse: true,
                      pageSnapping: true,
                      physics: const PageScrollPhysics(),
                      renderer: (page) => page.render(
                        width: page.width * 2.0,
                        height: page.height * 2.0,
                        format: PdfPageImageFormat.jpeg,
                        backgroundColor: '#F4F1E2',
                      ),
                      builders: PdfViewBuilders<DefaultBuilderOptions>(
                        options: const DefaultBuilderOptions(),
                        documentLoaderBuilder: (_) => const ColoredBox(
                          color: mentorCream,
                          child: Center(
                            child: CircularProgressIndicator(color: emerald),
                          ),
                        ),
                        pageLoaderBuilder: (_) => const ColoredBox(
                          color: mentorCream,
                          child: Center(
                            child: CircularProgressIndicator(color: emerald),
                          ),
                        ),
                        errorBuilder: (_, error) => ColoredBox(
                          color: mentorCream,
                          child: Center(
                            child: Text(
                              'Qur’an PDF ဖွင့်မရပါ: $error',
                              style: const TextStyle(color: emerald),
                            ),
                          ),
                        ),
                      ),
                      onPageChanged: (page) {
                        final printedPage = (page - quranPdfPageOffset)
                            .clamp(1, quranPdfPageCount)
                            .toInt();
                        if (mounted && printedPage != selectedQuranPage) {
                          setState(() => selectedQuranPage = printedPage);
                        }
                      },
                      onDocumentError: (error) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Qur’an PDF ဖွင့်မရပါ: $error'),
                            ),
                          );
                        }
                      },
                    ),
          ),
        ),
      ),
      if (showQuranControls && controller != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            IconButton(
              onPressed: selectedQuranPage < quranPdfPageCount
                  ? () => controller.animateToPage(
                          selectedQuranPage + quranPdfPageOffset + 1,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      )
                  : null,
              icon: const Icon(Icons.chevron_left, color: emerald),
            ),
            Expanded(
              child: Center(
                child: Text(
                  'စာမျက်နှာ $selectedQuranPage',
                  style: const TextStyle(
                    color: emerald,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: selectedQuranPage > 1
                  ? () => controller.animateToPage(
                          selectedQuranPage + quranPdfPageOffset - 1,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      )
                  : null,
              icon: const Icon(Icons.chevron_right, color: emerald),
            ),
            FilledButton.icon(
              onPressed: _saveQuranTilawat,
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('သိမ်းမည်'),
            ),
          ]),
        ),
    ]);
  }

  static const List<String> _rabbanaTitles = [
    'ကောင်းမှုကုသိုလ် (အမလ်) များ လက်ခံတော်မူရန် ဒုအာ',
    'မိမိနှင့် သားစဉ်မြေးဆက် အစ္စလာမ်၌ တည်တံ့စေရန်နှင့် သောင်ဝ်ဗဟ်လက်ခံတော်မူရန် ဒုအာ',
    'နှစ်ဘဝကောင်းကျိုးရရန်နှင့် ဂျဟန္နမ်မီးမှ ကင်းလွတ်ရန် ဒုအာ',
    'သည်းခံနိုင်စွမ်း၊ ခြေလှမ်းခိုင်မြဲမှုနှင့် အောင်နိုင်မှုရရန် ဒုအာ',
    'မေ့လျော့မိ၍ဖြစ်စေ၊ မှားယွင်းမိ၍ဖြစ်စေ အပြစ်မယူရန် ဒုအာ',
    'မခံမရပ်နိုင်သော ဝန်ထုပ်ဝန်ပိုးများ မထမ်းဆောင်ရစေရန် ဒုအာ',
    'ဝန်ပိုမထမ်းရစေရန်၊ ခွင့်လွှတ်သနားတော်မူရန်နှင့် ကူညီအောင်မြင်စေရန် ဒုအာ',
    'ဟိဒါယသ်ရပြီးနောက် စိတ်နှလုံးတိမ်းစောင်းခြင်းမှ ကင်းဝေးစေရန် ဒုအာ',
    'ကိယာမသ်နေ့ (စုရုံးမည့်နေ့) ကို ယုံကြည်သက်ဝင်ကြောင်း လျှောက်ထားသည့် ဒုအာ',
    'အီမာန်ယူ၍ အပြစ်များလွတ်ငြိမ်းခွင့်နှင့် ငရဲမီးမှ ကင်းဝေးစေရန် ဒုအာ',
    'ကျမ်းမြတ်နှင့် တမန်တော်မြတ်နောက် လိုက်နာသူများစာရင်းတွင် ပါဝင်ရန် ဒုအာ',
    'အပြစ်များနှင့် ကျူးလွန်မိသမျှ လွတ်ငြိမ်းခွင့်ရရန်နှင့် ခြေလှမ်းခိုင်မြဲစေရန် ဒုအာ',
    'စကြဝဠာဖန်ဆင်းမှုကို ဆင်ခြင်ကာ ငရဲမီးမှ ကင်းလွတ်ရန် ဒုအာ',
    'ငရဲမီး၏ အရှက်တကွဲဖြစ်မှုမှ ကင်းလွတ်ရန် တောင်းဆုပြုသည့် ဒုအာ',
    'အီမာန်သို့ ဖိတ်ခေါ်သံကို ကြားနာ၍ သက်ဝင်ယုံကြည်ကြောင်း လျှောက်ထားသည့် ဒုအာ',
    'အပြစ်များ ခွင့်လွှတ်ဖယ်ရှားခံရပြီး သူတော်ကောင်းများနှင့်အတူ သေဆုံးရန် ဒုအာ',
    'ကိယာမသ်နေ့တွင် အရှက်တကွဲမဖြစ်ရစေရန်နှင့် ကတိတော်ပါ ဆုလာဘ်များရရန် ဒုအာ',
    'မတရားပြုကျင့်သူများကြားမှ လွတ်မြောက်ရန်နှင့် ကူညီစောင့်ရှောက်သူရရန် ဒုအာ',
    'သက်သေခံသူတော်ကောင်းများနှင့်အတူ မှတ်တမ်းတင်ခံရန် ဒုအာ',
    'ကောင်းကင်မှ စားသောက်ဖွယ်ရာနှင့် ရိက္ခာကျေးဇူးတော် ချီးမြှင့်ခံရန် ဒုအာ',
    'မိမိကိုယ်ကို နှိပ်စက်မိသည့် အပြစ်များအတွက် လွတ်ငြိမ်းခွင့်နှင့် သနားကရုဏာရရန် ဒုအာ',
    'မတရားပြုကျင့်သူများနှင့်အတူ မပါဝင်ရစေရန် ဒုအာ',
    'အမှန်တရားဖြင့် စီရင်ဆုံးဖြတ်တော်မူရန်နှင့် အောင်မြင်မှုရရန် ဒုအာ',
    'သည်းခံနိုင်စွမ်းရရှိပြီး မွတ်စလင်မ်အဖြစ် သေဆုံးခွင့်ရရန် ဒုအာ',
    'မတရားသူများ၏ နှိပ်စက်စမ်းသပ်မှုဘေးမှ လွတ်မြောက်ရန် ဒုအာ',
    'လျှို့ဝှက်ချက်နှင့် ထင်ရှားချက်အားလုံးကို အလ္လာဟ်သိမြင်တော်မူကြောင်း လျှောက်ထားသည့် ဒုအာ',
    'တောင်းဆုဒုအာများ လက်ခံတော်မူရန် ဒုအာ',
    'မိမိ၊ မိဘနှစ်ပါးနှင့် မုအ်မင်န်အပေါင်းတို့ စစ်ဆေးမည့်နေ့တွင် လွတ်ငြိမ်းချမ်းသာခွင့်ရရန် ဒုအာ',
    'သနားကရုဏာတော်နှင့် ကိစ္စရပ်တိုင်းတွင် မှန်ကန်သောလမ်းညွှန်မှုရရန် ဒုအာ',
    'ရန်သူ၏ ကျူးကျော်စော်ကားမှုနှင့် နှိပ်စက်မှုမှ ကာကွယ်ပေးတော်မူရန် ဒုအာ',
    'အီမာန်ယူ၍ လွတ်ငြိမ်းခွင့်နှင့် အမွန်မြတ်ဆုံး ကရုဏာတော်ရရန် ဒုအာ',
    'ဂျဟန္နမ်ငရဲ၏ ပြစ်ဒဏ်ဘေးမှ လွဲဖယ်ကင်းလွတ်ရန် ဒုအာ',
    'မျက်စိအေးစရာ ဇနီး/ခင်ပွန်းနှင့် သားသမီးများရရှိပြီး သူတော်စင်တို့၏ ခေါင်းဆောင်ဖြစ်ရန် ဒုအာ',
    'အရှင်မြတ်၏ ခွင့်လွှတ်မှုနှင့် ကျေးဇူးသိတတ်မှုကို ချီးမွမ်းတောင်းခံသည့် ဒုအာ',
    'သောင်ဝ်ဗဟ်ပြု၍ လမ်းမှန်လိုက်သူများအတွက် လွတ်ငြိမ်းခွင့်နှင့် ငရဲမှကင်းဝေးရန် ဒုအာ',
    'မိသားစုဆွေမျိုးသားချင်းများနှင့်အတူ အဒ်န်ဂျန္နသ်သို့ ဝင်ရောက်ခွင့်ရရန် ဒုအာ',
    'ရှေးယခင် မုအ်မင်န်များအတွက် လွတ်ငြိမ်းခွင့်နှင့် မိမိစိတ်နှလုံးတွင် မနာလိုမုန်းထားမှုကင်းစင်ရန် ဒုအာ',
    'အရှင်မြတ်အပေါ်သာ လုံးဝယုံကြည်အားကိုးကြောင်း တဝက္ကုလ်ပြုသည့် ဒုအာ',
    'ကာဖိရ်များ၏ စမ်းသပ်နှောင့်ယှက်မှုမခံရစေရန်နှင့် လွတ်ငြိမ်းခွင့်ရရန် ဒုအာ',
    'ကိယာမသ်နေ့တွင် မိမိတို့၏ အလင်းရောင် ပြည့်စုံစေရန်နှင့် လွတ်ငြိမ်းခွင့်ရရန် ဒုအာ',
    'စင်ကြယ်မွန်မြတ်သော သားသမီးရတနာ ထွန်းကားရန် ဒုအာ',
    'တစ်ဦးတည်း အထီးကျန်မဖြစ်စေဘဲ သားသမီးရတနာ ချီးမြှင့်တော်မူရန် ဒုအာ',
    'မိမိနှင့် ညီအစ်ကိုမောင်နှမများအတွက် လွတ်ငြိမ်းခွင့်နှင့် သနားကရုဏာရရန် ဒုအာ',
    'ရင်ဘတ်ကျယ်ဝန်းစေရန်၊ အလုပ်ကိစ္စလွယ်ကူစေရန်နှင့် စကားပြောဆိုမှု ချောမွေ့စေရန် ဒုအာ',
    'အသိဉာဏ်ပညာ၊ သူတော်ကောင်းအဖော်၊ နာမည်ကောင်းနှင့် ဂျန္နသ်အမွေခံဖြစ်ရန် ဒုအာ',
    'ကျေးဇူးသိတတ်ရန်၊ ကောင်းမှုပြုနိုင်ရန်နှင့် သူတော်ကောင်းများစာရင်းတွင် ပါဝင်ရန် ဒုအာ',
    'မသိနားမလည်ဘဲ တောင်းဆိုမိခြင်းမှ ခိုလှုံရန်နှင့် လွတ်ငြိမ်းခွင့်ရရန် ဒုအာ',
    'တရားမျှတစွာ စီရင်ဆုံးဖြတ်တော်မူရန်နှင့် အကူအညီတောင်းခံသည့် ဒုအာ',
    'မင်္ဂလာအပေါင်းနှင့် ပြည့်စုံသော နေရာ၌ နေရာချပေးတော်မူရန် (ခရီး/အိမ်သစ်) ဒုအာ',
    'မိမိနှင့် မိသားစုအား မကောင်းမှုပြုသူတို့၏ ဘေးရန်မှ ကယ်တင်တော်မူရန် ဒုအာ',
    'အရှင့်ကျေးဇူးတော်ကြောင့် မတရားသူများကို ဘယ်သောအခါမျှ မကူညီမိစေရန် ဒုအာ',
    'အရှင်ချီးမြှင့်မည့် မည်သည့်ကောင်းကျိုးရိက္ခာကိုမဆို လိုအပ်နေကြောင်း တောင်းခံသည့် ဒုအာ',
    'သူတော်ကောင်းသားသမီး ရတနာ ချီးမြှင့်တော်မူရန် ဒုအာ',
    'ကျေးဇူးသိတတ်ရန်၊ သားစဉ်မြေးဆက် ကောင်းမွန်စေရန်နှင့် သောင်ဝ်ဗဟ်ပြုသည့် ဒုအာ',
    'မိဘနှစ်ပါးအပေါ် သနားကရုဏာထားတော်မူရန် ဒုအာ',
    'မိမိ၊ မိဘနှစ်ပါး၊ အိမ်သို့ဝင်လာသူနှင့် မုအ်မင်န်အားလုံး လွတ်ငြိမ်းချမ်းသာခွင့်ရရန် ဒုအာ',
    'မိမိနှင့် သားစဉ်မြေးဆက် နမားဇ်တည်ဆောက်သူများဖြစ်စေရန် ဒုအာ',
    'မိမိနေထိုင်ရာမြို့ရွာ အေးချမ်းလုံခြုံပြီး ရိက္ခာပေါကြွယ်ဝစေရန် ဒုအာ',
    'မှန်ကန်စွာ ဝင်ထွက်သွားလာနိုင်ရန်နှင့် အောင်မြင်မှုအင်အား ချီးမြှင့်တော်မူရန် ဒုအာ',
    'အသက်ကြီးရင့်ချိန်တွင် မျှော်လင့်ချက်မပျက်ဘဲ တောင်းဆုပြည့်ဝစေရန် ဒုအာ',
    'အသိပညာဗဟုသုတ တိုးပွားစေရန် ဒုအာ',
    'မတရားပြုကျင့်သူများအထဲတွင် မပါဝင်ရစေရန် ဒုအာ',
    'လွတ်ငြိမ်းခွင့်နှင့် အမွန်မြတ်ဆုံး သနားကရုဏာတော်ရရန် ဒုအာ',
    'မတရားပြုကျင့်သူတို့၏ ဘေးရန်မှ လွတ်မြောက်ရန် ဒုအာ',
    'ပျက်စီးရာပျက်စီးကြောင်းပြုသူများအပေါ် အောင်မြင်မှုရရန် ဒုအာ',
    'ဂျန္နသ်တွင် အရှင့်ထံတော်ပါး၌ အိမ်တစ်လုံး တည်ဆောက်ပေးတော်မူရန် ဒုအာ',
    'မတရားကျူးလွန်သော ကာဖိရ်များ မကျန်ရစ်စေရန် ဒုအာ',
    'တိုင်းပြည်အေးချမ်းစေရန်နှင့် မိမိနှင့်သားသမီးများ ရုပ်တုကိုးကွယ်ခြင်းမှ ကင်းဝေးရန် ဒုအာ',
    'မတရားစွပ်စွဲငြင်းပယ်သူများအပေါ် ကူညီအောင်မြင်စေရန် ဒုအာ',
    'လွတ်ငြိမ်းခွင့်နှင့် မည်သူမျှမရဖူးသည့် ဘုန်းတန်ခိုးအာဏာရရန် ဒုအာ',
  ];

  Widget _rabbanaPage() {
    if (selectedDuaIndex != null) return _duaDetailPage(rabbanaDuas);

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
        child: Row(children: [
          IconButton(
            onPressed: () => setState(() => duaSection = -1),
            icon: Icon(Icons.arrow_back,
                color: Theme.of(context).colorScheme.primary),
          ),
          Expanded(
            child: Text(
              'Rabbana Dua (${rabbanaDuas.length})',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ]),
      ),
      _duaSettingsButton(),
      Expanded(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: rabbanaDuas.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) => Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              leading: CircleAvatar(
                backgroundColor:
                    Theme.of(context).colorScheme.primaryContainer,
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              title: Text(
                rabbanaDuas[index].title.isNotEmpty
                    ? rabbanaDuas[index].title
                    : 'ဒုအာ ${index + 1}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              trailing: Icon(
                Icons.chevron_right,
                color: Theme.of(context).colorScheme.primary,
              ),
              onTap: () => setState(() {
                selectedDuaIndex = index;
                duaPageController?.dispose();
                duaPageController = PageController(initialPage: index);
              }),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _rabbanaImageDetail() {
    final controller = duaPageController ??= PageController(initialPage: selectedDuaIndex ?? 0);
    return Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 8, 16, 8), child: Row(children: [
        IconButton(onPressed: () => setState(() => selectedDuaIndex = null), icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary)),
        Expanded(child: Text('(${selectedDuaIndex! + 1}) ${_rabbanaTitles[selectedDuaIndex!]}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 16))),
      ])),
      Expanded(child: PageView.builder(controller: controller, itemCount: 70, onPageChanged: (index) => setState(() => selectedDuaIndex = index),
        itemBuilder: (context, index) => InteractiveViewer(minScale: 1, maxScale: 4, child: Center(child: Image.asset('assets/images/rabbana/page-${(index + 1).toString().padLeft(2, '0')}.jpg', fit: BoxFit.contain, width: double.infinity, errorBuilder: (_, __, ___) => const Text('Rabbana PDF စာမျက်နှာကို ဖွင့်မရပါ။')))),
      )),
      Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        OutlinedButton.icon(onPressed: selectedDuaIndex! > 0 ? () => controller.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_left), label: const Text('ရှေ့')),
        Text('${selectedDuaIndex! + 1} / 70', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold)),
        OutlinedButton.icon(onPressed: selectedDuaIndex! < 69 ? () => controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_right), label: const Text('နောက်')),
      ])),
    ]);
  }

  Widget _duaDetailPage(List<DuaEntry> entries) {
    final controller = duaPageController ??= PageController(initialPage: selectedDuaIndex ?? 0);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        child: Row(children: [
          IconButton(onPressed: () => setState(() => selectedDuaIndex = null), icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary)),
          Expanded(child: Text('${selectedDuaIndex! + 1} / ${entries.length}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 18))),
        ]),
      ),
      _duaSettingsButton(),
      Expanded(child: PageView.builder(
        controller: controller,
        itemCount: entries.length,
        onPageChanged: (index) => setState(() => selectedDuaIndex = index),
        itemBuilder: (context, index) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), child: _duaEntryCard(entries[index], index + 1)),
      )),
      Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        OutlinedButton.icon(onPressed: selectedDuaIndex! > 0 ? () => controller.previousPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_left), label: const Text('ရှေ့')),
        OutlinedButton.icon(onPressed: selectedDuaIndex! < entries.length - 1 ? () => controller.nextPage(duration: const Duration(milliseconds: 220), curve: Curves.easeOut) : null, icon: const Icon(Icons.chevron_right), label: const Text('နောက်')),
      ])),
    ]);
  }

  Widget duaSearchPage() {
    final query = duaSearchController.text.trim().toLowerCase();
    final all = <MapEntry<String, DuaEntry>>[
      ...masnoonDuas.map((d) => MapEntry('Masnoon Dua', d)),
      ...rabbanaDuas.map((d) => MapEntry('Rabbana Dua', d)),
      ...hadithDuas.map((d) => MapEntry('Hadith Dua', d)),
    ];
    final results = query.isEmpty ? <MapEntry<String, DuaEntry>>[] : all.where((entry) {
      final d = entry.value;
      return entry.key.toLowerCase().contains(query) || d.title.toLowerCase().contains(query) ||
          d.arabic.toLowerCase().contains(query) || d.transliteration.toLowerCase().contains(query) ||
          _meaningTextForDua(d).toLowerCase().contains(query);
    }).toList();

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 16, 12),
        child: Row(children: [
          IconButton(onPressed: () => setState(() => showDuaSearch = false), icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.primary)),
          Expanded(child: Text('Search Dua', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 21, fontWeight: FontWeight.bold))),
        ]),
      ),
      _duaSettingsButton(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: TextField(
          controller: duaSearchController,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ဒုအာအမည်၊ အာရဗီ၊ အသံထွက်၊ အဓိပ္ပာယ် ရှာရန်',
            prefixIcon: Icon(Icons.search, color: Theme.of(context).colorScheme.primary),
            suffixIcon: IconButton(icon: Icon(Icons.clear, color: Theme.of(context).colorScheme.primary), onPressed: () { duaSearchController.clear(); setState(() {}); }),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
          ),
        ),
      ),
      Expanded(
        child: query.isEmpty
            ? const Center(child: Text('ရှာဖွေရန် စာရိုက်ထည့်ပါ။', style: TextStyle(color: const Color(0xFF55745F))))
            : results.isEmpty
                ? const Center(child: Text('ဒုအာ မတွေ့ပါ။', style: TextStyle(color: const Color(0xFF55745F))))
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(padding: const EdgeInsets.only(left: 4, bottom: 5), child: Text(results[index].key, style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontSize: 12, fontWeight: FontWeight.bold))),
                      _duaEntryCard(results[index].value, index + 1),
                    ]),
                  ),
      ),
    ]);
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
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Row(
          children: [
            Container(
              width: 54, height: 54,
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 29),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 5),
                  Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.secondary),
          ],
        ),
      ),
    );
  }

  Widget _duaEntryCard(DuaEntry dua, int number, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_titleTextForDua(dua).isNotEmpty ? _titleTextForDua(dua) : 'Dua $number', style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Directionality(
            textDirection: ui.TextDirection.rtl,
            child: Text(
              _applyLamAlifPresentation(_arabicTextForDua(dua)),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: _duaArabicSize, height: 2.35, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w400, fontFamily: 'AlQuranIndoPak'),
            ),
          ),
          if (dua.category.isEmpty && !rabbanaDuas.contains(dua)) ...[
            const SizedBox(height: 18),
            Text('အသံထွက်', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            Text(dua.transliteration, style: TextStyle(fontSize: 14, height: 1.6, color: Theme.of(context).colorScheme.onSurface)),
          ],
          if (dua.category.isEmpty) ...[
            const SizedBox(height: 14),
            Text('မြန်မာအဓိပ္ပာယ်', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            Text(_meaningTextForDua(dua), style: TextStyle(fontSize: 14, height: 1.8, color: Theme.of(context).colorScheme.onSurface)),
          ],
          if (dua.reference.isNotEmpty && dua.category.isEmpty) ...[
            const SizedBox(height: 12),
            Text('ရင်းမြစ်: ${dua.reference}', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5)),
          ],
        ],
      ),
    ));
  }

  Widget featureCard(String title, IconData icon, int index) {
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedIndex = index),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 22),
          decoration: BoxDecoration(
            color: mentorCream,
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
            style: TextStyle(color: const Color(0xFF55745F)),
          ),
        ],
      ),
    );
  }
}
