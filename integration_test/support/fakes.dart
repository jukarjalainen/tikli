// Stand-ins for the services that reach the device or the network, so the
// end-to-end tests give the same result on every machine.

import 'package:latlong2/latlong.dart';
import 'package:tikli/core/services/location_permission_service.dart';
import 'package:tikli/core/services/location_service.dart';
import 'package:tikli/core/services/reverse_geocoding_service.dart';

/// Where the fake GPS says the user is.
const home = LatLng(60.17, 24.94);

/// The place name of [home] and of everywhere within [homeRadiusMeters] of it.
const homeName = 'Koti';

/// The place name of everywhere else.
const elsewhereName = 'Muualla';

const homeRadiusMeters = 50.0;

/// A GPS that always finds the user at [home].
class FakeLocationService implements LocationService {
  LatLng? _last;

  @override
  LatLng? get lastLocation => _last;

  @override
  Future<LatLng?> getCurrentLocation() async => _last = home;
}

/// Names [home] [homeName] and every other place [elsewhereName], so moving
/// the form map shows up as a new place name.
class FakeReverseGeocodingService implements ReverseGeocodingService {
  static const _distance = Distance();

  @override
  Future<String?> lookupDescription(LatLng position) async =>
      _distance(home, position) <= homeRadiusMeters ? homeName : elsewhereName;

  @override
  void dispose() {}
}

/// Never asks for the location permission.
class NoopLocationPermissionService implements LocationPermissionService {
  @override
  Future<void> ensurePermission() async {}
}
