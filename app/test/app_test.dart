import 'dart:convert';

import 'package:delivery_boy/api.dart';
import 'package:delivery_boy/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object daten, [int status = 200]) => http.Response.bytes(
    utf8.encode(jsonEncode(daten)), status, headers: {'content-type': 'application/json'});

/// Ein kleiner Server im Speicher, mit einem Auftrag und dem Code 4711.
MockClient _server() {
  var status = 'offen';
  Map<String, Object> auftrag() =>
      {'id': 'a1', 'kunde': 'Kunde A', 'adresse': 'Marktplatz 1', 'lat': 50.77, 'lng': 6.08, 'status': status};
  return MockClient((anfrage) async {
    final daten = anfrage.body.isEmpty ? const {} : jsonDecode(anfrage.body) as Map;
    switch (anfrage.url.path) {
      case '/api/login':
        if (daten['passwort'] != 'richtig') return _json({'fehler': 'Nummer oder Passwort ist falsch'}, 401);
        return _json({'token': 't', 'name': 'Anna', 'rolle': daten['nummer'] == '9' ? 'disponent' : 'fahrer'});
      case '/api/auftraege':
        return _json([auftrag()]);
      case '/api/auftraege/a1/annehmen':
        status = 'angenommen';
      case '/api/auftraege/a1/abholen':
        status = 'unterwegs';
      case '/api/auftraege/a1/zustellen':
        if (daten['code'] != '4711') return _json({'fehler': 'Der Code ist falsch'}, 400);
        status = 'zugestellt';
    }
    return _json(auftrag());
  });
}

Future<void> _anmelden(WidgetTester t, {String nummer = '1', String passwort = 'richtig'}) async {
  await t.pumpWidget(DeliveryApp(api: Api(client: _server(), server: 'http://test')));
  await t.enterText(find.byType(TextField).at(0), nummer);
  await t.enterText(find.byType(TextField).at(1), passwort);
  await t.tap(find.text('Anmelden'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('Falsches Passwort zeigt eine Meldung', (t) async {
    await _anmelden(t, passwort: 'falsch');
    expect(find.text('Nummer oder Passwort ist falsch'), findsOneWidget);
  });

  testWidgets('Ein Disponent kann die Fahrer-App nicht benutzen', (t) async {
    await _anmelden(t, nummer: '9');
    expect(find.text('Diese App ist nur für Fahrer'), findsOneWidget);
  });

  testWidgets('Vom offenen Auftrag bis zur Zustellung', (t) async {
    await _anmelden(t);
    await t.tap(find.text('Kunde A'));
    await t.pumpAndSettle();
    await t.tap(find.text('Auftrag annehmen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Paket abgeholt'));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), '0000');
    await t.tap(find.text('Zustellung bestätigen'));
    await t.pumpAndSettle();
    expect(find.text('Der Code ist falsch'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), '4711');
    await t.tap(find.text('Zustellung bestätigen'));
    await t.pumpAndSettle();
    expect(find.text('Status: Zugestellt'), findsOneWidget);
  });
}
