// The rules of BUSINESS_MODEL.md: a 500 CFA booking fee, inside the price, held until the booking ends.
//   done, no-show, or cancelled by the customer less than 24 h before → 250 to the provider, 250 to the platform
//   cancelled earlier, by the provider, by an administrator, or never accepted → given back in full
const { Op } = require('sequelize');
const { Booking, Dispute, LedgerEntry, Payment, Payout, Service, Subscription, sequelize } = require('../models');
const campay = require('../utils/campay');
const { createNotification } = require('../utils/notification-helper');
const { nowWallClock } = require('../utils/wall-clock');
const { BookingError } = require('./booking.rules');

const FEE = 500;
const PROVIDER_SHARE = 250;
const PAY_WITHIN_MIN = 15;
const FREE_CANCEL_H = 24;
const DISPUTE_H = 24;
const MIN_PAYOUT = 1000;
const PLANS = { basic: 0, pro: 5000, premium: 12000 }; // XAF a month
Object.assign(exports, { FEE, PROVIDER_SHARE, PAY_WITHIN_MIN, FREE_CANCEL_H, DISPUTE_H, MIN_PAYOUT, PLANS });

const hours = (n) => n * 3600000;
const autoApprove = () => process.env.AUTO_APPROVE_BOOKINGS !== 'false';

/** Extra fields of a new booking. Without a payment provider there is no fee and bookings work as before. */
exports.newBookingFields = (price) => {
  if (!campay.enabled() || Number(price) < FEE) return { status: autoApprove() ? 'confirmed' : 'pending' };
  return { status: 'pending', feeAmount: FEE, feeStatus: 'unpaid', expiresAt: new Date(Date.now() + PAY_WITHIN_MIN * 60000) };
};

/** What a customer gets back by cancelling now. */
exports.cancelTerms = (booking) => ({
  fee: booking.feeAmount,
  refundable: booking.feeStatus !== 'held' || booking.dateTime.getTime() - nowWallClock().getTime() >= hours(FREE_CANCEL_H),
  freeUntil: new Date(booking.dateTime.getTime() - hours(FREE_CANCEL_H)),
});

const share = (booking, transaction) => LedgerEntry.create({
  userId: booking.technicianId, amount: PROVIDER_SHARE, kind: 'fee_share', sourceId: booking.id, availableAt: new Date(Date.now() + hours(DISPUTE_H)),
}, { transaction });

const giveBack = async (booking, transaction) => {
  await booking.update({ feeStatus: 'refund_due' }, { transaction });
  await Payment.update({ status: 'refund_due' }, { where: { bookingId: booking.id, status: 'paid' }, transaction });
};

/** Decides what happens to the fee when a booking ends. `by`: customer, technician, admin, expired, no_show or done. */
exports.settle = async (booking, by, transaction) => {
  if (!by) return; // only confirmed
  const { refundable } = exports.cancelTerms(booking);
  await booking.update({ endedBy: by, ...(['done', 'no_show'].includes(by) ? { completedAt: new Date() } : {}) }, { transaction });
  if (booking.feeStatus !== 'held') return;
  if (by === 'done' || by === 'no_show' || (by === 'customer' && !refundable)) {
    await booking.update({ feeStatus: 'settled' }, { transaction });
    await share(booking, transaction);
  } else {
    await giveBack(booking, transaction);
  }
};

const describe = { booking_fee: 'BeautyConnect - frais de reservation', subscription: 'BeautyConnect - abonnement' };

/** Records the payment, then asks for it. A lost answer keeps the payment pending: the webhook or the sweep finds it. */
async function start(fields) {
  let payment;
  try {
    payment = await Payment.create(fields);
  } catch (error) {
    if (error.name === 'SequelizeUniqueConstraintError') throw new BookingError(409, 'Un paiement est déjà en cours pour cette réservation');
    throw error;
  }
  try {
    const answer = await campay.collect({ amount: payment.amount, phone: payment.phone, description: describe[payment.kind], reference: payment.id });
    await Payment.update({ providerRef: answer.reference }, { where: { id: payment.id, providerRef: null } });
  } catch (error) {
    if (!(error instanceof campay.CampayError)) throw error;
    if (error.refused) {
      await payment.update({ status: 'failed', problem: error.message });
      throw new BookingError(402, error.message);
    }
    await payment.update({ problem: error.message });
  }
  return payment.reload();
}

