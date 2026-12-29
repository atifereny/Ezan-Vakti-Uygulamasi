import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode, launchUrl;

import '../../core/constants/app_constants.dart';
import '../../core/utils/location_utils.dart';
import '../../data/services/geocoding_service.dart';
import '../../data/services/location_service.dart';
import '../../data/services/prayer_times_service.dart';
import '../../data/services/storage_service.dart';
import '../../data/services/update_installer.dart';
import '../../data/services/update_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/widget_service.dart';
import '../../domain/models/prayer_times.dart';
import '../../domain/models/saved_location.dart';
import '../../domain/places.dart';
import '../widgets/place_picker.dart';
import '../widgets/location_update_dialog.dart';
import '../../domain/models/notification_prefs.dart';
import 'features_screen.dart';
import 'ayarlar_screen.dart';
import 'prayer_times_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 1; // Başlangıçta merkez sekme (Vakitler)

  final _locationService = LocationService();
  final _storageService = StorageService();
  final _geocodingService = GeocodingService();
  final _widgetService = WidgetService();
  final _updateService = UpdateService();

  // ── Paylaşılan State ──────────────────────────────────────────────────────────
  SavedLocation? _savedLocation;
  Position? _currentPosition;
  PrayerTimes? _prayerTimes;
  String? _tomorrowFajr;
  String _city = '';
  String _district = '';
  bool _isPrayerLoading = true;
  String? _prayerError;
  bool _isRefreshing = false;
  Timer? _midnightTimer;
  NotificationPrefs _notifPrefs = NotificationPrefs.defaults();
  List<PrayerTimes> _upcomingDays = [];
  List<Place> _places = [];
  String _activeId = '';
  final Map<String, PrayerTimes?> _otherTimes = {};
  bool _checkingGps = false;
  bool _ready = false; // ilk açılış bitti mi (izin pencereleri resume tetikler)
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _initialize();
    _checkForUpdate();
    // Uygulama arka plandan açılınca da bulunulan yer kontrol edilir.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_ready) _checkGps();
    });
  }

  // ── Güncelleme kontrolü (GitHub release) ──────────────────────────────────────

  Future<void> _checkForUpdate() async {
    final update = await _updateService.checkForUpdate();
    if (update == null || !mounted) return;

    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni sürüm mevcut'),
        content: SingleChildScrollView(
          child: Text(
            'Ezan Vakti ${update.version} yayınlandı.'
            '${update.notes.isEmpty ? '' : '\n\n${update.notes}'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Sonra'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('İndir'),
          ),
        ],
      ),
    );

    if (go == true) {
      await _startUpdate(update);
    } else {
      await _updateService.dismiss(update.version);
    }
  }

  void _openReleasePage(UpdateInfo update) =>
      launchUrl(Uri.parse(update.url), mode: LaunchMode.externalApplication);

  /// APK'yı uygulama içinde indirip kurar; olmazsa release sayfasını tarayıcıda açar.
  Future<void> _startUpdate(UpdateInfo update) async {
    if (update.apkUrl == null) return _openReleasePage(update);

    if (!await UpdateInstaller.canInstall()) {
      if (!mounted) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('İzin gerekli'),
          content: const Text(
            'Güncellemeyi kurabilmek için Android\'in "Bu kaynaktan yüklemeye izin ver" '
            'ayarını açman gerekiyor. Ayarlar ekranı açılacak: anahtarı aç, sonra geri dön.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ayarlara git')),
          ],
        ),
      );
      if (open != true) return;

      // Ayarlardan dönülünce devam et
      final back = Completer<void>();
      final listener = AppLifecycleListener(onResume: () {
        if (!back.isCompleted) back.complete();
      });
      await UpdateInstaller.openInstallSettings();
      await back.future;
      listener.dispose();
      if (!await UpdateInstaller.canInstall()) return;
    }
    if (!mounted) return;

    final progress = ValueNotifier<double>(0);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: const Text('Güncelleme indiriliyor'),
          content: ValueListenableBuilder<double>(
            valueListenable: progress,
            builder: (_, v, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: v == 0 ? null : v),
                const SizedBox(height: 12),
                Text('%${(v * 100).round()}'),
              ],
            ),
          ),
        ),
      ),
    );

    String? error;
    try {
      await UpdateInstaller.downloadAndInstall(update, onProgress: (v) => progress.value = v);
    } on UpdateInstallException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Kurulum başlatılamadı: $e';
    }
    if (mounted) Navigator.of(context, rootNavigator: true).pop(); // indirme penceresi
    progress.dispose();

    if (error != null && mounted) {
      final browser = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Güncellenemedi'),
          content: Text(error!),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kapat')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Tarayıcıda aç')),
          ],
        ),
      );
      if (browser == true) _openReleasePage(update);
    }
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _lifecycle.dispose();
    NotificationService.stopLiveNotification();
    super.dispose();
  }

  // ── Başlatma: önce cache, sonra arka planda GPS ───────────────────────────────

  Place? get _active =>
      _places.where((p) => p.id == _activeId).firstOrNull ?? _places.firstOrNull;

  Future<void> _initialize() async {
    // 1. Yerel hafızadan kaydedilmiş veriyi anında yükle
    var places         = await _storageService.loadPlaces();
    var activeId       = await _storageService.loadActivePlaceId();
    final notifPrefs   = await _storageService.loadNotifPrefs();

    // Eski sürümün tek kayıtlı konumu ilk yer olur.
    final saved = await _storageService.loadLocation();
    if (places.isEmpty && saved != null) {
      var info = await _storageService.loadCityInfo();
      info ??= await _geocodingService.getAddressFromCoordinates(saved.latitude, saved.longitude);
      final first = Place(
        id: '${DateTime.now().millisecondsSinceEpoch}',
        city: info?.city ?? '', district: info?.district ?? '',
        lat: saved.latitude, lng: saved.longitude,
      );
      places = [first];
      activeId = first.id;
      await _storageService.savePlaces(places, first.id);
      await _storageService.saveGpsMark(saved.latitude, saved.longitude, first.id);
    }

    if (mounted) {
      setState(() {
        _places = places;
        _activeId = activeId ?? places.firstOrNull?.id ?? '';
        _notifPrefs = notifPrefs;
      });
    }

    // 2. Kayıtlı yer varsa önce onun vakitlerini yükle (cache hit = hızlı)
    final active = _active;
    if (active != null) await _activate(active);

    // 3. Bildirim izni iste (Android 13+, ilk açılışta sistem dialogu gösterir)
    await NotificationService.requestPermission();

    // 4. Pil optimizasyonu muafiyeti iste (Doze modunda bildirimlerin gelmesi için)
    final isIgnoring = await NotificationService.isIgnoringBatteryOptimizations();
    if (!isIgnoring) {
      await NotificationService.requestIgnoreBatteryOptimizations();
    }

    // 5. GPS'i arka planda kontrol et (ağır iş, kullanıcıyı bekletmez)
    await _checkGps();
    _ready = true;
  }

  /// Seçilen yeri aktif yapar: sayaç, bildirim, widget ve kıble onu kullanır.
  Future<void> _activate(Place p) async {
    setState(() {
      _activeId = p.id;
      _city = p.city;
      _district = p.district;
      _tomorrowFajr = null;
      _savedLocation = SavedLocation(latitude: p.lat, longitude: p.lng, savedAt: DateTime.now());
    });
    await _storageService.savePlaces(_places, p.id);
    await _storageService.saveLocation(p.lat, p.lng);
    await _storageService.saveCityInfo(p.city, p.district);
    await _loadPrayerTimes(p);
  }

  /// Aktif olmayan kayıtlı yerlerin bugünkü vakitleri (ana ekran sekmeleri).
  Future<void> _loadOthers() async {
    for (final p in _places.where((p) => p.id != _activeId).toList()) {
      final t = await PrayerTimesService(place: p).getTodayPrayerTimes(p.lat, p.lng);
      if (mounted) setState(() => _otherTimes[p.id] = t);
    }
  }

  Future<void> _onNotifPrefsChanged(NotificationPrefs prefs) async {
    if (!mounted) return;
    setState(() => _notifPrefs = prefs);
    await _storageService.saveNotifPrefs(prefs);
    if (_upcomingDays.isNotEmpty) {
      await NotificationService.scheduleUpcoming(_upcomingDays, prefs: prefs);
    }
  }

  Future<void> _togglePrayerNotif(String prayer, bool enabled) =>
      _onNotifPrefsChanged(_notifPrefs.copyWithEnabled(prayer, enabled));

  /// GPS kayıtlı bir yere "varıldığında" o yeri seçer; aynı yerde kalındıkça elle yapılan
  /// seçime dokunmaz. Hiçbir kayıtlı yere yakın değilse ve gerçekten yer değiştiyse sorar.
  /// [manual]: yenile düğmesi, bulunulan yeri her durumda uygular.
  Future<void> _checkGps({bool manual = false}) async {
    if (_checkingGps) return;
    _checkingGps = true;
    try {
      final current = await _locationService.getCurrentPosition();
      if (current == null || !mounted) return;
      setState(() => _currentPosition = current);
      final lat = current.latitude, lng = current.longitude;

      if (_places.isEmpty) {
        final p = await _placeAt(lat, lng);
        setState(() => _places = [p]);
        await _storageService.saveGpsMark(lat, lng, p.id);
        await _activate(p);
        return;
      }

      final mark = await _storageService.loadGpsMark();
      final match = nearestPlace(_places, lat, lng);
      if (match != null) {
        await _storageService.saveGpsMark(lat, lng, match.id);
        if ((manual || match.id != mark?.placeId) && match.id != _activeId) {
          await _activate(match);
        }
        return;
      }

      final moved = mark == null ||
          LocationUtils.calculateDistanceKm(lat1: mark.lat, lon1: mark.lng, lat2: lat, lon2: lng) >=
              AppConstants.locationChangeThresholdKm;
      if (!moved && !manual) return;
      await _storageService.saveGpsMark(lat, lng, '');
      if (mounted) await _askNewPlace(lat, lng);
    } catch (_) {
      // Konum alınamadı: kayıtlı yerle devam
    } finally {
      _checkingGps = false;
      if (mounted && _places.isEmpty) setState(() => _isPrayerLoading = false);
    }
  }

  Future<Place> _placeAt(double lat, double lng) async {
    final a = await _geocodingService.getAddressFromCoordinates(lat, lng);
    return Place(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      city: a?.city ?? '', district: a?.district ?? '', lat: lat, lng: lng,
    );
  }

  Future<void> _loadPrayerTimes(Place p) async {
    if (mounted) setState(() { _isPrayerLoading = true; _prayerError = null; });

    final service = PrayerTimesService(place: p);
    final times = await service.getTodayPrayerTimes(p.lat, p.lng);
    if (!mounted || p.id != _activeId) return; // arada başka yer seçildi

    setState(() {
      _prayerTimes = times;
      _isPrayerLoading = false;
      _prayerError = times == null
          ? 'Namaz vakitleri yüklenemedi.\nİnternet bağlantınızı kontrol edin.'
          : null;
    });

    // Yükleme başarılıysa widget'ı, bildirimleri ve yarınki vakti güncelle
    if (times != null) {
      await service.makeActive();
      _widgetService.updatePrayerWidget(times: times, city: _city);
      // Önümüzdeki günleri cache'den çek, state'e kaydet ve planla
      service.getUpcomingDays(p.lat, p.lng).then((days) {
        if (!mounted || p.id != _activeId) return;
        setState(() => _upcomingDays = days);
        NotificationService.scheduleUpcoming(days, prefs: _notifPrefs);
      });
      NotificationService.startLiveNotification(times, tomorrowFajr: _tomorrowFajr);
      _loadTomorrowFajr(p);
      _scheduleMidnightReload();
    }
    _loadOthers();
  }

  Future<void> _loadTomorrowFajr(Place p) async {
    final tomorrow = await PrayerTimesService(place: p).getTomorrowPrayerTimes(p.lat, p.lng);
    if (!mounted || p.id != _activeId) return;
    setState(() => _tomorrowFajr = tomorrow?.fajr);
    // tomorrowFajr geldi → canlı sayacı yeniden başlat (Yatsı sonrası için gerekli)
    if (_prayerTimes != null) {
      NotificationService.startLiveNotification(
        _prayerTimes!,
        tomorrowFajr: tomorrow?.fajr,
      );
    }
  }

  void _scheduleMidnightReload() {
    _midnightTimer?.cancel();
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(midnight.difference(now), () {
      final p = _active;
      if (mounted && p != null) _loadPrayerTimes(p);
    });
  }

  // ── Yeni bir yere gelindi ─────────────────────────────────────────────────────

  Future<void> _askNewPlace(double lat, double lng) async {
    final active = _active!;
    final full = _places.length >= Place.maxPlaces;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => LocationUpdateDialog(
        distanceKm: active.kmTo(lat, lng),
        replaces: full ? active.label : null,
        onUpdate: () async {
          Navigator.of(ctx).pop();
          final p = await _placeAt(lat, lng);
          if (!mounted) return;
          setState(() => _places = full
              ? [for (final x in _places) x.id == active.id ? p : x]
              : [..._places, p]);
          await _storageService.saveGpsMark(lat, lng, p.id);
          await _activate(p);
        },
        onKeep: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  // ── Ayarlar: yer ekle / düzenle / sil ─────────────────────────────────────────

  Future<void> _editPlace(Place? old) async {
    final p = await pickPlace(context, initial: old);
    if (p == null || !mounted) return;
    final wasActive = old != null && old.id == _activeId;
    setState(() => _places = old == null
        ? [..._places, p]
        : [for (final x in _places) x.id == old.id ? p : x]);
    if (wasActive || _places.length == 1) {
      await _activate(p);
    } else {
      await _storageService.savePlaces(_places, _activeId);
      await _loadOthers();
    }
  }

  Future<void> _deletePlace(Place p) async {
    setState(() => _places = [for (final x in _places) if (x.id != p.id) x]);
    if (p.id == _activeId) {
      await _activate(_places.first);
    } else {
      await _storageService.savePlaces(_places, _activeId);
    }
  }

  // ── Profil Ekranından Tetiklenen Manuel Yenileme ──────────────────────────────

  Future<void> _refreshLocation() async {
    setState(() => _isRefreshing = true);
    await _checkGps(manual: true);
    if (mounted) setState(() => _isRefreshing = false);
  }

  // ── Build ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ezan Vakti'),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  )
                : const Icon(Icons.refresh),
            onPressed: _isRefreshing ? null : _refreshLocation,
          ),
        ],
      ),
      // IndexedStack sekme değişiminde state'i korur
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const FeaturesScreen(),
          PrayerTimesScreen(
            prayerTimes:   _prayerTimes,
            city:          _city,
            district:      _district,
            isLoading:     _isPrayerLoading,
            error:         _prayerError,
            tomorrowFajr:  _tomorrowFajr,
            notifPrefs:    _notifPrefs,
            onNotifToggle: _togglePrayerNotif,
            others:        [for (final p in _places) if (p.id != _activeId) (place: p, times: _otherTimes[p.id])],
          ),
          AyarlarScreen(
            savedLocation:        _savedLocation,
            currentPosition:      _currentPosition,
            city:                 _city,
            district:             _district,
            isRefreshing:         _isRefreshing,
            onRefresh:            _refreshLocation,
            notifPrefs:           _notifPrefs,
            onNotifPrefsChanged:  _onNotifPrefsChanged,
            places:               _places,
            activeId:             _activeId,
            onSelectPlace:        _activate,
            onEditPlace:          _editPlace,
            onDeletePlace:        _deletePlace,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.apps_outlined),
            selectedIcon: Icon(Icons.apps),
            label: 'Özellikler',
          ),
          NavigationDestination(
            icon: Icon(Icons.mosque_outlined),
            selectedIcon: Icon(Icons.mosque),
            label: 'Vakitler',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Ayarlar',
          ),
        ],
      ),
    );
  }
}
