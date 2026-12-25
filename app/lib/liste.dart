import 'package:material_ui/material_ui.dart';

import 'anmeldung.dart';
import 'api.dart';
import 'auftrag.dart';
import 'details.dart';

class AuftragsListe extends StatefulWidget {
  const AuftragsListe({super.key, required this.api, required this.name});
  final Api api;
  final String name;

  @override
  State<AuftragsListe> createState() => _AuftragsListeState();
}

class _AuftragsListeState extends State<AuftragsListe> {
  List<Auftrag>? _auftraege;
  String? _fehler;

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    try {
      final liste = await widget.api.auftraege();
      if (!mounted) return;
      setState(() {
        _auftraege = liste;
        _fehler = null;
      });
    } on ApiFehler catch (fehler) {
      if (!mounted) return;
      if (fehler.abgemeldet) return _abmelden();
      setState(() => _fehler = fehler.meldung);
    }
  }

  void _abmelden() {
    widget.api.abmelden();
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => Anmeldung(api: widget.api)));
  }

  Future<void> _oeffnen(Auftrag auftrag) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => AuftragsDetails(api: widget.api, auftrag: auftrag)));
    if (mounted) await _laden();
  }

  Widget _reiter(bool Function(Status) passt, String leer) {
    final liste = _auftraege?.where((a) => passt(a.status)).toList();
    return RefreshIndicator(
      onRefresh: _laden,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (_fehler != null)
            ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(_fehler!),
              trailing: TextButton(onPressed: _laden, child: const Text('Nochmal')),
            )
          else if (liste == null)
            const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))
          else if (liste.isEmpty)
            Padding(padding: const EdgeInsets.all(48), child: Text(leer, textAlign: TextAlign.center)),
          for (final a in liste ?? const <Auftrag>[])
            ListTile(
              leading: const Icon(Icons.inventory_2_outlined),
              title: Text(a.kunde),
              subtitle: Text('${a.adresse}\n${a.status.text}'),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _oeffnen(a),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: Text('Hallo ${widget.name}'),
            actions: [IconButton(tooltip: 'Abmelden', onPressed: _abmelden, icon: const Icon(Icons.logout))],
            bottom: const TabBar(tabs: [Tab(text: 'Offen'), Tab(text: 'Meine'), Tab(text: 'Erledigt')]),
          ),
          body: TabBarView(children: [
            _reiter((s) => s == Status.offen, 'Gerade keine offenen Aufträge'),
            _reiter((s) => s == Status.angenommen || s == Status.unterwegs, 'Du hast keinen aktiven Auftrag'),
            _reiter((s) => s == Status.zugestellt, 'Noch nichts zugestellt'),
          ]),
        ),
      );
}