const phoneOf = (value) => {
  const phone = campay.normalizePhone(value);
  if (!phone) throw new BookingError(400, 'Saisissez un numéro MTN ou Orange à 9 chiffres');
  return phone;
};

exports.payBookingFee = async ({ bookingId, userId, phone }) => {
  const booking = /^[0-9a-f-]{36}$/i.test(bookingId || '') ? await Booking.findOne({ where: { id: bookingId, customerId: userId } }) : null;
  if (!booking) throw new BookingError(404, 'Réservation introuvable');
  const number = phoneOf(phone);
  if (booking.feeStatus !== 'unpaid') throw new BookingError(409, 'Aucun paiement n’est attendu pour cette réservation');
  if (booking.status !== 'pending' || booking.expiresAt < new Date()) throw new BookingError(409, 'Le délai de paiement est passé : réservez à nouveau');
  return start({ userId, bookingId: booking.id, kind: 'booking_fee', amount: booking.feeAmount, phone: number });
};

exports.paySubscription = async ({ userId, plan, phone }) => {
  if (!campay.enabled()) throw new BookingError(402, 'Le paiement des abonnements n’est pas encore disponible');
  const number = phoneOf(phone);
  const recent = await Payment.count({ where: { userId, kind: 'subscription', status: 'pending', createdAt: { [Op.gt]: new Date(Date.now() - PAY_WITHIN_MIN * 60000) } } });
  if (recent) throw new BookingError(409, 'Un paiement est déjà en cours : confirmez-le sur votre téléphone');
  return start({ userId, kind: 'subscription', plan, amount: PLANS[plan], phone: number });
};

/** Applies Campay's answer once, whoever asks first (webhook, app or sweep). */
async function apply(payment, tx) {
  if (tx.status === 'PENDING') return;
  if (tx.external_reference && tx.external_reference !== payment.id) throw new Error(`Campay reference mismatch for payment ${payment.id}`);
  const paid = tx.status === 'SUCCESSFUL';
  if (paid && Number(tx.amount) < payment.amount) {
    await payment.update({ problem: `Montant reçu inattendu : ${tx.amount}` });
    console.error(`Payment ${payment.id}: received ${tx.amount} instead of ${payment.amount}`);
    return;
  }
  const notices = await sequelize.transaction(async (transaction) => {
    const [mine] = await Payment.update(
      paid ? { status: 'paid', paidAt: new Date(), problem: null } : { status: 'failed', problem: tx.reason || 'Paiement refusé ou non confirmé' },
      { where: { id: payment.id, status: 'pending' }, transaction }
    );
    if (!mine || !paid) return [];
    if (payment.kind === 'subscription') {
      const current = await Subscription.findOne({ where: { userId: payment.userId, status: 'active' }, order: [['startedAt', 'DESC']], transaction, lock: transaction.LOCK.UPDATE });
      const from = current?.plan === payment.plan && current.expiresAt > new Date() ? new Date(current.expiresAt) : new Date();
      from.setMonth(from.getMonth() + 1);
      await Subscription.update({ status: 'cancelled' }, { where: { userId: payment.userId, status: 'active' }, transaction });
      await Subscription.create({ userId: payment.userId, plan: payment.plan, price: payment.amount, status: 'active', expiresAt: from }, { transaction });
      return [[payment.userId, 'Abonnement actif', `Votre abonnement est actif jusqu’au ${from.toLocaleDateString('fr-FR')}.`]];
    }
    const booking = await Booking.findByPk(payment.bookingId, { transaction, lock: transaction.LOCK.UPDATE });
    if (booking.status !== 'pending') { // paid after the time ran out: the slot may be gone
      await payment.reload({ transaction });
      await giveBack(booking, transaction);
      return [[booking.customerId, 'Paiement reçu trop tard', 'La réservation avait expiré. Vos 500 CFA vous seront rendus.']];
    }
    await booking.update({ feeStatus: 'held', expiresAt: null, status: autoApprove() ? 'confirmed' : 'pending' }, { transaction });
    return [
      [booking.customerId, autoApprove() ? 'Réservation confirmée' : 'Paiement reçu', autoApprove() ? 'Votre créneau est réservé.' : 'Le prestataire doit encore accepter votre demande.', booking.id],
      [booking.technicianId, autoApprove() ? 'Nouvelle réservation confirmée' : 'Nouvelle demande de réservation', 'Le client a payé les frais de réservation.', booking.id],
    ];
  });
  for (const [userId, title, message, id] of notices) await createNotification(userId, title, message, 'booking', id || null);
}

