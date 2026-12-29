import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models/notification_prefs.dart';
import '../../domain/models/prayer_times.dart';
import '../../domain/places.dart';

typedef OtherPlace = ({Place place, PrayerTimes? times});

class PrayerTimesCard extends StatefulWidget {
  final String activeLabel;
  final List<OtherPlace> others;
  final PrayerTimes prayerTimes;
  final NotificationPrefs notifPrefs;
  final void Function(String prayer, bool enabled) onNotifToggle;

  const PrayerTimesCard({
    super.key,
    required this.prayerTimes,
    required this.notifPrefs,
    required this.onNotifToggle,
    this.activeLabel = '',
    this.others = const [],
  });

  @override
  State<PrayerTimesCard> createState() => _PrayerTimesCardState();
}

class _PrayerTimesCardState extends State<PrayerTimesCard> {
  Timer? _timer;
  String? _viewId; // null: aktif yer

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final other = widget.others.where((o) => o.place.id == _viewId).firstOrNull;
    final times = other == null ? widget.prayerTimes : other.times;
    final nextPrayer = times?.nextPrayer;

    Widget tab(String label, String? id) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: Text(label, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
              ),
              showCheckmark: false,
              selectedColor: cs.primary,
              labelStyle: TextStyle(
                color: other?.place.id == id ? cs.onPrimary : cs.onSurface,
                fontWeight: FontWeight.w600,
              ),
              selected: other?.place.id == id,
              onSelected: (_) => setState(() => _viewId = id),
            ),
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          children: [
            // Başlık: tek yer varsa yazı, birden fazlaysa yer sekmeleri
            if (widget.others.isEmpty)
              Row(
                children: [
                  Icon(Icons.mosque, color: cs.primary, size: 24),
                  const SizedBox(width: 8),
                  const Text(
                    'Bugünün Namaz Vakitleri',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              )
            else
              Row(
                children: [
                  tab(widget.activeLabel, null),
                  for (final o in widget.others) tab(o.place.label, o.place.id),
                ],
              ),
            const Divider(height: 12),

            // Vakit satırları: kalan yüksekliği paylaşır, kaydırma yok
            if (times == null)
              const Expanded(child: Center(child: Text('Vakitler yüklenemedi.')))
            else
              for (final entry in times.entries)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: MediaQuery.sizeOf(context).width - 56,
                      child: _PrayerRow(
                        entry:    entry,
                        isNext:   entry.name == nextPrayer?.name,
                        notifOn:  widget.notifPrefs.isEnabled(entry.name),
                        // Bildirimler yalnız aktif yer için kurulur
                        onToggle: other != null
                            ? null
                            : () => widget.onNotifToggle(
                                  entry.name,
                                  !widget.notifPrefs.isEnabled(entry.name),
                                ),
                      ),
                    ),
                  ),
                ),

            if (times?.estimated ?? false)
              Text(
                'Tahmini vakitler (bağlantı yok); internet gelince güncellenecek.',
                style: TextStyle(fontSize: 11, color: cs.error),
              ),
          ],
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final PrayerEntry entry;
  final bool isNext;
  final bool notifOn;
  final VoidCallback? onToggle;

  const _PrayerRow({
    required this.entry,
    required this.isNext,
    required this.notifOn,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.5);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 1),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
      decoration: isNext
          ? BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      child: Row(
        children: [
          // Vakit ikonu
          Icon(
            _iconFor(entry.name),
            size: 20,
            color: isNext ? cs.primary : muted,
          ),
          const SizedBox(width: 12),

          // Vakit adı
          Expanded(
            child: Text(
              entry.name,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
                color: isNext ? cs.primary : cs.onSurface,
              ),
            ),
          ),

          // "Sonraki" etiketi
          if (isNext)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Sonraki',
                style: TextStyle(color: Colors.white, fontSize: 11),
              ),
            ),

          // Vakit saati
          Text(
            entry.time,
            style: TextStyle(
              fontSize: 16,
              fontWeight: isNext ? FontWeight.bold : FontWeight.normal,
              color: isNext ? cs.primary : cs.onSurface,
            ),
          ),

          const SizedBox(width: 4),

          // Bildirim toggle ikonu
          if (onToggle != null) GestureDetector(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                notifOn
                    ? Icons.notifications_active
                    : Icons.notifications_off_outlined,
                size: 18,
                color: notifOn ? cs.primary : muted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String name) {
    switch (name) {
      case 'İmsak':  return Icons.nights_stay;
      case 'Güneş':  return Icons.wb_sunny;
      case 'Öğle':   return Icons.wb_sunny_outlined;
      case 'İkindi': return Icons.cloud_queue;
      case 'Akşam':  return Icons.wb_twilight;
      case 'Yatsı':  return Icons.dark_mode;
      default:       return Icons.schedule;
    }
  }
}
