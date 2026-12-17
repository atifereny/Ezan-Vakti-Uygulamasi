import 'package:flutter/material.dart';

import '../../data/services/dini_gun_service.dart';
import '../../domain/hicri.dart';
import '../../domain/models/dini_gun.dart';

/// Miladi ay ızgarası; her günün altında hicri günü, dini günler işaretli.
class HicriTakvimScreen extends StatefulWidget {
  const HicriTakvimScreen({super.key});

  @override
  State<HicriTakvimScreen> createState() => _HicriTakvimScreenState();
}

class _HicriTakvimScreenState extends State<HicriTakvimScreen> {
  static const _aylar = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];
  static const _gunler = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  static const _gunTam = [
    'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
  ];

  late DateTime _month; // ayın ilk günü
  late DateTime _selected;
  HicriTakvim? _hicri;
  List<DiniGun> _dini = const [];

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month);
    _selected = DateTime(n.year, n.month, n.day);
    DiniGunService.load().then((d) {
      if (!mounted) return;
      setState(() {
        _dini = d;
        _hicri = HicriTakvim.fromDiniGunler(d);
      });
    });
  }

  bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  List<DiniGun> _gunun(DateTime d) => [
        for (final g in _dini)
          if (g.kind != DiniGunKind.ay && !d.isBefore(g.date) && !d.isAfter(g.lastDate)) g,
      ];

  Color _renk(DiniGunKind k, ColorScheme cs) => switch (k) {
        DiniGunKind.bayram => const Color(0xFFC0392B),
        DiniGunKind.kandil => const Color(0xFFD4A017),
        DiniGunKind.arefe => const Color(0xFFE07B20),
        _ => cs.primary,
      };

  void _git(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hicri = _hicri;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final first = _month;
    final daysInMonth = DateUtils.getDaysInMonth(first.year, first.month);
    final lead = first.weekday - 1; // Pazartesi başlangıçlı
    final rows = ((lead + daysInMonth) / 7).ceil();

    String hicriBaslik() {
      if (hicri == null) return '';
      final a = hicri.of(first);
      final b = hicri.of(DateTime(first.year, first.month, daysInMonth));
      return a.ay == b.ay ? '${a.ayAdi} ${a.yil}' : '${a.ayAdi} – ${b.ayAdi} ${b.yil}';
    }

    final secili = _gunun(_selected);
    final ayinGunleri = [
      for (final g in _dini)
        if (g.kind != DiniGunKind.ay &&
            !g.lastDate.isBefore(first) &&
            !g.date.isAfter(DateTime(first.year, first.month, daysInMonth)))
          g,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Hicri Takvim')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          Row(
            children: [
              IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _git(-1)),
              Expanded(
                child: Column(
                  children: [
                    Text('${_aylar[first.month - 1]} ${first.year}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                    Text(hicriBaslik(),
                        style: TextStyle(fontSize: 12, color: cs.onSurface.withValues(alpha: 0.6))),
                  ],
                ),
              ),
              IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _git(1)),
            ],
          ),
          if (!_same(_month, DateTime(today.year, today.month)))
            Align(
              child: TextButton(
                onPressed: () => setState(() {
                  _month = DateTime(today.year, today.month);
                  _selected = today;
                }),
                child: const Text('Bugüne dön'),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final g in _gunler)
                Expanded(
                  child: Center(
                    child: Text(g,
                        style: TextStyle(fontSize: 11, color: cs.onSurface.withValues(alpha: 0.55))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _hucre(r * 7 + c - lead + 1, daysInMonth, hicri, today, cs)),
              ],
            ),
          const SizedBox(height: 16),
          _detay(secili, hicri, cs),
          if (ayinGunleri.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Bu ayın dini günleri',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    color: cs.onSurface.withValues(alpha: 0.6))),
            const SizedBox(height: 8),
            for (final g in ayinGunleri)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(radius: 5, backgroundColor: _renk(g.kind, cs)),
                title: Text(g.name),
                subtitle: Text(g.hijri),
                trailing: Text(_kisaTarih(g)),
                onTap: () => setState(() => _selected = g.date),
              ),
          ],
        ],
      ),
    );
  }

  String _kisaTarih(DiniGun g) {
    String f(DateTime d) => '${d.day} ${_aylar[d.month - 1].substring(0, 3)}';
    return g.endDate == null ? f(g.date) : '${f(g.date)} – ${f(g.lastDate)}';
  }

  Widget _hucre(int day, int daysInMonth, HicriTakvim? hicri, DateTime today, ColorScheme cs) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 54);
    final date = DateTime(_month.year, _month.month, day);
    final isToday = _same(date, today);
    final isSel = _same(date, _selected);
    final h = hicri?.of(date);
    final dini = _gunun(date);
    final ilk = h != null && h.gun == 1;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _selected = date),
      child: Container(
        height: 54,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: isSel
              ? cs.primary
              : (isToday ? cs.primary.withValues(alpha: 0.14) : Colors.transparent),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$day',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isToday || isSel ? FontWeight.w700 : FontWeight.w500,
                  color: isSel ? cs.onPrimary : cs.onSurface,
                )),
            Text(
              h == null ? '' : (ilk ? h.ayAdi.substring(0, 3) : '${h.gun}'),
              style: TextStyle(
                fontSize: 10,
                color: (isSel ? cs.onPrimary : cs.onSurface).withValues(alpha: 0.6),
                fontWeight: ilk ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
            SizedBox(
              height: 6,
              child: dini.isEmpty
                  ? null
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final g in dini.take(3))
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSel ? cs.onPrimary : _renk(g.kind, cs),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detay(List<DiniGun> secili, HicriTakvim? hicri, ColorScheme cs) {
    final d = _selected;
    final h = hicri?.of(d);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${d.day} ${_aylar[d.month - 1]} ${d.year} ${_gunTam[d.weekday - 1]}',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            if (h != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(h.toString(), style: TextStyle(color: cs.primary, fontSize: 14)),
              ),
            if (secili.isNotEmpty) const SizedBox(height: 8),
            for (final g in secili)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  children: [
                    CircleAvatar(radius: 4, backgroundColor: _renk(g.kind, cs)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(g.name)),
                  ],
                ),
              ),
            if (d.weekday == DateTime.friday && secili.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Cuma günü', style: TextStyle(color: cs.onSurface.withValues(alpha: 0.6))),
              ),
          ],
        ),
      ),
    );
  }
}
