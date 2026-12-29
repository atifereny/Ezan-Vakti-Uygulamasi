import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';

import '../../data/services/diyanet_service.dart';
import '../../domain/places.dart';

/// İl/ilçe seçtirir (mevcut yer dolu gelir); vazgeçilirse null.
Future<Place?> pickPlace(BuildContext context, {Place? initial}) =>
    showDialog<Place>(context: context, builder: (_) => _PlacePicker(initial));

class _PlacePicker extends StatefulWidget {
  final Place? initial;
  const _PlacePicker(this.initial);

  @override
  State<_PlacePicker> createState() => _PlacePickerState();
}

class _PlacePickerState extends State<_PlacePicker> {
  Map<String, List<String>>? _all;
  String? _city, _district, _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    DiyanetService.places().then((all) {
      if (!mounted) return;
      String? match(Iterable<String> list, String? name) => list
          .where((x) => DiyanetService.fold(x) == DiyanetService.fold(name ?? ''))
          .firstOrNull;
      setState(() {
        _all = all;
        _city = match(all.keys, widget.initial?.city);
        // Diyanet merkez ilçeleri (Çankaya, Kağıthane...) il adıyla listeler.
        _district = match(all[_city] ?? const [], widget.initial?.district) ??
            match(all[_city] ?? const [], _city);
      });
    });
  }

  Future<void> _save() async {
    setState(() { _saving = true; _error = null; });
    try {
      final l = (await locationFromAddress('$_district, $_city, Türkiye')
              .timeout(const Duration(seconds: 10)))
          .first;
      if (!mounted) return;
      Navigator.pop(context, Place(
        id: '${DateTime.now().millisecondsSinceEpoch}',
        city: _city!, district: _district!, lat: l.latitude, lng: l.longitude,
      ));
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Konum bulunamadı. İnternet bağlantınızı kontrol edin.';
        });
      }
    }
  }

  Widget _menu(String label, List<String> items, String? value, ValueChanged<String?> onSelected) =>
      DropdownMenu<String>(
        key: ValueKey('$label$_city'),
        label: Text(label),
        width: 260,
        menuHeight: 300,
        enableFilter: true,
        // Türkçe harfsiz yazılsa da bulsun ("izmir" → İzmir)
        filterCallback: (entries, q) => entries
            .where((e) => DiyanetService.fold(e.label).contains(DiyanetService.fold(q)))
            .toList(),
        requestFocusOnTap: true,
        initialSelection: value,
        dropdownMenuEntries: [for (final x in items) DropdownMenuEntry(value: x, label: x)],
        onSelected: onSelected,
      );

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return AlertDialog(
      title: Text(widget.initial == null ? 'Yeni konum' : 'Konumu düzenle'),
      content: all == null
          ? const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()))
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _menu('İl', all.keys.toList(), _city,
                    (v) => setState(() {
                      _city = v;
                      _district = all[v]?.where((x) => x == v).firstOrNull;
                    })),
                const SizedBox(height: 12),
                _menu('İlçe', all[_city] ?? const [], _district,
                    (v) => setState(() => _district = v)),
                const SizedBox(height: 8),
                const Text('Merkez ilçeler il adıyla listelenir.', style: TextStyle(fontSize: 11)),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                ],
              ],
            ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
        FilledButton(
          onPressed: _district == null || _saving ? null : _save,
          child: Text(_saving ? 'Kaydediliyor...' : 'Kaydet'),
        ),
      ],
    );
  }
}
