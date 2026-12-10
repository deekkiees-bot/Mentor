import 'dart:async';
import 'dart:math' as math;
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
            qiblaPage(),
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
