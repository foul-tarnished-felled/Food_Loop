import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';

/// Main screen for the NGO van driver.
/// Requests GPS permissions, tracks location, and sends
/// coordinates to the backend every 10 seconds.
class TrackerScreen extends StatefulWidget {
  const TrackerScreen({super.key});

  @override
  State<TrackerScreen> createState() => _TrackerScreenState();
}

class _TrackerScreenState extends State<TrackerScreen> {
  final LocationService _locationService = LocationService();

  // Hardcoded demo NGO ID (from seed data)
  final String _ngoId = 'b2c3d4e5-0001-4000-8000-000000000001';

  // State
  bool _isTracking = false;
  bool _permissionGranted = false;
  bool _apiConnected = false;
  double? _lat;
  double? _lng;
  int _pingCount = 0;
  String _statusMessage = 'Idle — tap Start to begin tracking';
  DateTime? _lastPingTime;
  Timer? _sendTimer;

  @override
  void initState() {
    super.initState();
    _checkPermissionsAndApi();
  }

  Future<void> _checkPermissionsAndApi() async {
    final hasPermission = await _locationService.requestPermissions();
    final apiOk = await ApiService.checkHealth();

    setState(() {
      _permissionGranted = hasPermission;
      _apiConnected = apiOk;
      if (!hasPermission) {
        _statusMessage = '⚠️ Location permission denied';
      } else if (!apiOk) {
        _statusMessage = '⚠️ Backend API unreachable';
      } else {
        _statusMessage = '✅ Ready — tap Start to begin';
      }
    });
  }

  void _startTracking() {
    if (!_permissionGranted) return;

    _locationService.startTracking((Position pos) {
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    });

    // Send location to backend every 10 seconds
    _sendTimer = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (_lat != null && _lng != null) {
        try {
          await ApiService.updateLocation(
            ngoId: _ngoId,
            lat: _lat!,
            lng: _lng!,
          );
          setState(() {
            _pingCount++;
            _lastPingTime = DateTime.now();
            _statusMessage =
                '📡 Ping #$_pingCount sent ($_lat, $_lng)';
          });
        } catch (e) {
          setState(() {
            _statusMessage = '❌ Send failed: $e';
          });
        }
      }
    });

    setState(() {
      _isTracking = true;
      _statusMessage = '🔄 Tracking started — sending every 10s';
    });
  }

  void _stopTracking() {
    _locationService.stopTracking();
    _sendTimer?.cancel();
    _sendTimer = null;
    setState(() {
      _isTracking = false;
      _statusMessage = '⏸️ Tracking paused';
    });
  }

  @override
  void dispose() {
    _locationService.stopTracking();
    _sendTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('🍲 ', style: TextStyle(fontSize: 24)),
            Text(
              'FoodLoop NGO',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: _apiConnected
                  ? const Color(0xFF10B981).withValues(alpha: 0.15)
                  : const Color(0xFFEF4444).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _apiConnected
                    ? const Color(0xFF10B981).withValues(alpha: 0.3)
                    : const Color(0xFFEF4444).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _apiConnected
                        ? const Color(0xFF10B981)
                        : const Color(0xFFEF4444),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _apiConnected ? 'API' : 'Offline',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _apiConnected
                        ? const Color(0xFF34D399)
                        : const Color(0xFFFCA5A5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Card
              _buildStatusCard(theme),
              const SizedBox(height: 20),

              // Coordinates Card
              _buildCoordinatesCard(theme),
              const SizedBox(height: 20),

              // Stats Row
              _buildStatsRow(theme),

              const Spacer(),

              // Start/Stop Button
              _buildTrackingButton(theme),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isTracking
                        ? const Color(0xFF10B981)
                        : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _isTracking ? 'TRACKING ACTIVE' : 'TRACKING IDLE',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.5,
                    color: _isTracking
                        ? const Color(0xFF34D399)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _statusMessage,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF94A3B8),
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoordinatesCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📍 Current Position',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildCoordItem(
                    'LAT',
                    _lat?.toStringAsFixed(6) ?? '—',
                    theme,
                  ),
                ),
                Container(
                  width: 1,
                  height: 40,
                  color: const Color(0xFF334155),
                ),
                Expanded(
                  child: _buildCoordItem(
                    'LNG',
                    _lng?.toStringAsFixed(6) ?? '—',
                    theme,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoordItem(String label, String value, ThemeData theme) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            fontFamily: 'monospace',
            color: Color(0xFFF1F5F9),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _buildStatTile(
            '📡',
            '$_pingCount',
            'Pings Sent',
            theme,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatTile(
            '⏱️',
            _lastPingTime != null
                ? '${DateTime.now().difference(_lastPingTime!).inSeconds}s ago'
                : '—',
            'Last Ping',
            theme,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatTile(
            '🚐',
            _ngoId.substring(0, 8),
            'Van ID',
            theme,
          ),
        ),
      ],
    );
  }

  Widget _buildStatTile(
    String emoji,
    String value,
    String label,
    ThemeData theme,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Color(0xFFF1F5F9),
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackingButton(ThemeData theme) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: _permissionGranted
            ? (_isTracking ? _stopTracking : _startTracking)
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: _isTracking
              ? const Color(0xFFEF4444)
              : const Color(0xFF10B981),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _isTracking ? Icons.stop_rounded : Icons.play_arrow_rounded,
              size: 28,
            ),
            const SizedBox(width: 8),
            Text(
              _isTracking ? 'Stop Tracking' : 'Start Tracking',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
