import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'auftrag.dart';

class AuftragsDetails extends StatefulWidget {
  const AuftragsDetails({super.key, required this.api, required this.auftrag});
  final Api api;
  final Auftrag auftrag;

  @override
  State<AuftragsDetails> createState() => _AuftragsDetailsState();
}

class _AuftragsDetailsState extends State<AuftragsDetails> {
  late Auftrag _auftrag = widget.auftrag;
  final _code = TextEditingController();
  bool _laedt = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _ausfuehren(Future<Auftrag> Function() schritt) async {
    setState(() => _laedt = true);
    String? meldung;
    try {
      _auftrag = await schritt();
    } on ApiFehler catch (fehler) {
      meldung = fehler.meldung;
    }
    if (!mounted) return;
    setState(() => _laedt = false);
    if (meldung != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(meldung)));
    }
  }

  Widget _knopf(String text, Future<Auftrag> Function() schritt) => FilledButton(
      onPressed: _laedt ? null : () => _ausfuehren(schritt), child: Text(_laedt ? 'Bitte warten …' : text));

  List<Widget> _naechsterSchritt() => switch (_auftrag.status) {
        Status.offen => [_knopf('Auftrag annehmen', () => widget.api.annehmen(_auftrag))],
        Status.angenommen => [_knopf('Paket abgeholt', () => widget.api.abholen(_auftrag))],
        Status.unterwegs => [
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Code vom Kunden', border: OutlineInputBorder()),
            ),
            _knopf('Zustellung bestätigen', () => widget.api.zustellen(_auftrag, _code.text)),
          ],
        Status.zugestellt => [
            const ListTile(leading: Icon(Icons.check_circle, color: Colors.green), title: Text('Zugestellt')),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final ziel = LatLng(_auftrag.lat, _auftrag.lng);
    return Scaffold(
      appBar: AppBar(title: Text(_auftrag.kunde)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: FlutterMap(
                options: MapOptions(initialCenter: ziel, initialZoom: 15),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'io.github.hosnyaroui.delivery_boy',
                  ),
                  MarkerLayer(markers: [
                    Marker(
                      point: ziel,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(Icons.location_on, size: 48, color: Colors.red),
                    ),
                  ]),
                  SimpleAttributionLayer.singleLink(text: '© OpenStreetMap-Mitwirkende'),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_auftrag.adresse, style: Theme.of(context).textTheme.titleMedium),
                  Text('Status: ${_auftrag.status.text}'),
                  const SizedBox(height: 16),
                  ..._naechsterSchritt(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
