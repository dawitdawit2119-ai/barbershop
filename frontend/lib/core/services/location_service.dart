import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Resolves the user's map position with a sensible Addis Ababa fallback.
class LocationService {
  static const defaultCenter = LatLng(9.0100, 38.7600);

  static Future<LatLng> currentOrDefault() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        return defaultCenter;
      }

      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return defaultCenter;

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      return LatLng(position.latitude, position.longitude);
    } catch (_) {
      return defaultCenter;
    }
  }
}
