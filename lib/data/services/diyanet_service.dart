import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../../domain/models/prayer_times.dart';

/// Diyanet İşleri Başkanlığı'nın namaz vakitleri sayfasından (namazvakitleri.diyanet.gov.tr)
/// ilçe bazlı resmî vakitleri çeker. Resmî bir JSON API'si olmadığı için sayfadaki
/// "aylık" (bugünden 30 gün) ve "yıllık" tabloları okunur; sayfa yapısı değişirse
/// [fetch] null döner ve uygulama Aladhan'a düşer.
class DiyanetService {
  static const _pageUrl = 'https://namazvakitleri.diyanet.gov.tr/tr-TR';

  // "ŞUBAT" → "SUBAT" gibi katlanmış ad → ay numarası
  static const _months = {
    'OCAK': 1, 'SUBAT': 2, 'MART': 3, 'NISAN': 4, 'MAYIS': 5, 'HAZIRAN': 6,
    'TEMMUZ': 7, 'AGUSTOS': 8, 'EYLUL': 9, 'EKIM': 10, 'KASIM': 11, 'ARALIK': 12,
  };

  static Map<String, Map<String, int>>? _index;

  /// Türkçe harfleri katlayıp büyük harfe çevirir ("İstanbul" → "ISTANBUL").
  static String fold(String s) {
    const from = 'çÇğĞıİöÖşŞüÜâÂîÎûÛ';
    const to = 'CCGGIIOOSSUUAAIIUU';
    final b = StringBuffer();
    for (final r in s.trim().runes) {
      final c = String.fromCharCode(r);
      final i = from.indexOf(c);
      b.write(i >= 0 ? to[i] : c.toUpperCase());
    }
    return b.toString().replaceAll(RegExp(r'\s+(PROVINCE|ILI|IL)$'), '');
  }

  static Future<Map<String, Map<String, int>>> _load() async {
    final cached = _index;
    if (cached != null) return cached;
    final raw = jsonDecode(await rootBundle.loadString('assets/data/ilceler.json'))
        as Map<String, dynamic>;
    return _index = {
      for (final e in raw.entries)
        fold(e.key): {
          for (final i in e.value as List<dynamic>)
            fold((i as List<dynamic>)[0] as String): i[1] as int,
        },
    };
  }

  /// Yaklaşık Türkiye sınır kutusu; Diyanet vakitleri yalnız Türkiye içinde kullanılır.
  static bool inTurkey(double lat, double lng) =>
      lat >= 35.8 && lat <= 42.2 && lng >= 25.6 && lng <= 44.9;

  /// Elle konum seçimi için il → ilçe adları ("KADIKÖY" → "Kadıköy").
  static Future<Map<String, List<String>>> places() async {
    final raw = jsonDecode(await rootBundle.loadString('assets/data/ilceler.json'))
        as Map<String, dynamic>;
    String title(String s) => s.split(' ').map((w) {
          if (w.isEmpty) return w;
          return w[0] + w.substring(1).replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
        }).join(' ');
    return {
      for (final e in raw.entries)
        title(e.key): [for (final i in e.value as List<dynamic>) title((i as List<dynamic>)[0] as String)],
    };
  }

  /// Geocoder'dan gelen il/ilçe adından Diyanet ilçe kimliğini bulur.
  /// İlçe bulunamazsa ilin merkez ilçesi (adı il adıyla aynı) kullanılır; il yoksa null.
  static Future<int?> resolveIlceId(String city, String district) async {
    final il = (await _load())[fold(city)];
    if (il == null) return null;
    return il[fold(district)] ?? il[fold(city)];
  }

  /// İlçenin bugünden itibaren ~30 günlük ve bu yılın tüm vakitleri; tarih (yalnız gün) → vakitler.
  static Future<Map<DateTime, PrayerTimes>?> fetch(int ilceId) async {
    try {
      final r = await http
          .get(Uri.parse('$_pageUrl/$ilceId/x-icin-namaz-vakti'))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) return null;
      final days = parse(utf8.decode(r.bodyBytes));
      return days.isEmpty ? null : days;
    } catch (e) {
      debugPrint('DiyanetService: $e');
      return null;
    }
  }

  @visibleForTesting
  static Map<DateTime, PrayerTimes> parse(String html) {
    final out = <DateTime, PrayerTimes>{};
    for (final caption in ['monthly', 'yearly']) {
      final start = html.indexOf('table-caption-$caption');
      if (start < 0) continue;
      final end = html.indexOf('</table>', start);
      for (final row in RegExp(r'<tr[^>]*>(.*?)</tr>', dotAll: true)
          .allMatches(html.substring(start, end < 0 ? html.length : end))) {
        final cells = RegExp(r'<t[dh][^>]*>(.*?)</t[dh]>', dotAll: true)
            .allMatches(row.group(1)!)
            .map((c) => _decode(c.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim()))
            .toList();
        if (cells.length < 8) continue;
        final date = _date(cells[0]);
        final t = cells.sublist(2, 8);
        if (date == null || t.any((x) => !RegExp(r'^\d{2}:\d{2}$').hasMatch(x))) continue;
        out[date] = PrayerTimes(
          date: date,
          day: date.day,
          fajr: t[0], sunrise: t[1], dhuhr: t[2], asr: t[3], maghrib: t[4], isha: t[5],
        );
      }
    }
    return out;
  }

  static DateTime? _date(String s) {
    final m = RegExp(r'^(\d{1,2})\s+(\S+)\s+(\d{4})').firstMatch(s);
    final month = m == null ? null : _months[fold(m.group(2)!)];
    if (m == null || month == null) return null;
    return DateTime(int.parse(m.group(3)!), month, int.parse(m.group(1)!));
  }

  static String _decode(String s) => s.replaceAllMapped(
        RegExp(r'&#(\d+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!)),
      );
}
