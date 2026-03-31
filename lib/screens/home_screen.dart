import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/fair.dart';
import '../services/location_service.dart';
import '../services/participation_service.dart';
import 'history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocationService locationService = LocationService();
  final MapController mapController = MapController();

  final List<Fair> fairs = const [
    Fair(
      name: 'Edu Fair 2026',
      venue: 'Persada Johor, Johor Bahru',
      lat: 1.4927,
      lng: 103.7414,
      points: 10,
      radius: 120,
    ),
    Fair(
      name: 'Career Expo 2026',
      venue: 'UTM Skudai',
      lat: 1.5589,
      lng: 103.6386,
      points: 15,
      radius: 6000,
    ),
    Fair(
      name: 'Job Fair Southern',
      venue: 'Aeon Tebrau',
      lat: 1.5535,
      lng: 103.7902,
      points: 20,
      radius: 120,
    ),
  ];

  double? currentLat;
  double? currentLng;
  String currentAddress = 'Fetching address...';
  Fair? nearestFair;
  double nearestDistance = 0;
  bool isAtFair = false;
  int totalPoints = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _getLocation(),
      _loadPoints(),
    ]);
  }

  Future<void> _loadPoints() async {
    final points = await ParticipationService.getTotalPoints();
    if (!mounted) return;

    setState(() {
      totalPoints = points;
    });
  }

  Fair _findNearestFair(double lat, double lng) {
    Fair nearest = fairs.first;
    double minDistance = locationService.calculateDistance(
      lat,
      lng,
      nearest.lat,
      nearest.lng,
    );

    for (final fair in fairs.skip(1)) {
      final d = locationService.calculateDistance(lat, lng, fair.lat, fair.lng);
      if (d < minDistance) {
        minDistance = d;
        nearest = fair;
      }
    }

    return nearest;
  }

  Future<void> _getLocation() async {
    setState(() {
      isLoading = true;
    });

    try {
      final result = await locationService.getCurrentLocation();
      final fair = _findNearestFair(result.latitude, result.longitude);

      final distance = locationService.calculateDistance(
        result.latitude,
        result.longitude,
        fair.lat,
        fair.lng,
      );

      if (!mounted) return;

      setState(() {
        currentLat = result.latitude;
        currentLng = result.longitude;
        currentAddress = result.address;
        nearestFair = fair;
        nearestDistance = distance;
        isAtFair = distance <= fair.radius;
        isLoading = false;
      });

      mapController.move(
        LatLng(result.latitude, result.longitude),
        14,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location error: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> joinFair() async {
    if (nearestFair == null) return;

    if (!isAtFair) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('You are not within the fair area!'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    await ParticipationService.addParticipation(nearestFair!);
    await _loadPoints();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Successfully joined ${nearestFair!.name}! +${nearestFair!.points} pts',
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userLocation = (currentLat != null && currentLng != null)
        ? LatLng(currentLat!, currentLng!)
        : const LatLng(1.5533, 103.6328);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Fair Participation',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
        backgroundColor: Colors.white.withValues(alpha: 0.8),
        elevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.history, color: Colors.blue),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const HistoryScreen(),
                  ),
                ).then((_) => _loadPoints());
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(Icons.my_location, color: Colors.blue),
              onPressed: _getLocation,
            ),
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                FlutterMap(
                  mapController: mapController,
                  options: MapOptions(
                    initialCenter: userLocation,
                    initialZoom: 12,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.fair_app',
                    ),
                    CircleLayer(
                      circles: fairs
                          .map(
                            (fair) => CircleMarker<Object>(
                              point: LatLng(fair.lat, fair.lng),
                              radius: fair.radius,
                              useRadiusInMeter: true,
                              borderStrokeWidth: 2,
                              color: Colors.blue.withValues(alpha: 0.15),
                              borderColor: Colors.blue,
                            ),
                          )
                          .toList(),
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: userLocation,
                          width: 60,
                          height: 60,
                          child: const Icon(
                            Icons.person_pin_circle,
                            size: 45,
                            color: Colors.redAccent,
                          ),
                        ),
                        ...fairs.map(
                          (fair) => Marker(
                            point: LatLng(fair.lat, fair.lng),
                            width: 60,
                            height: 60,
                            child: const Icon(
                              Icons.location_on,
                              size: 45,
                              color: Colors.blue,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildInfoCard(
                              title: 'Status',
                              value: isAtFair ? 'AT FAIR' : 'NOT AT FAIR',
                              valueColor: isAtFair ? Colors.green : Colors.orange,
                              icon: isAtFair ? Icons.check_circle : Icons.error_outline,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildInfoCard(
                              title: 'Total Points',
                              value: '$totalPoints PTS',
                              valueColor: Colors.blue.shade800,
                              icon: Icons.stars,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(Icons.map, color: Colors.blue),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Current Address',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          currentAddress,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Divider(height: 1),
                              ),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          nearestFair?.name ?? 'Searching...',
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.place, size: 14, color: Colors.grey),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                nearestFair?.venue ?? '-',
                                                style: const TextStyle(
                                                  color: Colors.grey,
                                                  fontSize: 13,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${nearestDistance.toStringAsFixed(0)}m',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue,
                                        ),
                                      ),
                                      const Text(
                                        'away',
                                        style: TextStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: _getLocation,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text(
                                    'REFRESH LOCATION',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 54,
                                child: ElevatedButton(
                                  onPressed: joinFair,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.blue.shade600,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                  child: const Text(
                                    'JOIN FAIR NOW',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required String value,
    required Color valueColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: valueColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}