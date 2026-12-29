import 'package:application/domain/models/prayer_times.dart';
import 'package:application/domain/places.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const t = PrayerTimes(day: 1, fajr: '06:00', sunrise: '07:30', dhuhr: '12:30',
      asr: '15:00', maghrib: '17:30', isha: '19:00');

  test('sela yalnız Cuma güneşten öğleye kadar', () {
    DateTime fri(int h, int m) => DateTime(2027, 1, 1, h, m); // Cuma
    expect(cumaSelaTime(fri(7, 29), t, 45), isNull);
    expect(cumaSelaTime(fri(7, 30), t, 45), '11:45');
    expect(cumaSelaTime(fri(12, 29), t, 45), '11:45');
    expect(cumaSelaTime(fri(12, 30), t, 45), isNull);
    expect(cumaSelaTime(DateTime(2027, 1, 2, 10), t, 45), isNull);
  });

  test('en yakın kayıtlı yer, 50 km dışında null', () {
    const places = [
      Place(id: 'ist', city: 'İstanbul', district: 'Kadıköy', lat: 40.99, lng: 29.03),
      Place(id: 'ank', city: 'Ankara', district: 'Çankaya', lat: 39.92, lng: 32.85),
    ];
    expect(nearestPlace(places, 39.95, 32.80)?.id, 'ank');
    expect(nearestPlace(places, 38.42, 27.14), isNull);
  });
}
