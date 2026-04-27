import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

/// Service to handle GPS location permissions and live tracking.
class LocationService {
  StreamSubscription<Position>? _positionStream;

  /// Request location permissions. Returns true if granted.
  Future<bool> requestPermissions() async {
    // Check if location services are enabled
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    // Request permission
    var status = await Permission.locationWhenInUse.status;
    if (status.isDenied) {
      status = await Permission.locationWhenInUse.request();
    }

    return status.isGranted;
  }

  /// Get the current position once.
  Future<Position?> getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5, // meters
        ),
      );
    } catch (e) {
      return null;
    }
  }

  /// Start listening to position updates with a callback.
  void startTracking(void Function(Position) onPosition) {
    _positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen(onPosition);
  }

  /// Stop listening to position updates.
  void stopTracking() {
    _positionStream?.cancel();
    _positionStream = null;
  }

  /// Check if currently tracking.
  bool get isTracking => _positionStream != null;
}
