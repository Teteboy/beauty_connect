const { Op } = require('sequelize');
const { Availability, Booking, Service, sequelize } = require('../models');
const { nowWallClock } = require('../utils/wall-clock');

class BookingError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}
exports.BookingError = BookingError;

const DEFAULT_HOURS = ['09:00', '19:00']; // when the provider has not set opening hours
const LONGEST_SERVICE_MIN = 24 * 60;
const SLOT_MIN = 30;
const minutes = (hhmm) => {
  const m = /^(\d{1,2}):(\d{2})$/.exec(String(hhmm));
  return m ? Number(m[1]) * 60 + Number(m[2]) : null;
};

/** What each side may do. "completed" and "cancelled" are final. */
const TRANSITIONS = {
  pending: { confirmed: ['technician'], cancelled: ['customer', 'technician'] },
  confirmed: { completed: ['technician'], cancelled: ['customer', 'technician'] },
};
exports.assertTransition = (booking, to, actor) => {
  // the one way a provider may end a confirmed booking: the customer did not come
  if (actor.noShow && to === 'cancelled' && booking.status === 'confirmed' && actor.side === 'technician') {
    if (booking.dateTime > nowWallClock()) throw new BookingError(409, 'Une absence se signale après l’heure du rendez-vous');
    return;
  }
  if (booking.feeStatus === 'unpaid' && to === 'confirmed') throw new BookingError(409, 'Le client n’a pas encore payé les frais de réservation');
  const allowed = TRANSITIONS[booking.status]?.[to];
  if (!allowed) throw new BookingError(409, 'Ce changement de statut n’est pas possible');
  if (actor.role !== 'admin' && !allowed.includes(actor.side)) throw new BookingError(403, 'Vous ne pouvez pas faire ce changement');
  if (to === 'completed' && booking.dateTime > nowWallClock()) throw new BookingError(409, 'Une réservation ne peut pas être terminée avant son début');
};

/** The opening minutes of that day (four times, sorted, mean a break between the middle two), or null when closed. Providers who set no hours get the default ones. */
async function openingHours(technicianId, date, transaction) {
  const days = await Availability.findAll({ where: { userId: technicianId }, transaction });
  const day = days.find((d) => d.dayOfWeek === date.getUTCDay());
  if (days.length && !day?.isEnabled) return null;
  const [open, close] = day?.slots?.length >= 2 ? [day.slots[0], day.slots[day.slots.length - 1]] : DEFAULT_HOURS;
  if (minutes(open) === null || minutes(close) === null) return null;
  const pause = day?.slots?.length === 4 ? day.slots.slice(1, 3).map(minutes) : null;
  return { open, close, from: minutes(open), to: minutes(close), duringPause: (start, end) => !!pause && start < pause[1] && end > pause[0] };
}

/** Bookings that hold time between `start` and `end`, as [start, end] in milliseconds. */
async function busyTimes(technicianId, start, end, { exceptId, transaction } = {}) {
  const rows = await Booking.findAll({
    where: {
      technicianId,
      status: ['pending', 'confirmed'],
      dateTime: { [Op.lt]: new Date(end), [Op.gt]: new Date(start - LONGEST_SERVICE_MIN * 60000) },
      ...(exceptId ? { id: { [Op.ne]: exceptId } } : {}),
    },
    include: [{ model: Service, as: 'service', attributes: ['durationMinutes'] }],
    transaction,
  });
  return rows
    .map((b) => [b.dateTime.getTime(), b.dateTime.getTime() + (b.service?.durationMinutes || 60) * 60000])
    .filter(([, busyEnd]) => busyEnd > start);
}

/** Start times still free on a day ("2026-01-05"), every half hour. */
exports.freeSlots = async (service, day) => {
  const date = new Date(`${day}T00:00:00Z`);
  if (Number.isNaN(date.getTime())) throw new BookingError(400, 'Date invalide');
  const hours = await openingHours(service.technicianId, date);
  if (!hours) return [];
  const midnight = date.getTime();
  const busy = await busyTimes(service.technicianId, midnight, midnight + 24 * 3600000);
  const now = nowWallClock().getTime();
  const slots = [];
  for (let m = hours.from; m + service.durationMinutes <= hours.to; m += SLOT_MIN) {
    const start = midnight + m * 60000;
    const end = start + service.durationMinutes * 60000;
    if (start <= now || hours.duringPause(m, m + service.durationMinutes) || busy.some(([a, b]) => a < end && b > start)) continue;
    slots.push(`${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`);
  }
  return slots;
};

/**
 * Runs `save` only if the provider is open and free at that time. Requests for one provider wait for each other, so two
 * customers asking for the same slot at the same moment cannot both get it.
 */
exports.withFreeSlot = ({ service, dateTime, exceptId }, save) => sequelize.transaction(async (transaction) => {
  if (Number.isNaN(dateTime.getTime())) throw new BookingError(400, 'Date invalide');
  if (dateTime <= nowWallClock()) throw new BookingError(400, 'Choisissez un horaire à venir');
  const { technicianId, durationMinutes } = service;
  await sequelize.query('SELECT pg_advisory_xact_lock(4242, :technicianId)', { replacements: { technicianId }, transaction });

  const hours = await openingHours(technicianId, dateTime, transaction);
  if (!hours) throw new BookingError(409, 'Le prestataire est fermé ce jour-là');
  const startMin = dateTime.getUTCHours() * 60 + dateTime.getUTCMinutes();
  if (startMin < hours.from || startMin + durationMinutes > hours.to) {
    throw new BookingError(409, `Le prestataire est ouvert de ${hours.open} à ${hours.close} et la prestation dure ${durationMinutes} minutes`);
  }
  if (hours.duringPause(startMin, startMin + durationMinutes)) throw new BookingError(409, 'Le prestataire est en pause à cette heure');
  const start = dateTime.getTime();
  const busy = await busyTimes(technicianId, start, start + durationMinutes * 60000, { exceptId, transaction });
  if (busy.length) throw new BookingError(409, 'Cet horaire est déjà réservé : choisissez-en un autre');
  return save(transaction);
});
