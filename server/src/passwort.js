import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';

const ableiten = promisify(scrypt);

export async function hashe(passwort) {
  const salz = randomBytes(16);
  const hash = await ableiten(passwort, salz, 32);
  return `${salz.toString('hex')}:${hash.toString('hex')}`;
}

export async function stimmt(passwort, gespeichert) {
  const [salz, hash] = gespeichert.split(':').map((teil) => Buffer.from(teil, 'hex'));
  return timingSafeEqual(await ableiten(passwort, salz, 32), hash);
}
