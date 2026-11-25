import 'package:geocoding/geocoding.dart';
import 'package:high_five/models/encounter_record.dart';
import 'package:high_five/services/city_geocoder.dart';

// Datos y dobles compartidos por los tests del mapa (E11).

const lima = (lat: -12.0464, lon: -77.0428);
const tokio = (lat: 35.6764, lon: 139.6500);
const cusco = (lat: -13.5320, lon: -71.9675);

/// Geocodificador sin red: responde con una tabla fija y cuenta las consultas.
class FakeGeocoder extends CityGeocoder {
  FakeGeocoder(this.places);

  final Map<String, GeoPoint> places;
  final asked = <String>[];

  @override
  Future<List<Location>> lookup(String address) async {
    asked.add(address);
    final place = places[address];
    return place == null
        ? const []
        : [Location(latitude: place.lat, longitude: place.lon)];
  }
}
