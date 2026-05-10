import 'package:geolocator/geolocator.dart';
import 'package:simplicity_mobile/models/signup_data.dart';

import 'api_service.dart';

enum LocationSyncStatus {
  updated,
  alreadyAvailable,
  denied,
  deniedForever,
  serviceDisabled,
  unavailable,
}

class LocationPermissionService {
  static Future<LocationSyncStatus> ensureUserLocationSaved() async {
    final SignupData? profile = await ApiService.fetchUserProfile(
      forceRefresh: true,
    );
    if (profile == null) return LocationSyncStatus.unavailable;

    final hasCoordinates =
        profile.latitude != null && profile.longitude != null;
    if (hasCoordinates) {
      return LocationSyncStatus.alreadyAvailable;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationSyncStatus.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      return LocationSyncStatus.denied;
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationSyncStatus.deniedForever;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    await ApiService.updateUserProfile(
      profile: profile,
      latitude: position.latitude,
      longitude: position.longitude,
    );

    return LocationSyncStatus.updated;
  }

  static Future<void> openAppSettings() {
    return Geolocator.openAppSettings();
  }

  static Future<void> openLocationSettings() {
    return Geolocator.openLocationSettings();
  }
}
