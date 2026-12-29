// The lists of the admin dashboard. Every row has the same shape: { id, name, detail, city, status, amount?, role?, facts, actions }.
const { AdminAction, Booking, ContactRequest, Service, User, Verification, sequelize } = require('../models');
const { assertTransition, BookingError } = require('./booking.rules');
const { createNotification } = require('../utils/notification-helper');

const LIMIT = 500;
const NEWEST = [['createdAt', 'DESC']];
const PERSON = ['id', 'firstName', 'lastName', 'location'];
const fullName = (u) => (u ? `${u.firstName} ${u.lastName}` : 'Compte supprimé');
const when = (date) => date.toISOString().slice(0, 16).replace('T', ' ');
const local = (date) => when(new Date(date.getTime() + 3600000)); // Cameroon time
const xaf = (n) => `${new Intl.NumberFormat('fr-FR').format(Number(n))} CFA`;

const ROLE = { customer: 'Client', technician: 'Prestataire', admin: 'Administration' };
const BOOKING = { pending: 'En attente', confirmed: 'Confirmée', completed: 'Terminée', cancelled: 'Annulée' };
const MODERATION = { published: 'Publié', correction: 'À corriger', suspended: 'Suspendu' };

const userRow = (u) => {
  const file = u.verification;
  const provider = u.role === 'technician';
  const status = u.isSuspended ? 'Suspendu' : !provider ? 'Actif' : u.isVerified ? 'Vérifié'
    : file?.status === 'pending' ? 'En attente' : file?.status === 'rejected' ? 'Rejeté' : 'Dossier non envoyé';
  return {
    id: String(u.id), name: fullName(u), detail: [ROLE[u.role], u.specialty].filter(Boolean).join(' · '),
    role: ROLE[u.role], city: u.location || '—', status,
    facts: [['E-mail', u.email], ['Téléphone', u.phone || '—'], ['Inscription', local(u.createdAt)], ...(file?.notes ? [['Note', file.notes]] : [])],
    documents: file?.documents || [],
    actions: u.isSuspended ? ['Réactiver le compte'] : [
      ...(provider && file?.status === 'pending' ? ['Valider le dossier', 'Rejeter le dossier'] : []), 'Suspendre le compte'],
  };
};

