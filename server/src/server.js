import { createApp } from './app.js';
import { verbinde } from './db.js';

const { MONGO_URL, JWT_SECRET, PORT = 4000 } = process.env;
if (!MONGO_URL || !JWT_SECRET || JWT_SECRET.length < 32) {
  console.error('MONGO_URL und JWT_SECRET (mindestens 32 Zeichen) müssen gesetzt sein.');
  process.exit(1);
}
const { client, db } = await verbinde(MONGO_URL);
const server = createApp(db, JWT_SECRET).listen(PORT, () => console.log(`Server läuft auf Port ${PORT}`));

for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => server.close(() => client.close()));
}
