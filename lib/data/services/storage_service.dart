import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../domain/models/notification_prefs.dart';
import '../../domain/models/saved_location.dart';
import '../../domain/places.dart';

class StorageService {
  static const _cityKey = 'saved_city';
  static const _districtKey = 'saved_district';

  // ── Konum ────────────────────────────────────────────────────────────────────

  Future<void> saveLocation(double latitude, double longitude) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(AppConstants.savedLatKey, latitude);
    await prefs.setDouble(AppConstants.savedLngKey, longitude);
    await prefs.setString(
      AppConstants.savedAtKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<SavedLocation?> loadLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(AppConstants.savedLatKey);
    final lng = prefs.getDouble(AppConstants.savedLngKey);
    final savedAtStr = prefs.getString(AppConstants.savedAtKey);

    if (lat == null || lng == null) return null;

    return SavedLocation(
      latitude: lat,
      longitude: lng,
      savedAt: savedAtStr != null
          ? DateTime.parse(savedAtStr)
          : DateTime.now(),
    );
  }

  Future<void> clearLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.savedLatKey);
    await prefs.remove(AppConstants.savedLngKey);
    await prefs.remove(AppConstants.savedAtKey);
  }

  // ── Kayıtlı yerler ───────────────────────────────────────────────────────────

  Future<List<Place>> loadPlaces() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final j in jsonDecode(prefs.getString('places') ?? '[]') as List<dynamic>)
        Place.fromJson(j as Map<String, dynamic>),
    ];
  }

  Future<void> savePlaces(List<Place> places, String activeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('places', jsonEncode([for (final p in places) p.toJson()]));
    await prefs.setString('active_place', activeId);
    // Silinen/düzenlenen yerlerin vakit önbelleği kalmasın.
    final keep = {'prayer_cache_v2', for (final p in places) 'prayer_cache_${p.id}'};
    for (final k in prefs.getKeys().where((k) => k.startsWith('prayer_cache_') && !keep.contains(k)).toList()) {
      if (RegExp(r'^prayer_cache_\d+$').hasMatch(k)) await prefs.remove(k);
    }
  }

  Future<String?> loadActivePlaceId() async =>
      (await SharedPreferences.getInstance()).getString('active_place');

  /// Son işlenen GPS noktası ve orada eşleşen kayıtlı yer.
  Future<({double lat, double lng, String placeId})?> loadGpsMark() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('gps_lat'), lng = prefs.getDouble('gps_lng');
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng, placeId: prefs.getString('gps_place') ?? '');
  }

  Future<void> saveGpsMark(double lat, double lng, String placeId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('gps_lat', lat);
    await prefs.setDouble('gps_lng', lng);
    await prefs.setString('gps_place', placeId);
  }

  // ── Şehir / İlçe ─────────────────────────────────────────────────────────────

  /// Reverse geocoding sonucunu cache'e yazar; her konum kaydında güncellenir
  Future<void> saveCityInfo(String city, String district) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cityKey, city);
    await prefs.setString(_districtKey, district);
  }

  /// Cache'deki şehir/ilçe bilgisini döner; yoksa null
  Future<({String city, String district})?> loadCityInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final city = prefs.getString(_cityKey);
    final district = prefs.getString(_districtKey);
    if (city == null) return null;
    return (city: city, district: district ?? '');
  }

  Future<void> clearCityInfo() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cityKey);
    await prefs.remove(_districtKey);
  }

  // ── Bildirim tercihleri ───────────────────────────────────────────────────────

  static const _notifEnabledPrefix  = 'notif_enabled_';
  static const _notifEarlyPrefix    = 'notif_early_';
  static const _notifEarlyMinPrefix = 'notif_early_min_';
  static const _notifKerahatPrefix  = 'notif_kerahat_';
  static const _notifCumaKey        = 'notif_cuma';
  static const _notifSelaMinKey     = 'notif_sela_min';

  Future<void> saveNotifPrefs(NotificationPrefs notifPrefs) async {
    final prefs = await SharedPreferences.getInstance();
    for (final prayer in NotificationPrefs.prayers) {
      await prefs.setBool('$_notifEnabledPrefix$prayer',  notifPrefs.isEnabled(prayer));
      await prefs.setBool('$_notifEarlyPrefix$prayer',    notifPrefs.isEarlyEnabled(prayer));
      await prefs.setInt('$_notifEarlyMinPrefix$prayer',  notifPrefs.earlyMinutesOf(prayer));
    }
    for (final key in NotificationPrefs.kerahatKeys) {
      await prefs.setBool('$_notifKerahatPrefix$key', notifPrefs.isKerahatEnabled(key));
    }
    await prefs.setBool(_notifCumaKey, notifPrefs.cumaEnabled);
    await prefs.setInt(_notifSelaMinKey, notifPrefs.selaMinutes);
  }

  Future<NotificationPrefs> loadNotifPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return NotificationPrefs(
      enabled: {
        for (final prayer in NotificationPrefs.prayers)
          prayer: prefs.getBool('$_notifEnabledPrefix$prayer') ?? true,
      },
      earlyEnabled: {
        for (final prayer in NotificationPrefs.prayers)
          prayer: prefs.getBool('$_notifEarlyPrefix$prayer') ?? true,
      },
      earlyMinutes: {
        for (final prayer in NotificationPrefs.prayers)
          prayer: prefs.getInt('$_notifEarlyMinPrefix$prayer') ?? 15,
      },
      kerahatEnabled: {
        for (final key in NotificationPrefs.kerahatKeys)
          key: prefs.getBool('$_notifKerahatPrefix$key') ?? true,
      },
      cumaEnabled: prefs.getBool(_notifCumaKey) ?? true,
      selaMinutes: prefs.getInt(_notifSelaMinKey) ?? 45,
    );
  }
}
