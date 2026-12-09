
import 'package:flutter/material.dart';

void main() {
  runApp(const MentorApp());
}

const Color emerald = Color(0xFF064E3B);
const Color gold = Color(0xFFD4AF37);
const Color background = Color(0xFFF7F8F5);

class MentorApp extends StatelessWidget {
  const MentorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MENTOR',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(seedColor: emerald),
        fontFamily: 'Roboto',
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
  int selectedIndex = 0;
  bool isMyanmar = true;

  final List<String> titles = [
    'Home',
    'Qibla',
    'Dua',
    'Tasks',
    'More',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: selectedIndex,
          children: [
            _homePage(),
            _placeholder('Qibla Compass', Icons.explore),
            _placeholder('Dua Collection', Icons.menu_book),
            _placeholder('Daily Tasks', Icons.task_alt),
            _placeholder('More Features', Icons.grid_view),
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
            selectedIcon: Icon(Icons.home, color: emerald),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore, color: emerald),
            label: 'Qibla',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book, color: emerald),
            label: 'Dua',
          ),
          NavigationDestination(
            icon: Icon(Icons.task_alt_outlined),
            selectedIcon: Icon(Icons.task_alt, color: emerald),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view, color: emerald),
            label: 'More',
          ),
        ],
      ),
    );
  }

  Widget _homePage() {
    return SingleChildScrollView(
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
                onPressed: () {
                  setState(() => isMyanmar = !isMyanmar);
                },
                icon: const Icon(Icons.language, color: emerald),
              ),
              Text(
                isMyanmar ? 'MM' : 'EN',
                style: const TextStyle(
                  color: emerald,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            isMyanmar ? 'မင်္ဂလာပါ' : 'Welcome',
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: Color(0xFF26352E),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isMyanmar
                ? 'သင့်ရဲ့ နေ့စဉ်အချိန်တွေကို အကျိုးရှိစွာ အသုံးချပါ။'
                : 'Make your daily moments meaningful.',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 22),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [emerald, Color(0xFF087F5B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        color: gold, size: 17),
                    SizedBox(width: 5),
                    Text(
                      'YOUR LOCATION',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Prayer Times',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Prayer schedule will appear here',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'NEXT PRAYER',
                            style: TextStyle(
                              color: gold,
                              fontSize: 10,
                              letterSpacing: 1,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Fajr',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '--:--:--',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          const Text(
            'Daily Prayers',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF26352E),
            ),
          ),
          const SizedBox(height: 13),
          _prayerList(),
          const SizedBox(height: 25),
          const Text(
            'Explore MENTOR',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF26352E),
            ),
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              _featureCard('Qibla', Icons.explore, 1),
              const SizedBox(width: 12),
              _featureCard('Dua', Icons.menu_book, 2),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _featureCard('Daily Tasks', Icons.task_alt, 3),
              const SizedBox(width: 12),
              _featureCard('More', Icons.grid_view, 4),
            ],
          ),
          const SizedBox(height: 25),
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
          const SizedBox(height: 15),
        ],
      ),
    );
  }

  Widget _prayerList() {
    const prayers = [
      ['Fajr', 'الفجر', Icons.wb_twilight],
      ['Sunrise', 'الشروق', Icons.wb_sunny_outlined],
      ['Dhuhr', 'الظهر', Icons.wb_sunny],
      ['Asr', 'العصر', Icons.sunny],
      ['Maghrib', 'المغرب', Icons.wb_twilight],
      ['Isha', 'العشاء', Icons.nightlight_round],
    ];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: prayers.map((prayer) {
          return ListTile(
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFEAF2ED),
              child: Icon(prayer[2] as IconData, color: emerald, size: 20),
            ),
            title: Text(
              prayer[0] as String,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            trailing: Text(
              prayer[1] as String,
              style: const TextStyle(
                color: emerald,
                fontSize: 17,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _featureCard(String title, IconData icon, int index) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => selectedIndex = index),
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

  Widget _placeholder(String title, IconData icon) {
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

