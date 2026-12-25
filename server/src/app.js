import { randomInt } from 'node:crypto';
import express from 'express';
import { rateLimit } from 'express-rate-limit';
import jwt from 'jsonwebtoken';
import { ObjectId } from 'mongodb';
import { hashe, stimmt } from './passwort.js';

class Fehler extends Error {
  constructor(status, meldung) {
    super(meldung);
    this.status = status;
  }
}

const istText = (wert) => typeof wert === 'string' && wert.trim().length > 0 && wert.length <= 200;
const istZahl = (wert, min, max) => typeof wert === 'number' && wert >= min && wert <= max;

export function createApp(db, geheimnis) {
  const benutzer = db.collection('benutzer');
  const auftraege = db.collection('auftraege');
  // Auch bei unbekannter Nummer wird ein Hash geprüft, damit die Antwortzeit nichts verrät
  const ersatzHash = hashe('unbekannt');
  const app = express();
  app.use(express.json({ limit: '10kb' }));

  function angemeldet(req, res, next) {
    const token = req.get('authorization')?.replace(/^Bearer /, '');
    try {
      req.benutzer = jwt.verify(token, geheimnis, { algorithms: ['HS256'] });
    } catch {
      throw new Fehler(401, 'Bitte neu anmelden');
    }
    next();
  }
  const nur = (rolle) => (req, res, next) => {
    if (req.benutzer.rolle !== rolle) throw new Fehler(403, 'Keine Berechtigung');
    next();
  };

  // Den Code kennt nur der Kunde. Der Fahrer bekommt ihn nie vom Server.
  const fuerFahrer = ({ _id, code, codeVersuche, fahrerId, ...rest }) => ({ id: _id, ...rest });

  app.get('/api/status', (req, res) => res.json({ ok: true }));

  app.post('/api/login', rateLimit({ windowMs: 15 * 60 * 1000, limit: 10, skipSuccessfulRequests: true,
    message: { fehler: 'Zu viele Versuche. Bitte später noch einmal.' } }), async (req, res) => {
    const { nummer, passwort } = req.body ?? {};
    if (!istText(nummer) || !istText(passwort)) throw new Fehler(400, 'Nummer und Passwort eingeben');
    const b = await benutzer.findOne({ nummer });
    const richtig = await stimmt(passwort, b?.hash ?? await ersatzHash);
    if (!b || !richtig) throw new Fehler(401, 'Nummer oder Passwort ist falsch');
    const token = jwt.sign({ id: b._id, rolle: b.rolle }, geheimnis, { algorithm: 'HS256', expiresIn: '12h' });
    res.json({ token, name: b.name, rolle: b.rolle });
  });

  app.use('/api/auftraege', angemeldet);

  app.post('/api/auftraege', nur('disponent'), async (req, res) => {
    const { kunde, adresse, lat, lng } = req.body ?? {};
    if (!istText(kunde) || !istText(adresse) || !istZahl(lat, -90, 90) || !istZahl(lng, -180, 180)) {
      throw new Fehler(400, 'Kunde, Adresse und Position angeben');
    }
    const auftrag = {
      kunde, adresse, lat, lng, status: 'offen', fahrerId: null, erstelltAm: new Date(),
      code: String(randomInt(10000)).padStart(4, '0'), codeVersuche: 0,
    };
    const { insertedId } = await auftraege.insertOne(auftrag);
    res.status(201).json({ id: insertedId, code: auftrag.code });
  });

  // Offene Aufträge und die eigenen
  app.get('/api/auftraege', nur('fahrer'), async (req, res) => {
    const liste = await auftraege
      .find({ $or: [{ status: 'offen' }, { fahrerId: req.benutzer.id }] })
      .sort({ erstelltAm: -1 }).limit(100).toArray();
    res.json(liste.map(fuerFahrer));
  });

  // Der Filter und die Änderung sind ein einziger Schritt in MongoDB.
  // So kann ein Auftrag nicht von zwei Fahrern gleichzeitig angenommen werden.
  async function wechsle(req, filter, aenderung) {
    if (!ObjectId.isValid(req.params.id)) throw new Fehler(404, 'Auftrag nicht gefunden');
    const auftrag = await auftraege.findOneAndUpdate(
      { _id: new ObjectId(req.params.id), ...filter }, aenderung, { returnDocument: 'after' });
    if (!auftrag) throw new Fehler(409, 'Das ist bei diesem Auftrag nicht möglich');
    return auftrag;
  }

  app.post('/api/auftraege/:id/annehmen', nur('fahrer'), async (req, res) => {
    res.json(fuerFahrer(await wechsle(req, { status: 'offen' },
      { $set: { status: 'angenommen', fahrerId: req.benutzer.id } })));
  });

  app.post('/api/auftraege/:id/abholen', nur('fahrer'), async (req, res) => {
    res.json(fuerFahrer(await wechsle(req, { status: 'angenommen', fahrerId: req.benutzer.id },
      { $set: { status: 'unterwegs' } })));
  });

  app.post('/api/auftraege/:id/zustellen', nur('fahrer'), async (req, res) => {
    const code = req.body?.code;
    if (typeof code !== 'string' || !/^\d{4}$/.test(code)) throw new Fehler(400, 'Der Code hat 4 Ziffern');
    const eigener = { status: 'unterwegs', fahrerId: req.benutzer.id };
    // Zuerst den Versuch zählen: höchstens 5, sonst könnte man den Code erraten
    const auftrag = await wechsle(req, { ...eigener, codeVersuche: { $lt: 5 } }, { $inc: { codeVersuche: 1 } });
    if (auftrag.code !== code) throw new Fehler(400, 'Der Code ist falsch');
    res.json(fuerFahrer(await wechsle(req, eigener, { $set: { status: 'zugestellt', zugestelltAm: new Date() } })));
  });

  app.use((req, res) => res.status(404).json({ fehler: 'Nicht gefunden' }));
  app.use((err, req, res, next) => {
    const status = err.status ?? 500;
    if (status >= 500) console.error(err);
    const text = status >= 500 ? 'Serverfehler' : err instanceof Fehler ? err.message : 'Ungültige Anfrage';
    res.status(status).json({ fehler: text });
  });
  return app;
}
