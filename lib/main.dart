 import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MentorApp());
}

const Color emerald = Color(0xFF063D35);
const Color deepGreen = Color(0xFF042C28);
const Color gold = Color(0xFFD6B66C);
const Color cream = Color(0xFFF7F5EF);

class MentorApp extends StatefulWidget {
  const MentorApp({super.key});

  @override
  State<MentorApp> createState() => _MentorAppState();
}

class _MentorAppState extends State<MentorApp> {
  bool isDark = false;
  bool isMyanmar = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MENTOR',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          primary: emerald,
          secondary: gold,
          brightness: Brightness.light,
        ),
        fontFamily: isMyanmar ? null : 'Roboto',
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: emerald,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: MentorHome(
        isMyanmar: isMyanmar,
        isDark: isDark,
        onLanguageChanged: (value) {
          setState(() => isMyanmar = value);
        },
        onThemeChanged: (value) {
          setState(() => isDark = value);
        },
      ),
    );
  }
}

class MentorHome extends StatefulWidget {
  final bool isMyanmar;
  final bool isDark;
  final ValueChanged<bool> onLanguageChanged;
  final ValueChanged<bool> onThemeChanged;

  const MentorHome({
    super.key,
    required this.isMyanmar,
    required this.isDark,
    required this.onLanguageChanged,
    required this.onThemeChanged,
  });

  @override
  State<MentorHome> createState() => _MentorHomeState();
}

class _MentorHomeState extends State<MentorHome> {
  int selectedIndex = 0;

  String get tMyanmar => widget.isMyanmar ? 'ယနေ့ ဆုတောင်းချိန်များ' : 'Today Prayer Times';

  final List<Map<String, String>> prayers = [
    {'name': 'Fajr', 'myanmar': 'ဖဂျရ်', 'time': '--:--', 'icon': '🌙'},
    {'name': 'Sunrise', 'myanmar': 'နေထွက်ချိန်', 'time': '--:--', 'icon': '🌅'},
    {'name': 'Dhuhr', 'myanmar': 'ဇုဟ်ရ်', 'time': '--:--', 'icon': '☀️'},
    {'name': 'Asr', 'myanmar': 'အဆွရ်', 'time': '--:--', 'icon': '🌤️'},
    {'name': 'Maghrib', 'myanmar': 'မဂ်ရိဗ်', 'time': '--:--', 'icon': '🌇'},
    {'name': 'Isha', 'myanmar': 'အိရှာ', 'time': '--:--', 'icon': '🌃'},
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      homePage(),
      const FeaturePage(title: 'Qibla', subtitle: 'Qibla Compass'),
      const FeaturePage(title: 'Calendar', subtitle: 'Prayer & Hijri Calendar'),
      settingsPage(),
    ];

    return Scaffold(
      body: SafeArea(child: pages[selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() => selectedIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: widget.isMyanmar ? 'ပင်မ' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            label: 'Qibla',
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            label: widget.isMyanmar ? 'ပြက္ခဒိန်' : 'Calendar',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: widget.isMyanmar ? 'ဆက်တင်' : 'Settings',
          ),
        ],
      ),
    );
  }

  Widget homePage() {
    return ListView(
      padding: const EdgeInsets.all(20),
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
              child: const Center(
                child: Text(
                  'M',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MENTOR',
                  style: TextStyle(
                    color: emerald,
                    fontWeight: FontWeight.bold,
                    fontSize: 21,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  'YOUR TIME. YOUR DIRECTION.',
                  style: TextStyle(fontSize: 9, letterSpacing: 1),
                ),
              ],
            ),
            const Spacer(),
            IconButton(
              onPressed: () {},
              icon: const Icon(Icons.notifications_none),
            ),
          ],
        ),
        const SizedBox(height: 25),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [emerald, deepGreen],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tMyanmar,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 15),
              Text(
                DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Icon(Icons.location_on_outlined, color: gold, size: 19),
                  SizedBox(width: 5),
                  Text(
                    'Select your location',
                    style: TextStyle(color: Colors.white70),
                  ),
                  Spacer(),
                  Icon(Icons.keyboard_arrow_down, color: gold),
                ],
              ),
              const SizedBox(height: 22),
              const Divider(color: Colors.white24),
              const SizedBox(height: 12),
              Text(
                widget.isMyanmar ? 'နောက်လာမည့် ဆုတောင်းချိန်' : 'NEXT PRAYER',
                style: const TextStyle(color: gold, fontSize: 12),
              ),
              const SizedBox(height: 8),
              const Text(
                '--:--',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                widget.isMyanmar ? 'အချိန်တွက်ချက်ရန် လိုအပ်သည်' : 'Prayer calculation pending',
                style: const TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
        const SizedBox(height: 25),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.isMyanmar ? 'ဆုတောင်းချိန်ဇယား' : 'Prayer Schedule',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: emerald,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                setState(() => selectedIndex = 2);
              },
              child: Text(widget.isMyanmar ? 'အားလုံး' : 'View Calendar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...prayers.map((prayer) => prayerTile(prayer)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: gold.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              const Icon(Icons.explore, color: emerald, size: 35),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Find Qibla Direction',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: emerald,
                      ),
                    ),
                    const Text(
                      'Find the direction of the Kaaba',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() => selectedIndex = 1);
                },
                icon: const Icon(Icons.arrow_forward, color: emerald),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget prayerTile(Map<String, String> prayer) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: emerald.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Text(prayer['icon']!, style: const TextStyle(fontSize: 23)),
          const SizedBox(width: 15),
          Expanded(
            child: Text(
              widget.isMyanmar ? prayer['myanmar']! : prayer['name']!,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            prayer['time']!,
            style: const TextStyle(
              color: emerald,
              fontWeight: FontWeight.bold,
              fontSize: 16,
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
        Text(
          widget.isMyanmar ? 'ဆက်တင်များ' : 'Settings',
          style: const TextStyle(
            fontSize: 25,
            color: emerald,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        SwitchListTile(
          title: Text(widget.isMyanmar ? 'မြန်မာဘာသာ' : 'Myanmar Language'),
          subtitle: const Text('Myanmar / English'),
          value: widget.isMyanmar,
          onChanged: widget.onLanguageChanged,
        ),
        SwitchListTile(
          title: Text(widget.isMyanmar ? 'အမှောင်ပုံစံ' : 'Dark Mode'),
          value: widget.isDark,
          onChanged: widget.onThemeChanged,
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.location_on_outlined),
          title: Text(widget.isMyanmar ? 'တည်နေရာ' : 'Location'),
          subtitle: const Text('GPS / Manual City'),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.calculate_outlined),
          title: Text(widget.isMyanmar ? 'ဆုတောင်းချိန်တွက်ချက်မှု' : 'Calculation Method'),
          onTap: () {},
        ),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('About MENTOR'),
          subtitle: const Text('Version 1.0.0'),
        ),
      ],
    );
  }
}

class FeaturePage extends StatelessWidget {
  final String title;
  final String subtitle;

  const FeaturePage({
    super.key,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.auto_awesome, size: 65, color: gold),
            const SizedBox(height: 20),
            Text(
              title,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: emerald,
              ),
            ),
            const SizedBox(height: 10),
            Text(subtitle),
            const SizedBox(height: 15),
            const Text(
              'This feature will be available in the next development stage.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

