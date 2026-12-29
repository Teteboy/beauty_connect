// The lists of the admin dashboard. Every row has the same shape: { id, name, detail, city, status, amount?, role?, facts, actions }.
const { AdminAction, Booking, ContactRequest, Dispute, Payment, Payout, Service, User, Verification, sequelize } = require('../models');
const { assertTransition, BookingError } = require('./booking.rules');
const money = require('./money');
const { createNotification } = require('../utils/notification-helper');

const LIMIT = 500;
const NEWEST = [['createdAt', 'DESC']];
const PERSON = ['id', 'firstName', 'lastName', 'location'];
const fullName = (u) => (u ? `${u.firstName} ${u.lastName}` : 'Compte supprimé');
const readable = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', timeZone: 'UTC' });
const when = (date) => readable.format(date);
const local = (date) => when(new Date(date.getTime() + 3600000)); // Cameroon time
const xaf = (n) => `${new Intl.NumberFormat('fr-FR').format(Number(n))} CFA`;

const ROLE = { customer: 'Client', technician: 'Prestataire', admin: 'Administration' };
const BOOKING = { pending: 'En attente', confirmed: 'Confirmée', completed: 'Terminée', cancelled: 'Annulée' };
const PAYMENT = { pending: 'En attente', paid: 'Payé', failed: 'Échoué', refund_due: 'À rembourser', refunding: 'Remboursement envoyé', refunded: 'Remboursé' };
const PAYOUT = { requested: 'À verser', sending: 'Envoi en cours', paid: 'Versé', refused: 'Refusé' };
const DISPUTE = { open: 'À examiner', customer: 'Résolu : client', provider: 'Résolu : prestataire' };
const REASON = { not_done: 'Prestation non réalisée', not_as_described: 'Prestation non conforme', behaviour: 'Comportement', no_show_contested: 'Absence contestée', other: 'Autre motif' };
const FEE = { none: 'Aucun', unpaid: 'Non payés', held: 'Payés, en réserve', settled: 'Répartis', refund_due: 'À rembourser', refunded: 'Remboursés' };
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

/** Moves a row on only if it is still where the administrator saw it: a double click sends money once. */
const claim = async (Model, row, from, to, transaction) => {
  const [mine] = await Model.update({ status: to }, { where: { id: row.id, status: from }, transaction });
  if (!mine) throw new BookingError(409, 'Déjà traité par quelqu’un d’autre');
};

