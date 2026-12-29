const { api, auth, signUp, addService, resetDb, closeDb, models, at, sendDocument } = require('./helpers');

let provider; let customer; let admin; let service;
beforeEach(async () => {
  await resetDb();
  provider = await signUp('technician');
  customer = await signUp();
  admin = await signUp('admin');
  service = await addService(provider);
});
afterAll(closeDb);

const list = async (section) => (await api().get(`/api/admin/${section}`).set(auth(admin))).body.data;
const decide = (section, id, decision, reason = 'Motif de test', who = admin) =>
  api().patch(`/api/admin/${section}/${id}`).set(auth(who)).send({ decision, reason });

test('every list has the shape the dashboard expects, for administrators only', async () => {
  await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00') });
  for (const section of ['utilisateurs', 'services', 'reservations', 'demandes', 'equipe', 'parametres']) {
    expect((await api().get(`/api/admin/${section}`)).status).toBe(401);
    expect((await api().get(`/api/admin/${section}`).set(auth(customer))).status).toBe(403);
    for (const row of await list(section)) {
      expect(row).toEqual(expect.objectContaining({ id: expect.any(String), name: expect.any(String), detail: expect.any(String), status: expect.any(String) }));
      expect(JSON.stringify(row)).not.toContain('$2'); // no password hash
    }
  }
  expect((await api().get('/api/admin/constructor').set(auth(admin))).status).toBe(404);
});

test('a decision needs a reason, and is recorded with who made it', async () => {
  expect((await decide('services', service.id, 'Suspendre la fiche', '')).status).toBe(400);
  expect((await decide('services', service.id, 'Suspendre la fiche', 'Contenu trompeur')).status).toBe(200);
  expect((await decide('services', service.id, 'Suspendre la fiche')).status).toBe(409); // already done
  expect((await api().get('/api/services')).body).toHaveLength(0);
  expect((await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00') })).status).toBe(404);
  // the provider cannot put it back by switching it on
  await api().put(`/api/services/${service.id}`).set(auth(provider)).send({ isAvailable: true, moderation: 'published' });
  expect((await api().get('/api/services')).body).toHaveLength(0);
  const [entry] = await list('parametres');
  expect(entry).toMatchObject({ detail: 'Suspendre la fiche', facts: [['Motif', 'Contenu trompeur']] });
});

test('a suspended person is signed out and hidden until the account is given back', async () => {
  expect((await decide('utilisateurs', provider.id, 'Suspendre le compte')).status).toBe(200);
  expect((await api().get('/api/auth/me').set(auth(provider))).status).toBe(403);
  expect((await api().post('/api/auth/login').send({ email: provider.email, password: 'secret123' })).status).toBe(403);
  expect((await api().get('/api/services')).body).toHaveLength(0);
  expect((await decide('utilisateurs', provider.id, 'Réactiver le compte')).status).toBe(200);
  expect((await api().get('/api/services')).body).toHaveLength(1);
});

test('administrators cannot be suspended from the users list', async () => {
  expect((await decide('utilisateurs', admin.id, 'Suspendre le compte')).status).toBe(404);
});

test('a verification file is approved from the dashboard', async () => {
  await api().post('/api/verification').set(auth(provider)).send({ documents: [await sendDocument(provider)] });
  expect((await decide('utilisateurs', provider.id, 'Valider le dossier')).status).toBe(200);
  expect((await models.User.findByPk(provider.id)).isVerified).toBe(true);
});

test('cancelling a booking tells both people', async () => {
  const { id } = (await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00') })).body.booking;
  expect((await decide('reservations', id, 'Annuler la réservation')).body.data.status).toBe('Annulée');
  for (const who of [customer, provider]) {
    expect((await api().get('/api/notifications').set(auth(who))).body.data.map((n) => n.title)).toContain('Réservation annulée');
  }
});

test('messages from the website reach the dashboard', async () => {
  expect((await api().post('/api/contact').send({ name: 'Awa', contact: '', subject: 'x', message: 'x' })).status).toBe(400);
  expect((await api().post('/api/contact').send({ name: 'Awa', contact: 'awa@example.com', subject: 'Aide', message: 'Bonjour' })).status).toBe(201);
  const [request] = await list('demandes');
  expect(request).toMatchObject({ name: 'Awa', status: 'En attente' });
  expect((await decide('demandes', request.id, 'Marquer comme traité')).body.data.status).toBe('Traité');
});

test('the overview counts real records', async () => {
  await api().post('/api/bookings').set(auth(customer)).send({ serviceId: service.id, dateTime: at('10:00') });
  const { body } = await api().get('/api/admin/overview').set(auth(admin));
  expect(body).toMatchObject({ technicians: 1, services: 1, bookings: 1, bookedValue: 10000 });
  expect(body.week).toHaveLength(7);
  expect(body.week.at(-1).total).toBe(1);
});
