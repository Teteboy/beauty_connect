const express = require('express');
const { Op } = require('sequelize');
const { Booking, Dispute, Service, User } = require('../models');
const auth = require('../middleware/auth.middleware');
const rules = require('../middleware/rules.middleware');
const { BookingError } = require('../services/booking.rules');
const { DISPUTE_H } = require('../services/money');
const { createNotification } = require('../utils/notification-helper');

const router = express.Router();
const CATEGORIES = ['not_done', 'not_as_described', 'behaviour', 'no_show_contested', 'other'];

const text = (value) => {
  const clean = String(value || '').trim();
  if (clean.length < 10 || clean.length > 3000) throw new BookingError(400, 'Décrivez la situation en 10 à 3000 caractères');
  return clean;
};

router.use(auth);

router.get('/', async (req, res) => {
  const disputes = await Dispute.findAll({
    include: [{
      model: Booking, as: 'booking', required: true, where: { [Op.or]: [{ customerId: req.user.id }, { technicianId: req.user.id }] },
      attributes: ['id', 'dateTime', 'customerId', 'technicianId'], include: [{ model: Service, as: 'service', attributes: ['id', 'name'] }, { model: User, as: 'technician', attributes: ['id', 'firstName', 'lastName'] }],
    }],
    order: [['createdAt', 'DESC']],
  });
  res.json({ disputes });
});

// The customer contests a booking marked as done or as a no-show, for 24 hours
router.post('/', rules(async (req, res) => {
  const { bookingId, category } = req.body;
  const booking = /^[0-9a-f-]{36}$/i.test(bookingId || '') ? await Booking.findOne({ where: { id: bookingId, customerId: req.user.id } }) : null;
  if (!booking) throw new BookingError(404, 'Réservation introuvable');
  if (!CATEGORIES.includes(category)) throw new BookingError(400, 'Choisissez un motif');
  const statement = text(req.body.statement);
  const ended = booking.status === 'completed' || booking.endedBy === 'no_show';
  if (!ended || !booking.completedAt) throw new BookingError(409, 'Seule une réservation terminée peut être contestée');
  if (Date.now() - booking.completedAt.getTime() > DISPUTE_H * 3600000) throw new BookingError(409, 'Le délai de 24 heures est passé');
  try {
    const dispute = await Dispute.create({ bookingId: booking.id, openedById: req.user.id, category, statement });
    await createNotification(booking.technicianId, 'Réservation contestée', 'Un client conteste une prestation. Donnez votre version.', 'booking', booking.id);
    res.status(201).json({ dispute });
  } catch (error) {
    if (error.name === 'SequelizeUniqueConstraintError') throw new BookingError(409, 'Cette réservation est déjà contestée');
    throw error;
  }
}));

router.put('/:id/answer', rules(async (req, res) => {
  const dispute = /^\d{1,9}$/.test(req.params.id) ? await Dispute.findByPk(req.params.id, { include: [{ model: Booking, as: 'booking' }] }) : null;
  if (!dispute || dispute.booking.technicianId !== req.user.id) throw new BookingError(404, 'Contestation introuvable');
  const [mine] = await Dispute.update({ answer: text(req.body.answer), answeredAt: new Date() }, { where: { id: dispute.id, status: 'open', answer: null } });
  if (!mine) throw new BookingError(409, 'Vous avez déjà répondu, ou une décision est prise');
  res.json({ dispute: await dispute.reload() });
}));

module.exports = router;
