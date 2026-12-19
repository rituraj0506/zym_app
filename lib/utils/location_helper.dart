import 'package:geolocator/geolocator.dart';

/// One location reading for self check-in.
class LocationFix {
  final double lat;
  final double lng;
  final double accuracy;
  final bool isMocked;

  const LocationFix({
    required this.lat,
    required this.lng,
    required this.accuracy,
    required this.isMocked,
  });

  Map<String, dynamic> toJson() => {
        "lat": lat,
        "lng": lng,
        "accuracy": accuracy,
        "isMocked": isMocked,
      };
}

/// Why no location could be read. `type` matches what the screens show.
class LocationProblem implements Exception {
  /// service-off | denied | denied-forever | timeout
  final String type;
  final String message;

  const LocationProblem(this.type, this.message);

  @override
  String toString() => message;
}

class LocationHelper {
  /// Asks for permission if needed, then reads the current location.
  /// If no fresh reading comes within [timeout], a last known reading up to
  /// 2 minutes old is used. Throws [LocationProblem].
  static Future<LocationFix> getFix({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationProblem(
        "service-off",
        "Location is off. Please turn on location (GPS) and try again.",
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationProblem(
        "denied-forever",
        "Location permission is blocked. Please allow it in Settings.",
      );
    }
    if (permission == LocationPermission.denied) {
      throw const LocationProblem(
        "denied",
        "Location permission is needed to check in at the gym.",
      );
    }

    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        ),
      );
      return _toFix(p);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null &&
          DateTime.now().difference(last.timestamp).inMinutes < 2) {
        return _toFix(last);
      }
      throw const LocationProblem(
        "timeout",
        "Couldn't get your location. Move near a door or window and try again.",
      );
    }
  }

  static Future<void> openSettings() async {
    await Geolocator.openAppSettings();
  }

  static Future<void> openLocationSettings() async {
    await Geolocator.openLocationSettings();
  }

  static LocationFix _toFix(Position p) => LocationFix(
        lat: p.latitude,
        lng: p.longitude,
        accuracy: p.accuracy,
        isMocked: p.isMocked,
      );
}
