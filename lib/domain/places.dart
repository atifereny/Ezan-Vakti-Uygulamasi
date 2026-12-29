import '../core/constants/app_constants.dart';
import '../core/utils/location_utils.dart';
import 'models/prayer_times.dart';

/// Kayıtlı yer (en çok [maxPlaces]). Düzenlenince yeni id alır, böylece vakit önbelleği karışmaz.
class Place {
  static const maxPlaces = 3;

  final String id;
  final String city;
  final String district;
  final double lat;
  final double lng;

  const Place({
    required this.id,
    required this.city,
    required this.district,
    required this.lat,
    required this.lng,
  });

  String get label => district.isNotEmpty ? district : (city.isNotEmpty ? city : 'Konumum');

  double kmTo(double la, double ln) =>
      LocationUtils.calculateDistanceKm(lat1: lat, lon1: lng, lat2: la, lon2: ln);

  Map<String, dynamic> toJson() =>
      {'id': id, 'city': city, 'district': district, 'lat': lat, 'lng': lng};

  factory Place.fromJson(Map<String, dynamic> j) => Place(
        id: j['id'] as String,
        city: j['city'] as String,
        district: j['district'] as String,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
      );
}

/// GPS konumuna en yakın kayıtlı yer; eşik (50 km) içinde yoksa null.
Place? nearestPlace(List<Place> places, double lat, double lng) {
  Place? best;
  var bestKm = AppConstants.locationChangeThresholdKm;
  for (final p in places) {
    final km = p.kmTo(lat, lng);
    if (km < bestKm) {
      best = p;
      bestKm = km;
    }
  }
  return best;
}

/// Cuma günü güneşten öğle ezanına kadar "11:45" biçiminde sela saati; diğer zamanlarda null.
String? cumaSelaTime(DateTime now, PrayerTimes p, int selaMinutes) {
  if (now.weekday != DateTime.friday) return null;
  int min(String t) => int.parse(t.split(':')[0]) * 60 + int.parse(t.split(':')[1]);
  final n = now.hour * 60 + now.minute;
  if (n < min(p.sunrise) || n >= min(p.dhuhr)) return null;
  final m = min(p.dhuhr) - selaMinutes;
  return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}
