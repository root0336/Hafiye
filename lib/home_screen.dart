import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final MapController _mapController = MapController();
  final SupabaseClient _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _events = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _selectedCategory = 'ALL';
  Map<String, dynamic>? _selectedEvent;
  LatLng _currentCenter = const LatLng(39.9334, 32.8597);

  final List<String> _categories = ['ALL', 'CONFLICT', 'HAZARD', 'DIPLOMACY'];

  @override
  void initState() {
    super.initState();
    _fetchEvents();
  }

  Future<void> _fetchEvents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dynamic response =
          _selectedCategory == 'ALL'
              ? await _supabase.rpc(
                'get_latest_intel_feed',
                params: {'limit_count': 50},
              )
              : await _supabase.rpc(
                'get_intel_by_category',
                params: {
                  'filter_category': _selectedCategory,
                  'limit_count': 50,
                },
              );

      final List<Map<String, dynamic>> fetchedEvents =
          List<Map<String, dynamic>>.from(response as List);

      setState(() {
        _events = fetchedEvents;
        _isLoading = false;
        if (_events.isNotEmpty) {
          final stillExists = _events.any(
            (e) => _selectedEvent != null && e['id'] == _selectedEvent!['id'],
          );
          if (!stillExists) {
            _selectedEvent = _events.first;
          }
        } else {
          _selectedEvent = null;
        }
      });
    } catch (e) {
      debugPrint('Supabase RPC error: $e');
      setState(() {
        _events = [];
        _selectedEvent = null;
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _onEventSelected(Map<String, dynamic> event) {
    if (event['latitude'] == null || event['longitude'] == null) return;
    final double lat = (event['latitude'] as num).toDouble();
    final double lon = (event['longitude'] as num).toDouble();
    final targetLocation = LatLng(lat, lon);

    setState(() {
      _selectedEvent = event;
      _currentCenter = targetLocation;
    });

    _mapController.move(targetLocation, 7.5);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF07090E),
      body: SafeArea(
        child: Stack(
          children: [
            // 1. FULLY GESTURE-ENABLED TACTICAL MAP
            Positioned.fill(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _currentCenter,
                  initialZoom: 4.0,
                  minZoom: 2.0,
                  backgroundColor: const Color(0xFF07090E),
                  onPositionChanged: (position, hasGesture) {
                    if (position.center != null) {
                      setState(() => _currentCenter = position.center!);
                    }
                  },
                ),
                children: [
                  // Filtered Map Tiles Only
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix(<double>[
                      -1.0,
                      0,
                      0,
                      0,
                      255,
                      0,
                      -1.0,
                      0,
                      0,
                      230,
                      0,
                      0,
                      -1.0,
                      0,
                      20,
                      0,
                      0,
                      0,
                      1,
                      0,
                    ]),
                    child: TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.hafiye',
                    ),
                  ),
                  // Unfiltered Markers (Pure Hafiye Yellow, uniform border)
                  MarkerLayer(
                    markers:
                        _events
                            .where(
                              (e) =>
                                  e['latitude'] != null &&
                                  e['longitude'] != null,
                            )
                            .map((event) {
                              final double lat =
                                  (event['latitude'] as num).toDouble();
                              final double lon =
                                  (event['longitude'] as num).toDouble();
                              final bool isSelected =
                                  _selectedEvent != null &&
                                  _selectedEvent!['id'] == event['id'];

                              const Color alertColor = Color(0xFFFFD600);

                              return Marker(
                                point: LatLng(lat, lon),
                                width: isSelected ? 44 : 30,
                                height: isSelected ? 44 : 30,
                                child: GestureDetector(
                                  onTap: () => _onEventSelected(event),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: alertColor.withOpacity(0.25),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: alertColor,
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: Container(
                                        width: isSelected ? 10 : 6,
                                        height: isSelected ? 10 : 6,
                                        decoration: const BoxDecoration(
                                          color: alertColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            })
                            .toList(),
                  ),
                ],
              ),
            ),

            // 2. TOP TACTICAL HEADER
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                color: const Color(0xFF07090E),
                padding: EdgeInsets.only(
                  top: 4,
                  left: 10,
                  right: 10,
                  bottom: 6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xFF00E676),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        const Text(
                          'LIVE',
                          style: TextStyle(
                            color: Color(0xFF00E676),
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'HAFIYE',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Color(0xFFFFD600),
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SYS.LOC_01 // ${_currentCenter.latitude.toStringAsFixed(4)}° N, ${_currentCenter.longitude.toStringAsFixed(4)}° E',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 9,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '■ SAT-GRID 04-X',
                          style: TextStyle(
                            color: Color(0xFFFFD600),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'RANGE: 12,400 KM',
                          style: TextStyle(color: Colors.white60, fontSize: 9),
                        ),
                        Text(
                          'SIGINT: SYNCED',
                          style: TextStyle(
                            color: Color(0xFF00E676),
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Divider(height: 1, color: Color(0xFF1F2937)),
                    const SizedBox(height: 6),

                    // Category Selection Pills
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children:
                            _categories.map((cat) {
                              final isSelected = cat == _selectedCategory;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _selectedCategory = cat);
                                  _fetchEvents();
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isSelected
                                            ? const Color(0xFFFFD600)
                                            : const Color(0xFF161B22),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color:
                                          isSelected
                                              ? const Color(0xFFFFD600)
                                              : const Color(0xFF30363D),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color:
                                              isSelected
                                                  ? Colors.black
                                                  : Colors.white,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        cat,
                                        style: TextStyle(
                                          color:
                                              isSelected
                                                  ? Colors.black
                                                  : Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 3. MAP CONTROLS (RIGHT)
            Positioned(
              right: 12,
              top: 210,
              child: Column(
                children: [
                  _buildMapButton(
                    Icons.add,
                    () => _mapController.move(
                      _currentCenter,
                      _mapController.camera.zoom + 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  _buildMapButton(
                    Icons.remove,
                    () => _mapController.move(
                      _currentCenter,
                      _mapController.camera.zoom - 1,
                    ),
                  ),
                ],
              ),
            ),

            // 4. FULLY SCROLLABLE BOTTOM REAL-WORLD INTEL FEED SHEET
            Positioned.fill(
              child: IgnorePointer(
                ignoring: false,
                child: DraggableScrollableSheet(
                  initialChildSize: 0.35,
                  minChildSize: 0.2,
                  maxChildSize: 0.85,
                  builder: (
                    BuildContext context,
                    ScrollController scrollController,
                  ) {
                    return Container(
                      decoration: const BoxDecoration(
                        color: Color(0xFF0D1117),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(14),
                        ),
                        border: Border(
                          top: BorderSide(color: Color(0xFF30363D)),
                        ),
                      ),
                      child: Column(
                        children: [
                          // Pull Handle & Header Title
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: const BoxDecoration(
                              color: Color(0xFF161B22),
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(14),
                              ),
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 32,
                                  height: 3,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      '■ LIVE GEOPOLITICAL INTEL FEED',
                                      style: TextStyle(
                                        color: Color(0xFFFFD600),
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                    Text(
                                      'TOTAL: ${_events.length}',
                                      style: const TextStyle(
                                        color: Colors.white38,
                                        fontSize: 10,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Scrollable List of Clickable Real-World Event Cards
                          Expanded(
                            child:
                                _isLoading
                                    ? const Center(
                                      child: CircularProgressIndicator(
                                        color: Color(0xFFFFD600),
                                      ),
                                    )
                                    : _errorMessage != null
                                    ? ListView(
                                      controller: scrollController,
                                      padding: const EdgeInsets.all(16),
                                      children: [
                                        Text(
                                          'FEED ERROR: $_errorMessage',
                                          style: const TextStyle(
                                            color: Color(0xFFFF5252),
                                            fontSize: 11,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    )
                                    : _events.isEmpty
                                    ? ListView(
                                      controller: scrollController,
                                      children: const [
                                        SizedBox(height: 60),
                                        Center(
                                          child: Text(
                                            'NO LIVE INTEL RECORDED',
                                            style: TextStyle(
                                              color: Colors.white54,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                    : ListView.builder(
                                      controller: scrollController,
                                      padding: const EdgeInsets.all(10),
                                      itemCount: _events.length,
                                      itemBuilder: (context, index) {
                                        final event = _events[index];
                                        final bool isSelected =
                                            _selectedEvent != null &&
                                            _selectedEvent!['id'] ==
                                                event['id'];
                                        const Color alertColor = Color(
                                          0xFFFFD600,
                                        );

                                        final DateTime eventTime =
                                            DateTime.tryParse(
                                              event['event_time'] ?? '',
                                            ) ??
                                            DateTime.now();
                                        final formattedTime = DateFormat(
                                          'HH:mm:ss',
                                        ).format(eventTime);

                                        return GestureDetector(
                                          onTap: () => _onEventSelected(event),
                                          child: Container(
                                            margin: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            padding: const EdgeInsets.all(12),
                                            decoration: BoxDecoration(
                                              color:
                                                  isSelected
                                                      ? const Color(0xFF1A2332)
                                                      : const Color(0xFF161B22),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color:
                                                    isSelected
                                                        ? alertColor
                                                        : const Color(
                                                          0xFF30363D,
                                                        ),
                                                width: isSelected ? 1.5 : 1,
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Text(
                                                      '[$formattedTime UTC] // ${event['category'] ?? 'INTEL'}',
                                                      style: const TextStyle(
                                                        color: alertColor,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontFamily: 'monospace',
                                                      ),
                                                    ),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: alertColor
                                                            .withOpacity(0.2),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              4,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        'LVL ${event['severity'] ?? 3}',
                                                        style: const TextStyle(
                                                          color: alertColor,
                                                          fontSize: 9,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 6),
                                                Text(
                                                  event['title'] ??
                                                      'Unknown Intel Target',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  event['description'] ?? '',
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white60,
                                                    fontSize: 10,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                Row(
                                                  children: [
                                                    const Icon(
                                                      Icons.location_on,
                                                      size: 12,
                                                      color: Color(0xFFFFD600),
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      event['latitude'] != null
                                                          ? '${(event['latitude'] as num).toStringAsFixed(4)}° N, ${(event['longitude'] as num).toStringAsFixed(4)}° E'
                                                          : 'LOC: N/A',
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFFFFD600,
                                                        ),
                                                        fontSize: 9,
                                                        fontFamily: 'monospace',
                                                      ),
                                                    ),
                                                    const Spacer(),
                                                    Text(
                                                      'SRC: ${event['source'] ?? 'FEED'}',
                                                      style: const TextStyle(
                                                        color: Colors.white38,
                                                        fontSize: 9,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapButton(IconData icon, VoidCallback onPressed) {
    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        border: Border.all(color: const Color(0xFF30363D)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: Icon(icon, color: const Color(0xFFFFD600), size: 16),
          ),
        ),
      ),
    );
  }
}
