# Delivery Boy

App für Fahrer: Aufträge annehmen, abholen und beim Kunden zustellen. Flutter-App mit eigenem Server (Node.js, Express, MongoDB).

<img src="bilder/liste.jpg" width="220" alt="Liste der offenen Aufträge"> <img src="bilder/zustellung.jpg" width="220" alt="Auftrag mit Karte und Code-Eingabe"> <img src="bilder/fertig.jpg" width="220" alt="Zugestellter Auftrag">

Die erste Version ist 2022 im Praktikum entstanden. Diese Version habe ich 2026 mit Unterstützung von KI (Claude) komplett neu gebaut.

## Ablauf

Offen → Angenommen → Unterwegs → Zugestellt

Der Kunde bekommt einen Code mit 4 Ziffern. Erst mit diesem Code kann der Fahrer die Zustellung bestätigen.

## Server starten

Benötigt Docker.

1. `.env.example` nach `.env` kopieren und alle drei Werte ausfüllen (`JWT_SECRET` mit mindestens 32 Zeichen).
2. `docker compose up -d --build`
3. Beispieldaten anlegen: `docker compose exec server node src/demo.js`

Danach gibt es den Fahrer `1001`. Das Passwort ist `DEMO_PASSWORT` aus der `.env`.

## App starten

Benötigt Flutter 3.50.

```
cd app
flutter run
```

Im Android-Emulator findet die App den Server von allein. Mit einem echten Handy am USB-Kabel:

```
adb reverse tcp:4000 tcp:4000
flutter run --dart-define=SERVER=http://127.0.0.1:4000
```

## Tests

- App: `flutter test` im Ordner `app`
- Server: `npm test` im Ordner `server`. Dafür muss `TEST_MONGO_URL` auf eine MongoDB zeigen.

## Entscheidungen

- **Ein Auftrag, ein Fahrer:** Prüfen und Annehmen sind ein einziger Schritt in der Datenbank. Ein Test schickt zehn Anfragen gleichzeitig, nur eine gewinnt.
- **Code:** Der Server schickt den Code nie an den Fahrer. Nach fünf falschen Versuchen ist Schluss.
- **Passwörter:** Gespeichert wird nur ein Hash (scrypt). Geheime Werte stehen in der `.env` und nicht im Repository.
- **Karte:** OpenStreetMap, deshalb ohne geheimen Schlüssel.

## Noch offen

- Oberfläche für Disponenten (bisher nur über die REST-Schnittstelle)
- HTTPS, bevor der Server im Internet läuft
