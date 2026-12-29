const { api, auth, signUp, addService, resetDb, closeDb, models, at } = require('./helpers');

let provider; let customer; let other; let service;
beforeEach(async () => {
  await resetDb();
  provider = await signUp('technician');
  customer = await signUp();
  other = await signUp();
  service = await addService(provider);
});
afterAll(closeDb);

const book = (who, dateTime, serviceId = service.id) => api().post('/api/bookings').set(auth(who)).send({ serviceId, dateTime });
const setStatus = (who, id, status) => api().put(`/api/bookings/${id}/status`).set(auth(who)).send({ status });

test('a booking keeps the hour the customer chose', async () => {
  const res = await book(customer, at('10:00'));
  expect(res.status).toBe(201);
  expect(res.body.booking.dateTime).toContain('T10:00:00');
  expect(Number(res.body.booking.price)).toBe(10000);
});

test('ten customers asking for one slot at the same time: one gets it', async () => {
  const answers = await Promise.all(Array.from({ length: 10 }, (_, i) => book(i % 2 ? customer : other, at('10:00'))));
  expect(answers.map((a) => a.status).sort()).toEqual([201, ...Array(9).fill(409)]);
  expect(await models.Booking.count()).toBe(1);
});

test('overlapping times are refused, back-to-back ones are not', async () => {
  expect((await book(customer, at('10:00'))).status).toBe(201);
  expect((await book(other, at('10:30'))).status).toBe(409);
  expect((await book(other, at('09:30'))).status).toBe(409);
  expect((await book(other, at('11:00'))).status).toBe(201);
});

test('a cancelled booking frees its slot', async () => {
  const first = await book(customer, at('10:00'));
  expect((await setStatus(customer, first.body.booking.id, 'cancelled')).status).toBe(200);
  expect((await book(other, at('10:00'))).status).toBe(201);
});

test('times in the past, own services and withdrawn services cannot be booked', async () => {
  expect((await book(customer, at('10:00', -1))).status).toBe(400);
  expect((await book(provider, at('10:00'))).status).toBe(400);
  await api().put(`/api/services/${service.id}`).set(auth(provider)).send({ isAvailable: false });
  expect((await book(customer, at('10:00'))).status).toBe(404);
});

test('the opening hours of the provider are respected', async () => {
  const day = new Date(`${at('10:00')}Z`).getUTCDay();
  const days = [{ dayOfWeek: day, isEnabled: true, slots: ['10:00', '14:00'] }, { dayOfWeek: (day + 1) % 7, isEnabled: false, slots: [] }];
  await api().put('/api/availability/me').set(auth(provider)).send({ days });
  expect((await book(customer, at('09:00'))).status).toBe(409);
  expect((await book(customer, at('13:30'))).status).toBe(409); // would end at 14:30
  expect((await book(customer, at('10:00', 8))).status).toBe(409); // closed
  expect((await book(customer, at('13:00'))).status).toBe(201);
});

test('free times show what is really left', async () => {
  await book(customer, at('10:00'));
  const res = await api().get(`/api/availability/${provider.id}/slots?serviceId=${service.id}&date=${at('10:00').slice(0, 10)}`);
  expect(res.status).toBe(200);
  expect(res.body.slots).toContain('09:00');
  expect(res.body.slots).not.toContain('09:30');
  expect(res.body.slots).not.toContain('10:00');
  expect(res.body.slots).toContain('11:00');
  for (const slot of ['09:00', '11:00', res.body.slots.at(-1)]) expect((await book(other, at(slot))).status).toBe(201);
});

test('statuses only move forward, and each side has its own rights', async () => {
  const { id } = (await book(customer, at('10:00'))).body.booking;
  expect((await setStatus(customer, id, 'completed')).status).toBe(403);
  expect((await setStatus(provider, id, 'completed')).status).toBe(409); // not started yet
  expect((await setStatus(other, id, 'cancelled')).status).toBe(403);
  await models.Booking.update({ dateTime: new Date(Date.now() - 86400000) }, { where: { id } });
  expect((await setStatus(provider, id, 'completed')).status).toBe(200);
  expect((await setStatus(customer, id, 'cancelled')).status).toBe(409);
});

test('moving a booking follows the same rules and tells the other person', async () => {
  const { id } = (await book(customer, at('10:00'))).body.booking;
  await book(other, at('12:00'));
  const move = (dateTime) => api().put(`/api/bookings/${id}`).set(auth(customer)).send({ dateTime });
  expect((await move(at('12:00'))).status).toBe(409);
  expect((await move(at('10:00', -1))).status).toBe(400);
  expect((await move(at('10:30'))).status).toBe(200); // overlaps only itself
  const seen = await api().get('/api/notifications').set(auth(provider));
  expect(seen.body.data.map((n) => n.title)).toContain('Réservation déplacée');
});

test('a service that has bookings leaves the catalogue but not the history', async () => {
  await book(customer, at('10:00'));
  expect((await api().delete(`/api/services/${service.id}`).set(auth(provider))).status).toBe(200);
  expect((await api().get('/api/services')).body).toHaveLength(0);
  const mine = await api().get('/api/bookings').set(auth(customer));
  expect(mine.body[0].service.name).toBe('Tresses');
});

test('nobody can book during the break', async () => {
  const slots = ['08:00', '12:30', '13:30', '18:00'];
  await api().put('/api/availability/me').set(auth(provider)).send({ days: [{ dayOfWeek: new Date(`${at('10:00')}Z`).getUTCDay(), isEnabled: true, slots }] });
  const free = (await api().get(`/api/availability/${provider.id}/slots?serviceId=${service.id}&date=${at('10:00').slice(0, 10)}`)).body.slots;
  expect(free).toEqual(expect.arrayContaining(['11:30', '13:30']));
  for (const taken of ['12:00', '12:30', '13:00']) {
    expect(free).not.toContain(taken);
    expect((await book(customer, at(taken))).status).toBe(409);
  }
  expect((await book(customer, at('11:30'))).status).toBe(201);
});