const resolve = async (dispute, winner, { reason, transaction }) => {
  await claim(Dispute, dispute, 'open', winner, transaction);
  await Dispute.update({ resolution: reason, resolvedAt: new Date() }, { where: { id: dispute.id }, transaction });
  if (winner === 'customer') await money.refundAfterDispute(dispute.booking, transaction);
  return [[dispute.booking.customerId, dispute.booking.technicianId], 'Décision sur la contestation', reason];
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
      facts: [['Rendez-vous', when(b.dateTime)], ['Réservé le', local(b.createdAt)], ['Prix', xaf(b.price)], ['Frais de réservation', b.feeAmount ? `${xaf(b.feeAmount)} · ${FEE[b.feeStatus]}` : 'Aucun']],
      actions: ['pending', 'confirmed'].includes(b.status) ? ['Annuler la réservation'] : [],
    }),
    decide: {
      'Annuler la réservation': async (booking, { admin, reason, transaction }) => {
        assertTransition(booking, 'cancelled', { role: 'admin', side: null });
        const [changed] = await Booking.update({ status: 'cancelled' }, { where: { id: booking.id, status: booking.status }, transaction });
        if (!changed) throw new BookingError(409, 'Cette réservation vient d’être modifiée');
        await money.settle(booking, 'admin', transaction);
        return [[booking.customerId, booking.technicianId].filter((id) => id !== admin.id), 'Réservation annulée', `Annulée par BeautyConnect : ${reason}`];
      },
    },
  },
  finance: {
    find: (where, options) => Payment.findAll({ where, include: [{ model: User, as: 'user', attributes: PERSON }], ...options }),
    row: (p) => ({
      id: p.id, name: fullName(p.user), detail: p.kind === 'subscription' ? `Abonnement ${p.plan}` : 'Frais de réservation', city: p.phone, amount: p.amount, status: PAYMENT[p.status],
      facts: [['Téléphone', p.phone], ['Demandé le', local(p.createdAt)], ['Payé le', p.paidAt ? local(p.paidAt) : '—'], ['Référence Campay', p.providerRef || '—'], ...(p.bookingId ? [['Réservation', p.bookingId]] : []), ...(p.problem ? [['Remarque', p.problem]] : [])],
      actions: p.status === 'refund_due' ? ['Rembourser'] : p.status === 'refunding' && !p.refundRef ? ['Confirmer l’envoi vu dans Campay', 'Remettre à rembourser'] : [],
    }),
    decide: {
      'Rembourser': async (p, { transaction }) => { await claim(Payment, p, 'refund_due', 'refunding', transaction); return { send: () => money.sendRefund(p.id) }; },
      // only offered when Campay's answer was lost
      'Confirmer l’envoi vu dans Campay': async (p, { transaction }) => { await money.refundDone(p, transaction); return [p.userId, 'Remboursement envoyé', `${p.amount} CFA ont été envoyés au ${p.phone}.`]; },
      'Remettre à rembourser': async (p, { transaction }) => { await claim(Payment, p, 'refunding', 'refund_due', transaction); },
    },
  },
  versements: {
    find: (where, options) => Payout.findAll({ where, include: [{ model: User, as: 'user', attributes: PERSON }], ...options }),
    row: (p) => ({
      id: p.id, name: fullName(p.user), detail: `Versement vers ${p.phone}`, city: p.user?.location || '—', amount: p.amount, status: PAYOUT[p.status],
      facts: [['Téléphone', p.phone], ['Demandé le', local(p.createdAt)], ['Référence Campay', p.providerRef || '—'], ...(p.problem ? [['Remarque', p.problem]] : [])],
      actions: p.status === 'requested' ? ['Verser', 'Refuser le versement'] : p.status === 'sending' && !p.providerRef ? ['Confirmer l’envoi vu dans Campay', 'Remettre à verser'] : [],
    }),
    decide: {
      'Verser': async (p, { transaction }) => { await claim(Payout, p, 'requested', 'sending', transaction); return { send: () => money.sendPayout(p.id) }; },
      'Refuser le versement': async (p, { reason, transaction }) => { await claim(Payout, p, 'requested', 'refused', transaction); await money.refusePayout(p, transaction); return [p.userId, 'Versement refusé', `${reason}. La somme reste sur votre solde.`]; },
      'Confirmer l’envoi vu dans Campay': async (p, { transaction }) => { await p.update({ status: 'paid', problem: null }, { transaction }); return [p.userId, 'Versement envoyé', `${p.amount} CFA ont été envoyés au ${p.phone}.`]; },
      'Remettre à verser': async (p, { transaction }) => { await claim(Payout, p, 'sending', 'requested', transaction); },
    },
  },
  litiges: {
    find: (where, options) => Dispute.findAll({
      where,
      include: [{ model: User, as: 'openedBy', attributes: PERSON }, { model: Booking, as: 'booking', include: [{ model: Service, as: 'service', attributes: ['id', 'name'] }, { model: User, as: 'technician', attributes: PERSON }] }],
      ...options,
    }),
    row: (d) => ({
      id: String(d.id), name: REASON[d.category], detail: `${fullName(d.openedBy)} contre ${fullName(d.booking.technician)} · ${d.booking.service?.name}`, city: d.booking.technician?.location || '—',
      amount: d.booking.feeAmount, status: DISPUTE[d.status],
      facts: [['Rendez-vous', when(d.booking.dateTime)], ['Réservation', d.bookingId], ['Version du client', d.statement], ['Version du prestataire', d.answer || 'Pas encore de réponse'], ...(d.resolution ? [['Décision', d.resolution]] : [])],
      actions: d.status === 'open' ? ['Donner raison au client', 'Donner raison au prestataire'] : [],
    }),
    decide: {
      'Donner raison au client': (d, options) => resolve(d, 'customer', options),
      'Donner raison au prestataire': (d, options) => resolve(d, 'provider', options),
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
  if (['reservations', 'finance', 'versements'].includes(name) ? !/^[0-9a-f-]{36}$/i.test(id) : !/^\d{1,9}$/.test(id)) return null;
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
  if (notice?.send) await notice.send();
  else if (notice) for (const userId of [notice[0]].flat()) await createNotification(userId, notice[1], notice[2], 'booking', String(id));
  return exports.get(name, id);
};
