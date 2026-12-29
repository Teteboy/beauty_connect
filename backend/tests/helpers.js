process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = process.env.JWT_SECRET || 'test-secret-that-is-only-used-by-the-test-suite';
const request = require('supertest');
const app = require('../src/app');
const models = require('../src/models');

let n = 0;
exports.models = models;
exports.api = () => request(app);
exports.auth = (user) => ({ Authorization: `Bearer ${user.token}` });

exports.resetDb = () => models.sequelize.sync({ force: true });
exports.closeDb = () => models.sequelize.close();

/** Signs someone up through the API; admins are made in the database, as there is no public way. */
exports.signUp = async (role = 'customer') => {
  n += 1;
  const email = `${role}${n}@example.com`;
  const res = await request(app).post('/api/auth/register').send({
    firstName: 'Awa', lastName: `Test${n}`, email, password: 'secret123', phone: '+237600000000',
    role: role === 'admin' ? 'customer' : role,
  });
  if (res.status !== 201) throw new Error(`sign-up failed: ${res.status} ${JSON.stringify(res.body)}`);
  if (role === 'admin') await models.User.update({ role: 'admin' }, { where: { id: res.body.user.id } });
  return { id: res.body.user.id, email, token: res.body.token };
};

exports.addService = async (provider, fields = {}) => {
  const res = await request(app).post('/api/services').set(exports.auth(provider))
    .send({ name: 'Tresses', description: 'Tresses africaines', price: 10000, durationMinutes: 60, category: 'hair', ...fields });
  if (res.status !== 201) throw new Error(`service failed: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body;
};

/** A time `days` from now at `hhmm`, in the form the mobile app sends (no offset). */
exports.at = (hhmm, days = 7) => `${new Date(Date.now() + days * 86400000).toISOString().slice(0, 10)}T${hhmm}:00.000`;

/** Sends an identity picture and returns the name the server gave it. */
exports.sendDocument = async (who) => (await request(app).post('/api/verification/documents').set(exports.auth(who))
  .send({ imageBase64: Buffer.from('a picture').toString('base64'), mimeType: 'image/jpeg' })).body.document;
