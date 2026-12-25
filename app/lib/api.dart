import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auftrag.dart';

class ApiFehler implements Exception {
  ApiFehler(this.meldung, {this.abgemeldet = false});
  final String meldung;
  final bool abgemeldet;
}

/// Alle Anfragen an den Server.
class Api {
  Api({http.Client? client, this.server = _standardServer}) : _client = client ?? http.Client();

  // 10.0.2.2 ist im Android-Emulator der eigene Rechner
  static const _standardServer = String.fromEnvironment('SERVER', defaultValue: 'http://10.0.2.2:4000');

  final http.Client _client;
  final String server;
  String? _token;

  Future<String> anmelden(String nummer, String passwort) async {
    final daten = await _sende('POST', '/login', {'nummer': nummer, 'passwort': passwort});
    if (daten['rolle'] != 'fahrer') throw ApiFehler('Diese App ist nur für Fahrer');
    _token = daten['token'] as String;
    return daten['name'] as String;
  }

  void abmelden() => _token = null;

  Future<List<Auftrag>> auftraege() async {
    final daten = await _sende('GET', '/auftraege') as List;
    return [for (final a in daten) Auftrag.ausJson(a as Map<String, dynamic>)];
  }

  Future<Auftrag> annehmen(Auftrag a) => _schritt(a, 'annehmen');
  Future<Auftrag> abholen(Auftrag a) => _schritt(a, 'abholen');
  Future<Auftrag> zustellen(Auftrag a, String code) => _schritt(a, 'zustellen', {'code': code});

  Future<Auftrag> _schritt(Auftrag a, String name, [Object? daten]) async =>
      Auftrag.ausJson(await _sende('POST', '/auftraege/${a.id}/$name', daten) as Map<String, dynamic>);

  Future<dynamic> _sende(String methode, String pfad, [Object? daten]) async {
    final anfrage = http.Request(methode, Uri.parse('$server/api$pfad'));
    anfrage.headers['Content-Type'] = 'application/json';
    if (_token != null) anfrage.headers['Authorization'] = 'Bearer $_token';
    if (daten != null) anfrage.body = jsonEncode(daten);

    final http.Response antwort;
    final dynamic inhalt;
    try {
      antwort = await http.Response.fromStream(await _client.send(anfrage)).timeout(const Duration(seconds: 10));
      inhalt = jsonDecode(utf8.decode(antwort.bodyBytes));
    } on Exception {
      throw ApiFehler('Der Server ist nicht erreichbar');
    }
    if (antwort.statusCode >= 400) {
      throw ApiFehler(inhalt['fehler'] as String, abgemeldet: antwort.statusCode == 401 && _token != null);
    }
    return inhalt;
  }
}
