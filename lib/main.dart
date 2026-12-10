import 'dart:async';
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';

void main() {
  runApp(const MentorApp());
}

const Color emerald = Color(0xFF064E3B);
const Color gold = Color(0xFFD4AF37);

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
            placeholder('Qibla Compass', Icons.explore),
            placeholder('Dua Collection', Icons.menu_book),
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
