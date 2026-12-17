import 'dart:convert';
import 'dart:io';

import 'package:application/domain/hicri.dart';
import 'package:application/domain/models/dini_gun.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final json = jsonDecode(File('assets/data/dini_gunler.json').readAsStringSync()) as Map<String, dynamic>;
  final t = HicriTakvim.fromDiniGunler([
    for (final d in json['days'] as List<dynamic>) DiniGun.fromJson(d as Map<String, dynamic>),
  ]);

  test('Diyanet ay başlangıçlarıyla uyumlu (paketin 1 gün saptığı günler dahil)', () {
    expect(t.of(DateTime(2026, 12, 15)).toString(), '6 Recep 1448');
    expect(t.of(DateTime(2026, 2, 19)).toString(), '1 Ramazan 1447'); // paket 2 Ramazan diyordu
    expect(t.of(DateTime(2026, 3, 16)).toString(), '26 Ramazan 1447'); // Kadir Gecesi
    expect(t.of(DateTime(2026, 3, 20)).toString(), '1 Şevval 1447'); // Ramazan Bayramı
    expect(t.of(DateTime(2026, 6, 16)).toString(), '1 Muharrem 1448'); // Hicri yılbaşı
  });

  test('tablo dışında pakete düşer, çökmez', () {
    final h = t.of(DateTime(2031, 1, 1));
    expect(h.gun, inInclusiveRange(1, 30));
    expect(h.ay, inInclusiveRange(1, 12));
  });
}
