import { MongoClient } from 'mongodb';

export async function verbinde(url, name = 'delivery') {
  const client = new MongoClient(url, { serverSelectionTimeoutMS: 5000 });
  await client.connect();
  const db = client.db(name);
  await db.collection('benutzer').createIndex({ nummer: 1 }, { unique: true });
  await db.collection('auftraege').createIndex({ status: 1, fahrerId: 1 });
  return { client, db };
}