/** Asks Campay where a payment stands. */
exports.refresh = async (payment) => {
  if (payment.status === 'pending' && payment.providerRef) {
    try {
      await apply(payment, await campay.transaction(payment.providerRef));
    } catch (error) {
      if (!(error instanceof campay.CampayError)) throw error; // Campay is down: stay pending
    }
  }
  return payment.reload();
};

/** The webhook is only a hint: the truth is read back from Campay. */
exports.webhook = async ({ reference, external_reference: id }) => {
  if (!reference) return;
  let payment = await Payment.findOne({ where: { providerRef: String(reference) } });
  if (!payment && /^[0-9a-f-]{36}$/i.test(id || '')) {
    payment = await Payment.findOne({ where: { id, providerRef: null, status: 'pending' } });
    if (!payment) return;
    const tx = await campay.transaction(String(reference));
    if (tx.external_reference !== payment.id) return;
    await payment.update({ providerRef: String(reference) });
  }
  if (payment) await exports.refresh(payment);
};

/** Runs every minute: late answers, unpaid bookings, requests nobody accepted, reminders.
 * Each step claims its rows, so two servers may run it at the same time. */
exports.sweep = async () => {
  for (const payment of await Payment.findAll({ where: { status: 'pending', providerRef: { [Op.ne]: null } }, limit: 200 })) await exports.refresh(payment);
  // the prompt never reached Campay, or its answer was lost and no webhook came
  await Payment.update({ status: 'failed', problem: 'Sans réponse de Campay' }, { where: { status: 'pending', providerRef: null, createdAt: { [Op.lt]: new Date(Date.now() - hours(24)) } } });

  const late = await Booking.findAll({
    where: { status: 'pending', [Op.or]: [{ feeStatus: 'unpaid', expiresAt: { [Op.lt]: new Date() } }, { feeStatus: 'held', dateTime: { [Op.lt]: nowWallClock() } }] }, limit: 200,
  });
  for (const booking of late) {
    const ended = await sequelize.transaction(async (transaction) => {
      const [mine] = await Booking.update({ status: 'cancelled' }, { where: { id: booking.id, status: 'pending', feeStatus: booking.feeStatus }, transaction });
      if (mine) await exports.settle(booking, 'expired', transaction);
      return mine;
    });
    if (ended && booking.feeStatus === 'refund_due') await createNotification(booking.customerId, 'Demande expirée', 'Le prestataire n’a pas répondu. Vos 500 CFA vous seront rendus.', 'booking', booking.id);
  }

  const now = nowWallClock();
  const soon = await Booking.findAll({
    where: { status: 'confirmed', reminderSentAt: null, dateTime: { [Op.between]: [now, new Date(now.getTime() + hours(24))] } },
    include: [{ model: Service, as: 'service', attributes: ['name'] }], limit: 200,
  });
  for (const booking of soon) {
    const [mine] = await Booking.update({ reminderSentAt: new Date() }, { where: { id: booking.id, reminderSentAt: null } });
    if (!mine) continue;
    const at = booking.dateTime.toISOString().slice(11, 16);
    const day = booking.dateTime.getUTCDate() === now.getUTCDate() ? 'aujourd’hui' : 'demain';
    for (const userId of [booking.customerId, booking.technicianId]) await createNotification(userId, 'Rendez-vous bientôt', `« ${booking.service.name} » ${day} à ${at}.`, 'reminder', booking.id);
  }
};

/** A provider's money: what can be asked for now, and what is still in the 24 h dispute period or contested. */
exports.balance = async (userId, transaction) => {
  const entries = await LedgerEntry.findAll({ where: { userId }, order: [['createdAt', 'DESC'], ['id', 'DESC']], transaction });
  const contested = new Set((await Dispute.findAll({ where: { status: 'open', bookingId: entries.filter((e) => e.kind === 'fee_share').map((e) => e.sourceId) }, attributes: ['bookingId'], transaction })).map((d) => d.bookingId));
  const now = new Date();
  let available = 0;
  let waiting = 0;
  for (const e of entries) {
    if (e.amount > 0 && (e.availableAt > now || (e.kind === 'fee_share' && contested.has(e.sourceId)))) waiting += e.amount;
    else available += e.amount;
  }
  return { available, waiting, entries };
};

