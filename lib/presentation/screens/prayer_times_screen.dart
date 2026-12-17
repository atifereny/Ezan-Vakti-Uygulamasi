import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../data/services/dini_gun_service.dart';
import '../../domain/hicri.dart';

import '../../domain/models/notification_prefs.dart';
import '../../domain/models/prayer_times.dart';
import '../widgets/countdown_card.dart';
import '../widgets/dini_gun_banner.dart';
import '../widgets/prayer_times_card.dart';

class PrayerTimesScreen extends StatelessWidget {
  final PrayerTimes? prayerTimes;
  final String city;
  final String district;
  final bool isLoading;
  final String? error;
  final String? tomorrowFajr;
  final NotificationPrefs notifPrefs;
  final void Function(String prayer, bool enabled) onNotifToggle;

  const PrayerTimesScreen({
    super.key,
    required this.prayerTimes,
    required this.city,
    required this.district,
    required this.isLoading,
    this.error,
    this.tomorrowFajr,
    required this.notifPrefs,
    required this.onNotifToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(body: _buildBody(context));
  }

  // Cuma günü ve Cuma modu açıksa sela saati ("11:45"), değilse null.
  String? _selaTime() {
    final p = prayerTimes;
    if (p == null || !notifPrefs.cumaEnabled || DateTime.now().weekday != DateTime.friday) {
      return null;
    }
    final parts = p.dhuhr.split(':');
    final m = int.parse(parts[0]) * 60 + int.parse(parts[1]) - notifPrefs.selaMinutes;
    return '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }

  Widget _buildBody(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    if (isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: cs.primary),
            const SizedBox(height: 16),
            const Text('Namaz vakitleri yükleniyor...'),
          ],
        ),
      );
    }

    if (error != null && prayerTimes == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.wifi_off, size: 56, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    if (prayerTimes == null) {
      return const Center(child: Text('Veri bulunamadı.'));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      children: [
        // ── Hero: SVG cami arka planı + sayaç ──────────────────────────────
        AspectRatio(
          aspectRatio: 8 / 5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: Opacity(
                  opacity: 0.5,
                  child: Transform.translate(
                    offset: const Offset(0, 18),
                    child: SvgPicture.asset(
                      isDark
                          ? 'assets/images/cami_dark.svg'
                          : 'assets/images/cami.svg',
                      fit: BoxFit.fill,
                    ),
                  ),
                ),
              ),
              // Konum + tarih bilgisi (üst)
              Positioned(
                top: 10, left: 16, right: 16,
                child: _HeroInfoRow(
                  city: city,
                  district: district,
                  selaTime: _selaTime(),
                ),
              ),
              // Sayaç (merkez)
              Center(
                child: RepaintBoundary(
                  child: CountdownCard(
                    prayerTimes: prayerTimes!,
                    tomorrowFajr: tomorrowFajr,
                    heroMode: true,
                  ),
                ),
              ),
              // Dini gün bildirimi (alt; bugün/yarın bir dini gün yoksa görünmez)
              const Positioned(
                bottom: 6, left: 16, right: 16,
                child: Center(child: DiniGunBanner()),
              ),
            ],
          ),
        ),
        // ── Namaz vakitleri listesi ─────────────────────────────────────────
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: PrayerTimesCard(
              prayerTimes:   prayerTimes!,
              notifPrefs:    notifPrefs,
              onNotifToggle: onNotifToggle,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Hero içi konum + tarih satırı ────────────────────────────────────────────

class _HeroInfoRow extends StatefulWidget {
  final String city;
  final String district;
  final String? selaTime;

  static const _days = [
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe',
    'Cuma', 'Cumartesi', 'Pazar',
  ];

  const _HeroInfoRow({required this.city, required this.district, this.selaTime});

  @override
  State<_HeroInfoRow> createState() => _HeroInfoRowState();
}

class _HeroInfoRowState extends State<_HeroInfoRow> {
  HicriTakvim? _hicri;

  @override
  void initState() {
    super.initState();
    DiniGunService.load().then((d) {
      if (mounted) setState(() => _hicri = HicriTakvim.fromDiniGunler(d));
    });
  }

  @override
  Widget build(BuildContext context) {
    final city = widget.city;
    final district = widget.district;
    final selaTime = widget.selaTime;
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.6);

    final now = DateTime.now();
    final dayName = _HeroInfoRow._days[now.weekday - 1];
    final hijriStr = _hicri?.of(now).toString() ?? '';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sol: Hicri takvim
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dayName,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              hijriStr,
              style: TextStyle(
                color: muted,
                fontSize: 11,
              ),
            ),
            if (selaTime != null)
              Text(
                'Cuma selası $selaTime',
                style: TextStyle(
                  color: cs.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const Spacer(),
        // Sağ: Konum
        if (city.isNotEmpty)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on, color: cs.primary, size: 14),
              const SizedBox(width: 4),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    city,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (district.isNotEmpty)
                    Text(
                      district,
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                      ),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}
