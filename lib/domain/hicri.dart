import 'package:hijri/hijri_calendar.dart';

import 'models/dini_gun.dart';

class HicriTarih {
  final int gun;
  final int ay; // 1..12
  final int yil;
  const HicriTarih(this.gun, this.ay, this.yil);

  String get ayAdi => HicriTakvim.aylar[ay - 1];

  @override
  String toString() => '$gun $ayAdi $yil';
}

/// Hicri tarih hesabı. Diyanet'in dini gün tablosundaki ay başlangıçları (assets/data/dini_gunler.json)
/// esas alınır; tablo kapsamı dışında `hijri` paketine düşülür. Paket, Diyanet'ten bazı günlerde
/// 1 gün sapıyor (ör. 19 Şubat 2026'yı 1 Ramazan yerine 2 Ramazan gösteriyordu).
class HicriTakvim {
  static const aylar = [
    'Muharrem', 'Safer', 'Rebiülevvel', 'Rebiülahir', 'Cemaziyelevvel', 'Cemaziyelahir',
    'Recep', 'Şaban', 'Ramazan', 'Şevval', 'Zilkade', 'Zilhicce',
  ];

  // Tablodaki kısaltmalar → ay numarası
  static const _kisaltma = {
    'Muharrem': 1, 'Safer': 2, 'R.Evvel': 3, 'R.Ahir': 4, 'C.Evvel': 5, 'C.Ahir': 6,
    'Receb': 7, 'Şaban': 8, 'Ramazan': 9, 'Şevval': 10, 'Zilkade': 11, 'Zilhicce': 12,
  };

  final List<({DateTime start, int ay})> _starts;

  HicriTakvim._(this._starts);

  /// Dini gün listesinden ay başlangıçlarını çıkarır ("1 Receb", "1-2-3 Şevval").
  factory HicriTakvim.fromDiniGunler(List<DiniGun> days) {
    final byDate = <DateTime, int>{};
    for (final g in days) {
      final m = RegExp(r'^1(?:-\d+)* (\S+)$').firstMatch(g.hijri.trim());
      final ay = m == null ? null : _kisaltma[m.group(1)];
      if (ay != null) byDate[DateTime(g.date.year, g.date.month, g.date.day)] = ay;
    }
    final starts = [for (final e in byDate.entries) (start: e.key, ay: e.value)]
      ..sort((a, b) => a.start.compareTo(b.start));
    return HicriTakvim._(starts);
  }

  HicriTarih of(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    for (var i = _starts.length - 1; i >= 0; i--) {
      final s = _starts[i];
      if (s.start.isAfter(d)) continue;
      // Sonraki ay başlangıcı biliniyorsa bu ayın içindeyiz
      if (i + 1 < _starts.length) {
        final gun = d.difference(s.start).inDays + 1;
        // Mid-ay tarih, yıl için güvenli (yıl dönümünde paket sapmasından etkilenmez)
        final yil = HijriCalendar.fromDate(s.start.add(const Duration(days: 14))).hYear;
        return HicriTarih(gun, s.ay, yil);
      }
      break;
    }
    final h = HijriCalendar.fromDate(d);
    return HicriTarih(h.hDay, h.hMonth, h.hYear);
  }
}
