// Braucht eine MongoDB: TEST_MONGO_URL setzen. Es wird nur die Datenbank "delivery_test" benutzt.
import { test, before, beforeEach, after } from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import { createApp } from '../src/app.js';
import { verbinde } from '../src/db.js';
import { hashe } from '../src/passwort.js';

const GEHEIM = 'nur-fuer-tests-nur-fuer-tests-1234';
const url = process.env.TEST_MONGO_URL;
const optionen = { skip: url ? false : 'TEST_MONGO_URL fehlt' };
let client, db, server, basis, token;

const ruf = async (wer, methode, pfad, daten) => {
  const antwort = await fetch(basis + pfad, {
    method: methode,
    headers: { 'Content-Type': 'application/json', ...(wer && { Authorization: `Bearer ${token[wer]}` }) },
    body: daten && JSON.stringify(daten),
  });
  return { status: antwort.status, daten: await antwort.json() };
};
const login = (nummer, passwort) => ruf(null, 'POST', '/login', { nummer, passwort });
const neu = async () => (await ruf('chef', 'POST', '/auftraege',
  { kunde: 'Test', adresse: 'Teststr. 1', lat: 50.7, lng: 6.1 })).daten;

before(async () => { if (url) ({ client, db } = await verbinde(url, 'delivery_test')); });
beforeEach(async () => {
  if (!url) return;
  server?.close();
  await db.collection('benutzer').deleteMany();
  await db.collection('auftraege').deleteMany();
  const hash = await hashe('richtig');
  await db.collection('benutzer').insertMany([
    { nummer: '1', name: 'Anna', rolle: 'fahrer', hash },
    { nummer: '2', name: 'Ben', rolle: 'fahrer', hash },
    { nummer: '9', name: 'Chef', rolle: 'disponent', hash },
  ]);
  await new Promise((ok) => { server = createApp(db, GEHEIM).listen(0, '127.0.0.1', ok); });
  basis = `http://127.0.0.1:${server.address().port}/api`;
  token = {};
  for (const [wer, nummer] of [['anna', '1'], ['ben', '2'], ['chef', '9']]) token[wer] = (await login(nummer, 'richtig')).daten.token;
});
after(async () => { server?.close(); server?.closeAllConnections(); await client?.close(); });

test('Kompletter Ablauf bis zur Zustellung', optionen, async () => {
  const { id, code } = await neu();
  assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/annehmen`)).daten.status, 'angenommen');
  assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/abholen`)).daten.status, 'unterwegs');
  assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/zustellen`, { code })).daten.status, 'zugestellt');
});

test('Fahrer sieht weder Code noch fremde Aufträge', optionen, async () => {
  const { id } = await neu();
  const [auftrag] = (await ruf('ben', 'GET', '/auftraege')).daten;
  assert.equal(auftrag.id, id);
  assert.ok(!('code' in auftrag) && !('fahrerId' in auftrag));
  await ruf('anna', 'POST', `/auftraege/${id}/annehmen`);
  assert.deepEqual((await ruf('ben', 'GET', '/auftraege')).daten, []);
  assert.equal((await ruf('ben', 'POST', `/auftraege/${id}/abholen`)).status, 409);
});

test('Nur ein Fahrer bekommt den Auftrag', optionen, async () => {
  const { id } = await neu();
  const ergebnisse = await Promise.all(Array.from({ length: 10 }, (_, i) =>
    ruf(i % 2 ? 'anna' : 'ben', 'POST', `/auftraege/${id}/annehmen`)));
  assert.equal(ergebnisse.filter((e) => e.status === 200).length, 1);
});

test('Schritte lassen sich nicht überspringen', optionen, async () => {
  const { id, code } = await neu();
  assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/zustellen`, { code })).status, 409);
  assert.equal((await ruf('anna', 'POST', '/auftraege/quatsch/annehmen')).status, 404);
});

test('Nach fünf falschen Codes ist Schluss', optionen, async () => {
  const { id, code } = await neu();
  await ruf('anna', 'POST', `/auftraege/${id}/annehmen`);
  await ruf('anna', 'POST', `/auftraege/${id}/abholen`);
  const falsch = code === '0000' ? '0001' : '0000';
  for (let i = 0; i < 5; i++) assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/zustellen`, { code: falsch })).status, 400);
  assert.equal((await ruf('anna', 'POST', `/auftraege/${id}/zustellen`, { code })).status, 409);
});

test('Anmeldung und Rechte', optionen, async () => {
  assert.equal((await login('1', 'falsch')).status, 401);
  assert.equal((await login('gibtsnicht', 'richtig')).status, 401);
  assert.equal((await login({ $ne: null }, { $ne: null })).status, 400); // NoSQL-Injection
  assert.equal((await ruf(null, 'GET', '/auftraege')).status, 401);
  assert.equal((await ruf('anna', 'POST', '/auftraege', {})).status, 403);
  token.fremd = jwt.sign({ id: 'x', rolle: 'disponent' }, 'falsches-geheimnis');
  assert.equal((await ruf('fremd', 'POST', '/auftraege', {})).status, 401);
  for (let i = 0; i < 10; i++) await login('1', 'falsch');
  assert.equal((await login('1', 'falsch')).status, 429);
});
