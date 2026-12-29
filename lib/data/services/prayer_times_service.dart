import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/location_utils.dart';
import '../../domain/models/prayer_times.dart';
import '../../domain/places.dart';
import 'diyanet_service.dart';
import 'storage_service.dart';

/// Vakitleri gün gün (ay sınırı olmadan) önbellekte tutar.
///
/// Amaç kullanıcıyı vakitsiz bırakmamak:
/// - Önbellekte bugünden itibaren [_minCoverageDays] günden az vakit kalınca yenilenir (ay başı beklenmez).
/// - Yenileme başarısız olursa eldeki veri kullanılmaya devam eder.
/// - Bugün hiç yoksa ve internet de yoksa, önceki yılın aynı gününden tahmin gösterilir.
class PrayerTimesService {
  /// Verilen yerin kendi önbelleğini kullanır; yer yoksa aktif (widget'ın okuduğu) önbelleği.
  PrayerTimesService({this.place});

  final Place? place;

  String get _key => place == null ? _keyCache : 'prayer_cache_${place!.id}';

  /// Bu yerin önbelleğini native widget/alarmların okuduğu anahtara kopyalar.
  Future<void> makeActive() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) await prefs.setString(_keyCache, raw);
  }

  static const _keyCache = 'prayer_cache_v2';
  // Eski (ay bazlı) önbellek anahtarları; temizlenir.
  static const _legacyKeys = [
    'prayer_cache_data', 'prayer_cache_lat', 'prayer_cache_lng', 'prayer_cache_month',
    'prayer_cache_src', 'prayer_cache_data_next', 'prayer_cache_month_next',
    'prayer_cache_src_next',
  ];

  static const _minCoverageDays = 14;
  static const _keepPastDays = 400; // tahmin için geçen yılın günleri de kalır
  static const _retryAfter = Duration(minutes: 30);

  static DateTime? _lastFailAt;

  /// Bugünün namaz vakitlerini döner.
  Future<PrayerTimes?> getTodayPrayerTimes(double lat, double lng) async =>
      _forDate(await _ensure(lat, lng), _today());

  /// Yarının namaz vakitlerini döner (ay sonunda da çalışır).
  Future<PrayerTimes?> getTomorrowPrayerTimes(double lat, double lng) async =>
      _forDate(await _ensure(lat, lng), _today().add(const Duration(days: 1)));

  /// Bugünden başlayıp 31 güne kadar gerçek (tahmini olmayan) vakitler; ek istek atmaz.
  Future<List<PrayerTimes>> getUpcomingDays(double lat, double lng) async {
    final cache = await _ensure(lat, lng);
    if (cache == null) return [];
    final today = _today();
    return [
      for (var i = 0; i <= 30; i++)
        if (cache.days[today.add(Duration(days: i))] case final p?) p,
    ];
  }

  // ── İç yardımcılar ────────────────────────────────────────────────────────

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<_Cache?> _ensure(double lat, double lng) async {
    final ilceId = await _resolveIlceId(lat, lng);
    final src = ilceId == null ? '' : '$ilceId';

    var cache = await _load();
    // Konum eşikten fazla değiştiyse eski veri geçersiz.
    if (cache != null && !_sameLocation(cache, lat, lng)) cache = null;

    final today = _today();
    final needsRefresh = cache == null ||
        cache.coverageFrom(today) < _minCoverageDays ||
        (ilceId != null && cache.src != src); // Diyanet'e geçiş (eski Aladhan verisi)

    final failed = _lastFailAt;
    final cooling = failed != null && DateTime.now().difference(failed) < _retryAfter;
    // Hiç verisi olmayan kullanıcı için bekleme yok: her denemede tekrar denenir.
    if (!needsRefresh || (cooling && cache != null)) return cache;

    // Önce Diyanet (yalnız Türkiye), olmazsa Aladhan.
    var fetchedSrc = src;
    var fetched = ilceId == null ? null : await DiyanetService.fetch(ilceId);
    if (fetched == null) {
      fetchedSrc = '';
      fetched = await _fetchAladhan(lat, lng);
    }
    if (fetched == null) {
      _lastFailAt = DateTime.now();
      return cache; // eldeki veriyle devam
    }

    final merged = <DateTime, PrayerTimes>{
      // Aynı kaynaktan eski günler (geçen yıl tahmini için) kalır.
      if (cache != null && cache.src == fetchedSrc) ...cache.days,
      ...fetched,
    }..removeWhere((d, _) => today.difference(d).inDays > _keepPastDays);

    final result = _Cache(fetchedSrc, lat, lng, merged);
    await _save(result);
    return result;
  }

  PrayerTimes? _forDate(_Cache? cache, DateTime date) {
    if (cache == null) return null;
    final exact = cache.days[date];
    if (exact != null) return exact;

    // İnternet yok ve gün önbellekte yok: önceki yılın aynı günü (Diyanet takvimi yıldan yıla
    // dakikalar içinde aynıdır).
    final last = cache.days[DateTime(date.year - 1, date.month, date.day)];
    if (last == null) return null;
    return PrayerTimes(
      date: date,
      day: date.day,
      estimated: true,
      fajr: last.fajr, sunrise: last.sunrise, dhuhr: last.dhuhr,
      asr: last.asr, maghrib: last.maghrib, isha: last.isha,
    );
  }

  // Kayıtlı il/ilçe adından Diyanet ilçe kimliği; Türkiye dışında veya ad yoksa null.
  Future<int?> _resolveIlceId(double lat, double lng) async {
    if (!DiyanetService.inTurkey(lat, lng)) return null;
    final p = place;
    final info = p != null ? (city: p.city, district: p.district) : await StorageService().loadCityInfo();
    if (info == null) return null;
    return DiyanetService.resolveIlceId(info.city, info.district);
  }

  // Aladhan: bu ay + sonraki 2 ay (≈ 60-90 gün). Bu ay alınamazsa null; sonrakiler isteğe bağlı.
  Future<Map<DateTime, PrayerTimes>?> _fetchAladhan(double lat, double lng) async {
    final now = DateTime.now();
    final out = <DateTime, PrayerTimes>{};
    for (var i = 0; i < 3; i++) {
      final month = DateTime(now.year, now.month + i);
      final list = await _fetchAladhanMonth(lat, lng, month);
      if (list == null) {
        if (i == 0) return null;
        continue;
      }
      for (final p in list) {
        out[p.date!] = p;
      }
    }
    return out;
  }

  Future<List<PrayerTimes>?> _fetchAladhanMonth(double lat, double lng, DateTime dt) async {
    final uri = Uri.parse(
      '${ApiConstants.aladhanBaseUrl}/${dt.year}/${dt.month}'
      '?latitude=$lat&longitude=$lng&method=${ApiConstants.diyanetMethod}',
    );

    try {
      final response = await http.get(uri).timeout(ApiConstants.requestTimeout);
      if (response.statusCode != 200) return null;

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (body['code'] != 200) return null;

      return (body['data'] as List<dynamic>)
          .map((d) => PrayerTimes.fromApiResponse(d as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return null;
    }
  }

  bool _sameLocation(_Cache c, double lat, double lng) =>
      LocationUtils.calculateDistanceKm(
        lat1: c.lat, lon1: c.lng, lat2: lat, lon2: lng,
      ) < AppConstants.locationChangeThresholdKm;

  Future<_Cache?> _load() async {
    final prefs = await SharedPreferences.getInstance();
    // Yükseltmeden kalan tek önbellek, yerin kendi önbelleği oluşana kadar kullanılır.
    final raw = prefs.getString(_key) ?? prefs.getString(_keyCache);
    if (raw == null) return null;
    try {
      return _Cache.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(_Cache c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(c.toJson()));
    for (final k in _legacyKeys) {
      await prefs.remove(k);
    }
  }
}

class _Cache {
  final String src; // Diyanet ilçe kimliği; Aladhan ise ''
  final double lat;
  final double lng;
  final Map<DateTime, PrayerTimes> days;

  _Cache(this.src, this.lat, this.lng, this.days);

  /// [from] gününden başlayıp kesintisiz kaç gün var.
  int coverageFrom(DateTime from) {
    var n = 0;
    while (days.containsKey(from.add(Duration(days: n)))) {
      n++;
    }
    return n;
  }

  Map<String, dynamic> toJson() => {
        'src': src,
        'lat': lat,
        'lng': lng,
        'days': {
          for (final e in days.entries)
            _key(e.key): [
              e.value.fajr, e.value.sunrise, e.value.dhuhr,
              e.value.asr, e.value.maghrib, e.value.isha,
            ],
        },
      };

  factory _Cache.fromJson(Map<String, dynamic> j) {
    final days = <DateTime, PrayerTimes>{};
    (j['days'] as Map<String, dynamic>).forEach((k, v) {
      final d = DateTime.parse(k);
      final t = (v as List<dynamic>).cast<String>();
      days[d] = PrayerTimes(
        date: d, day: d.day,
        fajr: t[0], sunrise: t[1], dhuhr: t[2], asr: t[3], maghrib: t[4], isha: t[5],
      );
    });
    return _Cache(j['src'] as String, (j['lat'] as num).toDouble(), (j['lng'] as num).toDouble(), days);
  }

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