exports.requestPayout = async ({ userId, phone }) => {
  const number = phoneOf(phone);
  return sequelize.transaction(async (transaction) => {
    await sequelize.query('SELECT pg_advisory_xact_lock(4244, :userId)', { replacements: { userId }, transaction });
    const { available } = await exports.balance(userId, transaction);
    if (available < MIN_PAYOUT) throw new BookingError(409, `Le versement est possible à partir de ${MIN_PAYOUT} CFA`);
    const payout = await Payout.create({ userId, amount: available, phone: number }, { transaction });
    await LedgerEntry.create({ userId, amount: -available, kind: 'payout', sourceId: payout.id, availableAt: new Date() }, { transaction });
    return payout;
  });
};

/** Sends money out after the row has been claimed ('refunding' or 'sending'), so it can only be sent once. */
exports.sendRefund = async (id) => {
  const payment = await Payment.findByPk(id);
  try {
    const answer = await campay.withdraw({ amount: payment.amount, phone: payment.phone, description: 'BeautyConnect - remboursement', reference: `refund-${payment.id}` });
    await payment.update({ refundRef: answer.reference, problem: 'Envoyé, en attente de Campay' });
  } catch (error) {
    if (!(error instanceof campay.CampayError)) throw error;
    await payment.update(error.refused ? { status: 'refund_due', problem: error.message } : { problem: `${error.message}. Vérifiez dans Campay avant toute autre action.` });
  }
};
exports.sendPayout = async (id) => {
  const payout = await Payout.findByPk(id);
  try {
    const answer = await campay.withdraw({ amount: payout.amount, phone: payout.phone, description: 'BeautyConnect - versement', reference: `payout-${payout.id}` });
    await payout.update({ providerRef: answer.reference, problem: 'Envoyé, en attente de Campay' });
  } catch (error) {
    if (!(error instanceof campay.CampayError)) throw error;
    await payout.update(error.refused ? { status: 'requested', problem: error.message } : { problem: `${error.message}. Vérifiez dans Campay avant toute autre action.` });
  }
};

exports.refundDone = async (payment, transaction) => {
  await payment.update({ status: 'refunded', problem: null }, { transaction });
  if (payment.bookingId) await Booking.update({ feeStatus: 'refunded' }, { where: { id: payment.bookingId }, transaction });
};
exports.refusePayout = async (payout, transaction) => {
  await payout.update({ status: 'refused' }, { transaction });
  await LedgerEntry.create({ userId: payout.userId, amount: payout.amount, kind: 'payout_reversal', sourceId: payout.id, availableAt: new Date() }, { transaction });
};

/** Reads back transfers that were sent: Campay can still fail them afterwards. */
exports.sweepTransfers = async () => {
  for (const payment of await Payment.findAll({ where: { status: 'refunding', refundRef: { [Op.ne]: null } }, limit: 100 })) {
    const tx = await campay.transaction(payment.refundRef).catch(() => null);
    if (tx?.status === 'SUCCESSFUL') {
      await sequelize.transaction((t) => exports.refundDone(payment, t));
      await createNotification(payment.userId, 'Remboursement envoyé', `${payment.amount} CFA ont été envoyés au ${payment.phone}.`, 'booking', payment.bookingId);
    } else if (tx?.status === 'FAILED') await payment.update({ status: 'refund_due', refundRef: null, problem: tx.reason || 'Refusé par l’opérateur' });
  }
  for (const payout of await Payout.findAll({ where: { status: 'sending', providerRef: { [Op.ne]: null } }, limit: 100 })) {
    const tx = await campay.transaction(payout.providerRef).catch(() => null);
    if (tx?.status === 'SUCCESSFUL') {
      await payout.update({ status: 'paid', problem: null });
      await createNotification(payout.userId, 'Versement envoyé', `${payout.amount} CFA ont été envoyés au ${payout.phone}.`, 'booking', null);
    } else if (tx?.status === 'FAILED') await payout.update({ status: 'requested', providerRef: null, problem: tx.reason || 'Refusé par l’opérateur' });
  }
};

/** The customer was right: the provider loses the share and the fee goes back. */
exports.refundAfterDispute = async (booking, transaction) => {
  if (booking.feeStatus !== 'settled') return;
  await LedgerEntry.create({ userId: booking.technicianId, amount: -PROVIDER_SHARE, kind: 'fee_share_reversal', sourceId: booking.id, availableAt: new Date() }, { transaction });
  await giveBack(booking, transaction);
};
