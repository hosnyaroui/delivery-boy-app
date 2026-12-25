// Legt zwei Benutzer und drei Aufträge zum Ausprobieren an.
import { verbinde } from './db.js';
import { hashe } from './passwort.js';

const { MONGO_URL, DEMO_PASSWORT } = process.env;
if (!MONGO_URL || !DEMO_PASSWORT) {
  console.error('MONGO_URL und DEMO_PASSWORT müssen gesetzt sein.');
  process.exit(1);
}
const { client, db } = await verbinde(MONGO_URL);
for (const b of [{ nummer: '1001', name: 'Demo-Fahrer', rolle: 'fahrer' },
                 { nummer: '9001', name: 'Demo-Disponent', rolle: 'disponent' }]) {
  await db.collection('benutzer').updateOne(
    { nummer: b.nummer }, { $set: { ...b, hash: await hashe(DEMO_PASSWORT) } }, { upsert: true });
}
const orte = [
  ['Kunde A', 'Marktplatz 1, 52062 Aachen', 50.7762, 6.0838],
  ['Kunde B', 'Bahnhofplatz 1, 52064 Aachen', 50.7678, 6.0912],
  ['Kunde C', 'Templergraben 55, 52062 Aachen', 50.7778, 6.0779],
];
await db.collection('auftraege').insertMany(orte.map(([kunde, adresse, lat, lng], i) => ({
  kunde, adresse, lat, lng, status: 'offen', fahrerId: null, erstelltAm: new Date(),
  code: `100${i + 1}`, codeVersuche: 0,
})));
console.log('Fahrer 1001, Disponent 9001. Codes der Kunden A, B, C: 1001, 1002, 1003');
await client.close();
