import 'dart:convert';

import 'package:application/data/services/prayer_times_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Konum Türkiye dışı (Paris): Diyanet denenmez, kaynak Aladhan ('').
const _lat = 48.85, _lng = 2.35;

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Future<void> _seed(List<DateTime> days) async {
  SharedPreferences.setMockInitialValues({
    'prayer_cache_v2': jsonEncode({
      'src': '',
      'lat': _lat,
      'lng': _lng,
      'days': {
        for (final d in days) _key(d): ['04:00', '06:00', '12:00', '15:00', '18:00', '20:00'],
      },
    }),
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final n = DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  test('önbellekte 14+ gün varsa internetsiz bugün, yarın ve 31 gün gelir (ay geçişi dahil)', () async {
    await _seed([for (var i = 0; i < 40; i++) today.add(Duration(days: i))]);
    final s = PrayerTimesService();
    final t = await s.getTodayPrayerTimes(_lat, _lng);
    expect(t?.fajr, '04:00');
    expect(t?.estimated, isFalse);
    final tomorrow = await s.getTomorrowPrayerTimes(_lat, _lng);
    expect(tomorrow?.date, today.add(const Duration(days: 1)));
    expect((await s.getUpcomingDays(_lat, _lng)).length, 31);
  });

  test('bugün yok ve internet yok: geçen yılın aynı gününden tahmin', () async {
    await _seed([DateTime(today.year - 1, today.month, today.day)]);
    final t = await PrayerTimesService().getTodayPrayerTimes(_lat, _lng);
    expect(t?.estimated, isTrue);
    expect(t?.date, today);
    expect(t?.fajr, '04:00');
  });

  test('hiç veri yok ve internet yok: null', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await PrayerTimesService().getTodayPrayerTimes(_lat, _lng), isNull);
  });
}
