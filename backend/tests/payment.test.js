const http = require('http');

// A stand-in for Campay that remembers what it was asked to do
const fake = { tx: new Map(), collects: [], withdrawals: [], mode: 'ok', n: 0 };
const server = http.createServer((req, res) => {
  let raw = '';
  req.on('data', (c) => { raw += c; });
  req.on('end', () => {
    const body = raw ? JSON.parse(raw) : {};
    const reply = (status, data) => { res.writeHead(status, { 'Content-Type': 'application/json' }); res.end(JSON.stringify(data)); };
    if (req.url === '/token/') return reply(200, { token: 't', expires_in: 3600 });
    if (req.url === '/collect/' || req.url === '/withdraw/') {
      if (fake.mode === 'refuse') return reply(400, { error_code: 'ER301' });
      fake.n += 1;
      const reference = `ref-${fake.n}`;
      fake.tx.set(reference, { reference, status: 'PENDING', amount: Number(body.amount), external_reference: body.external_reference });
      (req.url === '/collect/' ? fake.collects : fake.withdrawals).push({ reference, ...body });
      if (fake.mode === 'lost') return res.destroy();
      return reply(200, { reference });
    }
    const tx = fake.tx.get(req.url.split('/')[2]);
    return tx ? reply(200, tx) : reply(404, {});
  });
});

let h; let money; let provider; let customer; let admin; let service;
beforeAll(async () => {
  await new Promise((done) => { server.listen(0, '127.0.0.1', done); });
  process.env.CAMPAY_BASE_URL = `http://127.0.0.1:${server.address().port}`;
  process.env.CAMPAY_USERNAME = 'u';
  process.env.CAMPAY_PASSWORD = 'p';
  h = require('./helpers');
  money = require('../src/services/money');
});
beforeEach(async () => {
  Object.assign(fake, { collects: [], withdrawals: [], mode: 'ok' });
  fake.tx.clear();
  await h.resetDb();
  provider = await h.signUp('technician');
  customer = await h.signUp();
  admin = await h.signUp('admin');
  service = await h.addService(provider);
});
afterAll(async () => { await h.closeDb(); server.closeAllConnections(); await new Promise((done) => { server.close(done); }); });

const post = (who, path, body) => h.api().post(`/api${path}`).set(h.auth(who)).send(body);
const get = (who, path) => h.api().get(`/api${path}`).set(h.auth(who));
const setStatus = (who, id, body) => h.api().put(`/api/bookings/${id}/status`).set(h.auth(who)).send(body);
const decide = (section, id, decision) => h.api().patch(`/api/admin/${section}/${id}`).set(h.auth(admin)).send({ decision, reason: 'Motif de test' });
const book = async (time = '10:00', days = 7) => (await post(customer, '/bookings', { serviceId: service.id, dateTime: h.at(time, days) })).body.booking;
const pay = (id, phone = '677 12 34 56') => post(customer, '/payments/booking-fee', { bookingId: id, phone });
const answer = (reference, status = 'SUCCESSFUL', extra = {}) => { Object.assign(fake.tx.get(reference), { status, ...extra }); };
const paid = async (...args) => {
  const booking = await book(...args);
  await pay(booking.id);
  const { reference } = fake.collects.at(-1);
  answer(reference);
  await h.api().get(`/api/payments/campay?reference=${reference}&status=SUCCESSFUL`);
  return h.models.Booking.findByPk(booking.id);
};
const past = (id) => h.models.Booking.update({ dateTime: new Date(Date.now() - 86400000) }, { where: { id } });
const balance = async () => { const b = await money.balance(provider.id); return { available: b.available, waiting: b.waiting }; };

test('a booking is confirmed when its fee is paid, once, even if the webhook repeats', async () => {
  const booking = await book();
  expect(booking).toMatchObject({ status: 'pending', feeStatus: 'unpaid', feeAmount: 500 });
  expect((await get(provider, '/notifications')).body.data).toHaveLength(0);
  const { payment } = (await pay(booking.id)).body;
  expect(fake.collects[0]).toMatchObject({ amount: '500', from: '237677123456', external_reference: payment.id });
  // a forged webhook changes nothing: Campay still says pending
  await h.api().post('/api/payments/campay').send({ reference: fake.collects[0].reference, status: 'SUCCESSFUL' });
  expect((await h.models.Booking.findByPk(booking.id)).status).toBe('pending');
  answer(fake.collects[0].reference);
  await Promise.all(Array.from({ length: 5 }, () => h.api().post('/api/payments/campay').send({ reference: fake.collects[0].reference })));
  expect(await h.models.Booking.findByPk(booking.id)).toMatchObject({ status: 'confirmed', feeStatus: 'held' });
  expect((await get(provider, '/notifications')).body.data).toHaveLength(1);
});

