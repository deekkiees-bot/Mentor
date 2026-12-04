
import 'package:flutter/material.dart';

void main() {
  runApp(const MentorApp());
}

const Color emerald = Color(0xFF063D35);
const Color deepGreen = Color(0xFF042C28);
const Color gold = Color(0xFFD6B66C);
const Color cream = Color(0xFFF7F5EF);

class MentorApp extends StatelessWidget {
  const MentorApp({super.key});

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
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const HomeScreen(),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: deepGreen,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 116,
              height: 116,
              decoration: BoxDecoration(
                color: emerald,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: gold, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: gold.withOpacity(0.15),
                    blurRadius: 30,
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.nightlight_round,
                    color: gold,
                    size: 46,
                  ),
                  Positioned(
                    top: 17,
                    right: 20,
                    child: Icon(
                      Icons.star,
                      color: gold,
                      size: 17,
                    ),
                  ),
                  Positioned(
                    bottom: 17,
                    child: Text(
                      'M',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 39,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              'MENTOR',
              style: TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.bold,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'YOUR TIME. YOUR DIRECTION.',
              style: TextStyle(
                color: gold,
                fontSize: 10,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 55),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                color: gold,
                strokeWidth: 2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'MENTOR',
                    style: TextStyle(
                      color: emerald,
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.settings_outlined,
                      color: emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [emerald, deepGreen],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TODAY',
                      style: TextStyle(
                        color: gold,
                        letterSpacing: 3,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Prayer Times',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your daily time and direction',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 25),
                    const Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: gold,
                          size: 18,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Select your location',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),
              const Text(
                'Prayer Schedule',
                style: TextStyle(
                  color: deepGreen,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),

              const PrayerTile(
                icon: Icons.wb_twilight,
                name: 'Fajr',
                subtitle: 'Dawn prayer',
                time: '--:--',
              ),
              const PrayerTile(
                icon: Icons.wb_sunny_outlined,
                name: 'Sunrise',
                subtitle: 'Sunrise time',
                time: '--:--',
              ),
              const PrayerTile(
                icon: Icons.wb_sunny,
                name: 'Dhuhr',
                subtitle: 'Noon prayer',
                time: '--:--',
              ),
              const PrayerTile(
                icon: Icons.wb_cloudy_outlined,
                name: 'Asr',
                subtitle: 'Afternoon prayer',
                time: '--:--',
              ),
              const PrayerTile(
                icon: Icons.wb_twilight,
                name: 'Maghrib',
                subtitle: 'Sunset prayer',
                time: '--:--',
              ),
              const PrayerTile(
                icon: Icons.nights_stay_outlined,
                name: 'Isha',
                subtitle: 'Night prayer',
                time: '--:--',
              ),

              const SizedBox(height: 25),
              Center(
                child: Text(
                  'MENTOR • YOUR TIME. YOUR DIRECTION.',
                  style: TextStyle(
                    color: emerald.withOpacity(0.6),
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PrayerTile extends StatelessWidget {
  final IconData icon;
  final String name;
  final String subtitle;
  final String time;

  const PrayerTile({
    super.key,
    required this.icon,
    required this.name,
    required this.subtitle,
    required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: emerald.withOpacity(0.07),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: gold, size: 27),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: deepGreen,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          Text(
            time,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: emerald,
            ),
          ),
        ],
      ),
    );
  }
}
