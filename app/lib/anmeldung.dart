import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'liste.dart';

class Anmeldung extends StatefulWidget {
  const Anmeldung({super.key, required this.api});
  final Api api;

  @override
  State<Anmeldung> createState() => _AnmeldungState();
}

class _AnmeldungState extends State<Anmeldung> {
  final _nummer = TextEditingController();
  final _passwort = TextEditingController();
  String? _fehler;
  bool _laedt = false;

  @override
  void dispose() {
    _nummer.dispose();
    _passwort.dispose();
    super.dispose();
  }

  Future<void> _anmelden() async {
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final name = await widget.api.anmelden(_nummer.text.trim(), _passwort.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => AuftragsListe(api: widget.api, name: name)));
    } on ApiFehler catch (fehler) {
      if (!mounted) return;
      setState(() {
        _laedt = false;
        _fehler = fehler.meldung;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.delivery_dining, size: 72, color: Theme.of(context).colorScheme.primary),
                  Text('Delivery Boy',
                      textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 32),
                  TextField(
                    controller: _nummer,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Fahrer-Nummer', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passwort,
                    obscureText: true,
                    onSubmitted: (_) => _laedt ? null : _anmelden(),
                    decoration: InputDecoration(
                        labelText: 'Passwort', border: const OutlineInputBorder(), errorText: _fehler),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                      onPressed: _laedt ? null : _anmelden, child: Text(_laedt ? 'Bitte warten …' : 'Anmelden')),
                ],
              ),
            ),
          ),
        ),
      );
}
