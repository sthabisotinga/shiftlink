import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';

import '../data/models.dart';

enum LocationMode {
  device('Device GPS', 'Uses this phone\'s GPS. Clock-ins away from the site are flagged for review.'),
  demoAtSite('Sample: at the site', 'Simulates a GPS fix about 30 m inside the site geofence.'),
  demoAway('Sample: away from site', 'Simulates a GPS fix about 1.4 km from the site to show the exception flow.');

  const LocationMode(this.label, this.description);
  final String label;
  final String description;
}

class LocationFailure implements Exception {
  const LocationFailure(this.message, {this.openSettings = false, this.openLocationServices = false});
  final String message;
  final bool openSettings;
  final bool openLocationServices;
  @override
  String toString() => message;
}

/// The result of checking the officer's position against a site geofence.
class GeofenceCheck {
  const GeofenceCheck({required this.site, required this.fix, required this.distanceM, required this.bearingDeg});

  final Site site;
  final GeoFix fix;
  final double distanceM;
  final double bearingDeg;

  /// Inside when the fix, allowing for its own accuracy (capped at 50 m), falls
  /// within the site radius.
  bool get within => distanceM - math.min(fix.accuracyM, 50) <= site.radiusM;

  ClockEvent toEvent(ClockType type, DateTime at, {String? exceptionReason, FaceScan? faceScan}) => ClockEvent(
        type: type,
        at: at,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracyM: fix.accuracyM,
        distanceM: distanceM,
        withinGeofence: within,
        simulated: fix.simulated,
        exceptionReason: exceptionReason,
        faceScan: faceScan,
      );
}

abstract final class Geo {
  static const _earthRadiusM = 6371000.0;
  static double _rad(double d) => d * math.pi / 180;

  static double distanceM(double lat1, double lon1, double lat2, double lon2) {
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) + math.cos(_rad(lat1)) * math.cos(_rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * _earthRadiusM * math.asin(math.sqrt(a));
  }

  /// Initial bearing from point 1 to point 2, in degrees clockwise from north.
  static double bearingDeg(double lat1, double lon1, double lat2, double lon2) {
    final y = math.sin(_rad(lon2 - lon1)) * math.cos(_rad(lat2));
    final x = math.cos(_rad(lat1)) * math.sin(_rad(lat2)) - math.sin(_rad(lat1)) * math.cos(_rad(lat2)) * math.cos(_rad(lon2 - lon1));
    return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  }

  /// A point [distance] metres from the origin on [bearing] degrees.
  static (double, double) offset(double lat, double lon, double distance, double bearing) {
    final d = distance / _earthRadiusM;
    final b = _rad(bearing);
    final la1 = _rad(lat);
    final lo1 = _rad(lon);
    final la2 = math.asin(math.sin(la1) * math.cos(d) + math.cos(la1) * math.sin(d) * math.cos(b));
    final lo2 = lo1 + math.atan2(math.sin(b) * math.sin(d) * math.cos(la1), math.cos(d) - math.sin(la1) * math.sin(la2));
    return (la2 * 180 / math.pi, lo2 * 180 / math.pi);
  }
}

class LocationService {
  const LocationService();

  Future<GeofenceCheck> check(Site site, LocationMode mode) async {
    final fix = switch (mode) {
      LocationMode.device => await _deviceFix(),
      LocationMode.demoAtSite => await _simulated(site, 31, 48, 9),
      LocationMode.demoAway => await _simulated(site, 1400, 205, 12),
    };
    return GeofenceCheck(
      site: site,
      fix: fix,
      distanceM: Geo.distanceM(site.latitude, site.longitude, fix.latitude, fix.longitude),
      bearingDeg: Geo.bearingDeg(site.latitude, site.longitude, fix.latitude, fix.longitude),
    );
  }

  Future<GeoFix> _simulated(Site site, double distance, double bearing, double accuracy) async {
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    final (lat, lon) = Geo.offset(site.latitude, site.longitude, distance, bearing);
    return GeoFix(latitude: lat, longitude: lon, accuracyM: accuracy, simulated: true);
  }

  Future<GeoFix> _deviceFix() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure('Location services are turned off. Turn them on to verify you are at your site.', openLocationServices: true);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied) {
      throw const LocationFailure('ShiftLink needs your location to confirm you are at your assigned site.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure('Location access is blocked for ShiftLink. Allow it in Settings to clock in.', openSettings: true);
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 20)),
      );
      return GeoFix(latitude: p.latitude, longitude: p.longitude, accuracyM: p.accuracy, simulated: false);
    } on Exception {
      throw const LocationFailure('We could not get a GPS fix. Move to an open area and try again.');
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