const sections = {
  utilisateurs: {
    find: (where, options) => User.findAll({
      where: { ...where, isDeleted: false, role: ['customer', 'technician'] },
      include: [{ model: Verification, as: 'verification' }], ...options,
    }),
    row: userRow,
    decide: {
      'Valider le dossier': async (user, { admin, reason, transaction }) => {
        await user.verification.update({ status: 'approved', reviewedById: admin.id, reviewedAt: new Date(), notes: reason }, { transaction });
        await user.update({ isVerified: true }, { transaction });
        return [user.id, 'Dossier validé', 'Votre profil est maintenant vérifié.'];
      },
      'Rejeter le dossier': async (user, { admin, reason, transaction }) => {
        await user.verification.update({ status: 'rejected', reviewedById: admin.id, reviewedAt: new Date(), notes: reason }, { transaction });
        await user.update({ isVerified: false }, { transaction });
        return [user.id, 'Dossier refusé', reason];
      },
      'Suspendre le compte': async (user, { transaction }) => { await user.update({ isSuspended: true }, { transaction }); },
      'Réactiver le compte': async (user, { transaction }) => { await user.update({ isSuspended: false }, { transaction }); },
    },
  },
  services: {
    find: (where, options) => Service.findAll({ where, include: [{ model: User, as: 'technician', attributes: PERSON }], ...options }),
    row: (s) => ({
      id: String(s.id), name: s.name, detail: `${fullName(s.technician)} · ${s.category}`, city: s.technician?.location || '—',
      amount: Number(s.price), status: s.moderation === 'published' && !s.isAvailable ? 'Désactivé par le prestataire' : MODERATION[s.moderation],
      facts: [['Description', s.description], ['Durée', `${s.durationMinutes} minutes`], ['Créé le', local(s.createdAt)]],
      actions: s.moderation === 'published' ? ['Demander une correction', 'Suspendre la fiche'] : ['Publier la fiche'],
    }),
    decide: Object.fromEntries([['Publier la fiche', 'published', 'Fiche publiée'], ['Demander une correction', 'correction', 'Correction demandée'], ['Suspendre la fiche', 'suspended', 'Fiche suspendue']]
      .map(([label, moderation, title]) => [label, async (service, { reason, transaction }) => {
        await service.update({ moderation }, { transaction });
        return [service.technicianId, title, `« ${service.name} » : ${reason}`];
      }])),
  },
  reservations: {
    find: (where, options) => Booking.findAll({
      where,
      include: [{ model: Service, as: 'service', attributes: ['id', 'name'] }, ...['customer', 'technician'].map((as) => ({ model: User, as, attributes: PERSON }))],
      ...options,
    }),
    row: (b) => ({
      id: b.id, name: fullName(b.customer), detail: `${b.service?.name} · ${fullName(b.technician)} · ${when(b.dateTime)}`,
      city: b.technician?.location || '—', amount: Number(b.price), status: BOOKING[b.status],
      facts: [['Rendez-vous', when(b.dateTime)], ['Réservé le', local(b.createdAt)], ['Prix', xaf(b.price)], ['Paiement', 'Non suivi par la plateforme']],
      actions: ['pending', 'confirmed'].includes(b.status) ? ['Annuler la réservation'] : [],
    }),
    decide: {
      'Annuler la réservation': async (booking, { admin, reason, transaction }) => {
        assertTransition(booking, 'cancelled', { role: 'admin', side: null });
        const [changed] = await Booking.update({ status: 'cancelled' }, { where: { id: booking.id, status: booking.status }, transaction });
        if (!changed) throw new BookingError(409, 'Cette réservation vient d’être modifiée');
        return [[booking.customerId, booking.technicianId].filter((id) => id !== admin.id), 'Réservation annulée', `Annulée par BeautyConnect : ${reason}`];
      },
    },
  },
  demandes: {
    find: (where, options) => ContactRequest.findAll({ where, ...options }),
    row: (r) => ({
      id: String(r.id), name: r.name, detail: r.subject, city: r.contact, status: r.handledAt ? 'Traité' : 'En attente',
      facts: [['Contact', r.contact], ['Reçu le', local(r.createdAt)], ['Message', r.message]],
      actions: r.handledAt ? [] : ['Marquer comme traité'],
    }),
    decide: { 'Marquer comme traité': async (request, { transaction }) => { await request.update({ handledAt: new Date() }, { transaction }); } },
  },
  equipe: {
    find: (where, options) => User.findAll({ where: { ...where, isDeleted: false, role: 'admin' }, ...options }),
    row: (u) => ({ id: String(u.id), name: fullName(u), detail: u.email, role: ROLE.admin, city: 'Accès complet', status: 'Actif', facts: [['Depuis', local(u.createdAt)]], actions: [] }),
    decide: {},
  },
  parametres: {
    find: (where, options) => AdminAction.findAll({ where, include: [{ model: User, as: 'admin', attributes: PERSON }], ...options }),
    row: (a) => ({
      id: String(a.id), name: `${local(a.createdAt)} · ${fullName(a.admin)}`, detail: a.decision, city: `${a.section} / ${a.targetId}`, status: 'Historisé',
      facts: [['Motif', a.reason]], actions: [],
    }),
    decide: {},
  },
};

exports.has = (name) => Object.hasOwn(sections, name);
exports.list = async (name) => (await sections[name].find({}, { order: NEWEST, limit: LIMIT })).map(sections[name].row);

const one = async (name, id, options = {}) => {
  if (name === 'reservations' ? !/^[0-9a-f-]{36}$/i.test(id) : !/^\d{1,9}$/.test(id)) return null;
  return (await sections[name].find({ id }, options))[0] || null;
};
exports.get = async (name, id) => {
  const record = await one(name, id);
  if (!record) return null;
  const actions = await AdminAction.findAll({ where: { section: name, targetId: String(id) }, include: [{ model: User, as: 'admin', attributes: PERSON }], order: NEWEST });
  return { ...sections[name].row(record), history: actions.map((a) => ({ at: local(a.createdAt), who: fullName(a.admin), decision: a.decision, reason: a.reason })) };
};

/** Applies a decision offered by the row, and records it in the same transaction. */
exports.decide = async (name, id, { admin, decision, reason }) => {
  const notice = await sequelize.transaction(async (transaction) => {
    const record = await one(name, id, { transaction });
    if (!record) throw new BookingError(404, 'Introuvable');
    if (!sections[name].row(record).actions.includes(decision)) throw new BookingError(409, 'Cette action n’est pas possible dans l’état actuel');
    const result = await sections[name].decide[decision](record, { admin, reason, transaction });
    await AdminAction.create({ adminId: admin.id, section: name, targetId: String(id), decision, reason }, { transaction });
    return result;
  });
  if (notice) for (const userId of [notice[0]].flat()) await createNotification(userId, notice[1], notice[2], 'booking', String(id));
  return exports.get(name, id);
};
