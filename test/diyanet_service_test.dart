import 'dart:io';

import 'package:application/data/services/diyanet_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Diyanet sayfası: aylık ve yıllık tablo okunur', () {
    final html = File('test/fixtures/diyanet_sample.html').readAsStringSync();
    final days = DiyanetService.parse(html);

    final d = days[DateTime(2026, 12, 15)]!;
    expect(
      [d.fajr, d.sunrise, d.dhuhr, d.asr, d.maghrib, d.isha],
      ['06:42', '08:15', '13:04', '15:23', '17:43', '19:10'],
    );
    // Ş / entity ile yazılmış ay adı (ŞUBAT vb.) ve yıllık tablonun son günü
    expect(days.containsKey(DateTime(2026, 12, 31)), isTrue);
    expect(days.containsKey(DateTime(2027, 1, 14)), isTrue);
  });

  test('Türkçe ad katlama', () {
    expect(DiyanetService.fold('İstanbul'), 'ISTANBUL');
    expect(DiyanetService.fold('Şanlıurfa Province'), 'SANLIURFA');
    expect(DiyanetService.fold('ığüşöç'), 'IGUSOC');
  });

  test('il/ilçe adından ilçe kimliği; ilçe yoksa merkez, il yoksa null', () async {
    final merkez = await DiyanetService.resolveIlceId('İstanbul', 'İstanbul');
    expect(merkez, 9541);
    expect(await DiyanetService.resolveIlceId('İstanbul', 'Kartal'), isNot(merkez));
    // Diyanet listesinde Kadıköy yok; merkez (İSTANBUL) vakitleri geçerli
    expect(await DiyanetService.resolveIlceId('İstanbul', 'Kadıköy'), merkez);
    expect(await DiyanetService.resolveIlceId('Istanbul', 'Bilinmeyen'), merkez);
    expect(await DiyanetService.resolveIlceId('Paris', 'Paris'), isNull);
  });

  test('Türkiye sınır kutusu', () {
    expect(DiyanetService.inTurkey(41.01, 28.97), isTrue); // İstanbul
    expect(DiyanetService.inTurkey(37.0, 35.3), isTrue); // Adana
    expect(DiyanetService.inTurkey(48.85, 2.35), isFalse); // Paris
    expect(DiyanetService.inTurkey(21.42, 39.83), isFalse); // Mekke
  });
}
