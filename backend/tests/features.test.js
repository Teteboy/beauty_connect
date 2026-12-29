const { api, auth, signUp, addService, resetDb, closeDb, models, at, sendDocument } = require('./helpers');

let provider; let customer; let admin;
beforeAll(async () => {
  await resetDb();
  provider = await signUp('technician');
  customer = await signUp();
  admin = await signUp('admin');
});
afterAll(closeDb);

test('messages: the notification names the sender, and both ways of marking as read work', async () => {
  const sent = await api().post('/api/messages').set(auth(customer)).send({ receiverId: provider.id, content: 'Bonjour' });
  expect(sent.status).toBe(201);
  const seen = await api().get('/api/notifications').set(auth(provider));
  expect(seen.body.success).toBe(true);
  expect(JSON.stringify(seen.body.data)).toContain('Awa');
  expect(JSON.stringify(seen.body.data)).not.toContain('undefined');
  expect((await api().put(`/api/messages/${sent.body.id}/read`).set(auth(provider)).send({})).status).toBe(200);
  expect((await models.Message.findByPk(sent.body.id)).isRead).toBe(true);
  expect((await api().put(`/api/messages/${customer.id}/read`).set(auth(provider)).send({})).status).toBe(200);
  expect((await api().get(`/api/messages/conversation/${customer.id}`).set(auth(provider))).body).toHaveLength(1);
});

test('someone else cannot mark my message as read', async () => {
  const sent = await api().post('/api/messages').set(auth(customer)).send({ receiverId: provider.id, content: 'Encore' });
  await api().put(`/api/messages/${sent.body.id}/read`).set(auth(admin)).send({});
  expect((await models.Message.findByPk(sent.body.id)).isRead).toBe(false);
});

test('notifications can be read, all at once or one by one, and deleted', async () => {
  const { data } = (await api().get('/api/notifications').set(auth(provider))).body;
  expect((await api().put(`/api/notifications/${data[0].id}/read`).set(auth(provider)).send({})).body.success).toBe(true);
  expect((await api().put('/api/notifications/mark-all-read').set(auth(provider)).send({})).body.success).toBe(true);
  expect((await api().delete(`/api/notifications/${data[0].id}`).set(auth(provider))).body.success).toBe(true);
  expect((await api().get('/api/notifications/settings').set(auth(provider))).body.data.bookingNotifications).toBe(true);
});

test('a paid plan does not start without a payment', async () => {
  expect((await api().post('/api/subscriptions').set(auth(provider)).send({ plan: 'premium' })).status).toBe(402);
  expect((await api().post('/api/subscriptions').set(auth(provider)).send({ plan: 'basic' })).status).toBe(201);
  expect(await models.Subscription.count({ where: { plan: 'premium' } })).toBe(0);
});

test('verification: a provider sends documents, an administrator decides', async () => {
  expect((await api().post('/api/verification').set(auth(customer)).send({ documents: ['a'] })).status).toBe(403);
  const sent = await api().post('/api/verification').set(auth(provider)).send({ documents: [await sendDocument(provider)] });
  expect(sent.status).toBe(200);
  const decide = (who, status) => api().put(`/api/admin/verifications/${sent.body.verification.id}`).set(auth(who)).send({ status });
  expect((await decide(provider, 'approved')).status).toBe(403);
  expect((await decide(admin, 'whatever')).status).toBe(400);
  expect((await decide(admin, 'approved')).status).toBe(200);
  expect((await models.User.findByPk(provider.id)).isVerified).toBe(true);
});

test('reviews need a completed booking and do not expose it; analytics count it', async () => {
  const service = await addService(provider);
  const booked = await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00'), notes: 'Adresse : 12 rue secrète' });
  const { id } = booked.body.booking;
  const review = () => api().post('/api/reviews').set(auth(customer)).send({ bookingId: id, rating: 4, comment: 'Très bien' });
  expect((await review()).status).toBe(400);
  await models.Booking.update({ status: 'completed', dateTime: new Date(Date.now() - 86400000) }, { where: { id } });
  expect((await review()).status).toBe(201);
  expect(JSON.stringify((await api().get(`/api/reviews/technician/${provider.id}`)).body)).not.toContain('secrète');
  const res = await api().get('/api/analytics?period=month').set(auth(provider));
  expect(res.status).toBe(200);
  expect(res.body).toMatchObject({ bookings: 1, revenue: 10000, customers: 1, ratingAvg: 4 });
});

test('prices and durations must make sense', async () => {
  const bad = (fields) => api().post('/api/services').set(auth(provider)).send({ name: 'x', description: 'x', price: 1, durationMinutes: 30, category: 'x', ...fields });
  expect((await bad({ price: -5 })).status).toBe(400);
  expect((await bad({ durationMinutes: 0 })).status).toBe(400);
  expect((await bad({ price: 'abc' })).status).toBe(400);
});

test('bad input gets an answer instead of a hanging request', async () => {
  expect((await api().get('/api/availability/abc')).status).toBe(400);
  expect((await api().post('/api/auth/login').set('Content-Type', 'application/json').send('{bad')).status).toBe(400);
  expect((await api().get('/api/nothing-here')).status).toBe(404);
});

test('identity documents: nobody but an administrator can read them, and they go with the account', async () => {
  const name = await sendDocument(provider);
  const other = await signUp('technician');
  const boss = await signUp('admin');
  expect((await api().get(`/uploads/images/${name}`)).status).toBe(404);
  expect((await api().get(`/uploads/${name}`)).status).toBe(404);
  const read = (who) => api().get(`/api/admin/documents/${name}`).set(who ? auth(who) : {});
  expect((await read()).status).toBe(401);
  expect((await read(provider)).status).toBe(403);
  const seen = await read(boss);
  expect(seen.status).toBe(200);
  expect(seen.headers['cache-control']).toBe('no-store');
  expect((await api().get('/api/admin/documents/..%2F..%2Fpackage.json').set(auth(boss))).status).toBe(404);
  // someone else's document, or a link, is not accepted as one's own
  for (const documents of [[name], ['https://files.example/id.jpg']]) {
    expect((await api().post('/api/verification').set(auth(other)).send({ documents })).status).toBe(400);
  }
  // a new file replaces the old pictures
  const second = await sendDocument(provider);
  expect((await api().post('/api/verification').set(auth(provider)).send({ documents: [second] })).status).toBe(200);
  expect((await read(boss)).status).toBe(404);
});

test('every photo of a service reaches the customers', async () => {
  const service = await addService(provider, { imageUrl: '/uploads/images/a.jpg' });
  await api().post(`/api/services/${service.id}/images`).set(auth(provider)).send({ imageUrl: '/uploads/images/b.jpg' });
  for (const url of ['/api/services', `/api/services/technician/${provider.id}`]) {
    const found = (await api().get(url)).body.find((s) => s.id === service.id);
    expect(found.images.map((i) => i.imageUrl)).toEqual(['/uploads/images/b.jpg']);
  }
  expect((await api().get(`/api/services/${service.id}`)).body.images).toHaveLength(1);
  expect((await api().get('/api/services/my-services').set(auth(provider))).body.find((s) => s.id === service.id).images).toHaveLength(1);
});
