const { api, auth, signUp, addService, resetDb, closeDb, models, at } = require('./helpers');

beforeAll(resetDb);
afterAll(closeDb);

test('the profile never contains the password or the reset token', async () => {
  const user = await signUp();
  const res = await api().get('/api/auth/me').set(auth(user));
  expect(res.status).toBe(200);
  expect(res.body.email).toBe(user.email);
  for (const key of ['password', 'resetToken', 'resetTokenExpiry', 'tokenVersion']) expect(res.body).not.toHaveProperty(key);
});

test('changing the password works and ends the older sessions', async () => {
  const user = await signUp();
  const wrong = await api().put('/api/auth/change-password').set(auth(user)).send({ currentPassword: 'nope', newPassword: 'another123' });
  expect(wrong.status).toBe(400);
  const res = await api().put('/api/auth/change-password').set(auth(user)).send({ currentPassword: 'secret123', newPassword: 'another123' });
  expect(res.status).toBe(200);
  expect((await api().get('/api/auth/me').set(auth(user))).status).toBe(401);
  expect((await api().get('/api/auth/me').set(auth(res.body))).status).toBe(200);
  expect((await api().post('/api/auth/login').send({ email: user.email, password: 'another123' })).status).toBe(200);
});

test('a forgotten password gives the same answer for unknown addresses', async () => {
  const user = await signUp();
  const known = await api().post('/api/auth/forgot-password').send({ email: user.email });
  const unknown = await api().post('/api/auth/forgot-password').send({ email: 'nobody@example.com' });
  expect(known.status).toBe(200);
  expect(unknown.status).toBe(200);
  expect(known.body).toEqual(unknown.body);
  expect((await models.User.findByPk(user.id)).resetToken).toMatch(/^[0-9a-f]{64}$/);
});

test('a reset token works once, and the stored value is not the token', async () => {
  const user = await signUp();
  const env = process.env.NODE_ENV;
  process.env.NODE_ENV = 'development'; // the token is only returned in development
  const asked = await api().post('/api/auth/forgot-password').send({ email: user.email });
  process.env.NODE_ENV = env;
  const token = asked.body.resetToken;
  const stored = (await models.User.findByPk(user.id)).resetToken;
  expect(stored).not.toBe(token);
  expect((await api().post('/api/auth/reset-password').send({ token: stored, password: 'brandnew1' })).status).toBe(400);
  expect((await api().post('/api/auth/reset-password').send({ token, password: 'brandnew1' })).status).toBe(200);
  expect((await api().post('/api/auth/reset-password').send({ token, password: 'brandnew2' })).status).toBe(400);
  expect((await api().post('/api/auth/login').send({ email: user.email, password: 'brandnew1' })).status).toBe(200);
});

test('strangers do not see e-mail addresses and phone numbers', async () => {
  const provider = await signUp('technician');
  await addService(provider);
  const pages = ['/api/auth/technicians', `/api/auth/users/${provider.id}`, '/api/services', `/api/services/technician/${provider.id}`];
  for (const page of pages) {
    const res = await api().get(page);
    expect(res.status).toBe(200);
    expect(JSON.stringify(res.body)).not.toMatch(/example\.com|\+2376/);
  }
});

test('nobody can sign up as an administrator or list them', async () => {
  const res = await api().post('/api/auth/register').send({ firstName: 'A', lastName: 'B', email: 'x@example.com', password: 'secret123', role: 'admin' });
  expect(res.status).toBe(400);
  const user = await signUp();
  expect((await api().get('/api/auth/users?role=admin').set(auth(user))).status).toBe(400);
});

test('password guessing is slowed down', async () => {
  const user = await signUp();
  let last;
  for (let i = 0; i < 11; i += 1) last = await api().post('/api/auth/login').send({ email: user.email, password: 'wrong' });
  expect(last.status).toBe(429);
  const other = await signUp();
  expect((await api().post('/api/auth/login').send({ email: other.email, password: 'secret123' })).status).toBe(200);
});

test('an account can be deleted once its bookings are closed, and keeps nothing personal', async () => {
  const provider = await signUp('technician');
  const customer = await signUp();
  const service = await addService(provider);
  const booking = await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00') });
  expect((await api().delete('/api/auth/account').set(auth(customer))).status).toBe(409);
  await api().put(`/api/bookings/${booking.body.booking.id}/status`).set(auth(customer)).send({ status: 'cancelled' });
  expect((await api().delete('/api/auth/account').set(auth(customer))).status).toBe(200);
  expect((await api().get('/api/auth/me').set(auth(customer))).status).toBe(401);
  const row = await models.User.findByPk(customer.id);
  expect(row.email).not.toBe(customer.email);
  expect(row.phone).toBeNull();
});

test('profile figures', async () => {
  const provider = await signUp('technician');
  await addService(provider);
  const res = await api().get('/api/auth/profile/stats').set(auth(provider));
  expect(res.status).toBe(200);
  expect(res.body).toMatchObject({ bookings: 0, services: 1, reviews: 0, ratingAvg: null });
});