test('tapping "pay" several times asks for money once', async () => {
  const booking = await book();
  const answers = await Promise.all(Array.from({ length: 5 }, () => pay(booking.id)));
  expect(answers.map((a) => a.status).sort()).toEqual([201, 409, 409, 409, 409]);
  expect(fake.collects).toHaveLength(1);
});

test('nobody pays for, or reads, someone else\'s booking', async () => {
  const booking = await book();
  expect((await post(provider, '/payments/booking-fee', { bookingId: booking.id, phone: '677123456' })).status).toBe(404);
  const { payment } = (await pay(booking.id)).body;
  expect((await get(provider, `/payments/${payment.id}`)).status).toBe(404);
});

test('a refused payment can be tried again; a bad number is not sent', async () => {
  const booking = await book();
  expect((await pay(booking.id, '233 42 11 11')).status).toBe(400);
  fake.mode = 'refuse';
  expect((await pay(booking.id)).status).toBe(402);
  fake.mode = 'ok';
  expect((await pay(booking.id)).status).toBe(201);
});

test('when Campay\'s answer is lost, the webhook finds the payment', async () => {
  const booking = await book();
  fake.mode = 'lost';
  const res = await pay(booking.id);
  expect(res.body.payment.status).toBe('pending');
  expect((await pay(booking.id)).status).toBe(409); // not asked twice
  const { reference } = fake.collects[0];
  answer(reference);
  await h.api().post('/api/payments/campay').send({ reference, external_reference: res.body.payment.id });
  expect((await h.models.Booking.findByPk(booking.id)).status).toBe('confirmed');
});

test('an unpaid booking frees its slot; money arriving later goes back', async () => {
  const booking = await book();
  await pay(booking.id);
  await h.models.Booking.update({ expiresAt: new Date(Date.now() - 1000) }, { where: { id: booking.id } });
  await money.sweep();
  expect((await h.models.Booking.findByPk(booking.id)).status).toBe('cancelled');
  await book(); // free again
  answer(fake.collects[0].reference);
  await money.sweep();
  expect(await h.models.Booking.findByPk(booking.id)).toMatchObject({ status: 'cancelled', feeStatus: 'refund_due' });
});

test('who gets the fee when a booking ends', async () => {
  const early = await paid('10:00', 7);
  expect((await get(customer, `/bookings/${early.id}`)).body.cancelTerms.refundable).toBe(true);
  await setStatus(customer, early.id, { status: 'cancelled' });
  expect(await early.reload()).toMatchObject({ feeStatus: 'refund_due', endedBy: 'customer' });

  const late = await paid('12:00', 7);
  await late.update({ dateTime: new Date(Date.now() + 5 * 3600000) });
  expect((await get(customer, `/bookings/${late.id}`)).body.cancelTerms.refundable).toBe(false);
  await setStatus(customer, late.id, { status: 'cancelled' });
  expect((await late.reload()).feeStatus).toBe('settled');

  const dropped = await paid('14:00', 7);
  await setStatus(provider, dropped.id, { status: 'cancelled' });
  expect((await dropped.reload()).feeStatus).toBe('refund_due');

  const absent = await paid('16:00', 7);
  expect((await setStatus(provider, absent.id, { status: 'cancelled', noShow: true })).status).toBe(409); // not yet
  await past(absent.id);
  expect((await setStatus(customer, absent.id, { status: 'cancelled', noShow: true })).status).toBe(403);
  await setStatus(provider, absent.id, { status: 'cancelled', noShow: true });
  expect(await absent.reload()).toMatchObject({ feeStatus: 'settled', endedBy: 'no_show' });

  expect(await balance()).toEqual({ available: 0, waiting: 500 }); // two shares, still contestable
});

test('a refund is sent once, and a lost answer is not repeated', async () => {
  const booking = await paid();
  await setStatus(provider, booking.id, { status: 'cancelled' });
  const payment = await h.models.Payment.findOne({ where: { bookingId: booking.id } });
  const clicks = await Promise.all(Array.from({ length: 4 }, () => decide('finance', payment.id, 'Rembourser')));
  expect(clicks.filter((c) => c.status === 200)).toHaveLength(1);
  expect(fake.withdrawals).toHaveLength(1);
  expect(fake.withdrawals[0]).toMatchObject({ amount: '500', to: '237677123456' });
  answer(fake.withdrawals[0].reference);
  await money.sweepTransfers();
  expect((await booking.reload()).feeStatus).toBe('refunded');

  const second = await paid('12:00');
  await setStatus(provider, second.id, { status: 'cancelled' });
  const other = await h.models.Payment.findOne({ where: { bookingId: second.id } });
  fake.mode = 'lost';
  const res = await decide('finance', other.id, 'Rembourser');
  expect(res.body.data.actions).toEqual(['Confirmer l’envoi vu dans Campay', 'Remettre à rembourser']);
  await money.sweepTransfers();
  expect(fake.withdrawals).toHaveLength(2);
});

test('a contested booking holds the share; the decision moves the money', async () => {
  const booking = await paid();
  const contest = () => post(customer, '/disputes', { bookingId: booking.id, category: 'not_done', statement: 'La prestation n’a pas eu lieu.' });
  expect((await contest()).status).toBe(409);
  await past(booking.id);
  await setStatus(provider, booking.id, { status: 'completed' });
  expect((await contest()).status).toBe(201);
  expect((await contest()).status).toBe(409);
  await h.models.LedgerEntry.update({ availableAt: new Date(Date.now() - 1000) }, { where: {} });
  expect(await balance()).toEqual({ available: 0, waiting: 250 });
  const { disputes } = (await get(provider, '/disputes')).body;
  const reply = (who) => h.api().put(`/api/disputes/${disputes[0].id}/answer`).set(h.auth(who)).send({ answer: 'J’étais bien présente au rendez-vous.' });
  expect((await reply(customer)).status).toBe(404);
  expect((await reply(provider)).status).toBe(200);
  expect((await decide('litiges', disputes[0].id, 'Donner raison au client')).status).toBe(200);
  expect(await balance()).toEqual({ available: 0, waiting: 0 });
  expect((await booking.reload()).feeStatus).toBe('refund_due');
});

test('a payout empties the balance once and comes back when refused', async () => {
  for (let i = 0; i < 4; i += 1) await h.models.LedgerEntry.create({ userId: provider.id, amount: 250, kind: 'fee_share', sourceId: require('crypto').randomUUID(), availableAt: new Date(Date.now() - 1000) });
  const asks = await Promise.all(Array.from({ length: 4 }, () => post(provider, '/payments/payouts', { phone: '699000000' })));
  expect(asks.map((a) => a.status).sort()).toEqual([201, 409, 409, 409]);
  expect((await balance()).available).toBe(0);
  const id = asks.find((a) => a.status === 201).body.payout.id;
  fake.mode = 'refuse';
  expect((await decide('versements', id, 'Verser')).body.data.status).toBe('À verser');
  fake.mode = 'ok';
  await Promise.all([decide('versements', id, 'Verser'), decide('versements', id, 'Verser')]);
  expect(fake.withdrawals).toHaveLength(1);
  answer(fake.withdrawals[0].reference, 'FAILED');
  await money.sweepTransfers();
  expect((await decide('versements', id, 'Refuser le versement')).status).toBe(200);
  expect((await balance()).available).toBe(1000);
});

test('a subscription starts when it is paid and a renewal adds a month', async () => {
  const buy = async () => {
    const res = await post(provider, '/subscriptions', { plan: 'pro', phone: '677123456' });
    expect(res.status).toBe(202);
    answer(fake.collects.at(-1).reference);
    await get(provider, `/payments/${res.body.payment.id}`);
    return (await get(provider, '/subscriptions/mine')).body.subscription;
  };
  expect((await get(provider, '/subscriptions/mine')).body.subscription).toBeNull();
  const first = await buy();
  expect(first.plan).toBe('pro');
  const second = await buy();
  expect((new Date(second.expiresAt) - new Date(first.expiresAt)) / 86400000).toBeGreaterThan(27);
});

test('a payment of the wrong amount confirms nothing', async () => {
  const booking = await book();
  await pay(booking.id);
  answer(fake.collects[0].reference, 'SUCCESSFUL', { amount: 5 });
  await money.sweep();
  expect((await h.models.Booking.findByPk(booking.id)).status).toBe('pending');
});

test('each person is reminded once, the day before', async () => {
  const booking = await paid();
  await booking.update({ dateTime: new Date(Date.now() + 10 * 3600000) });
  await money.sweep();
  await money.sweep();
  const titles = (await get(customer, '/notifications')).body.data.map((n) => n.title);
  expect(titles.filter((t) => t === 'Rendez-vous bientôt')).toHaveLength(1);
});
