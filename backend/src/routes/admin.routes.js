const express = require('express');
const { documentPath } = require('../utils/identity');
const router = express.Router();
const { User, Booking, Service, Review, Verification, ContactRequest, Payment, Payout, Dispute, LedgerEntry } = require('../models');
const { Op } = require('sequelize');
const sections = require('../services/admin.sections');
const { BookingError } = require('../services/booking.rules');
const { ownUser } = require('../utils/public-user');
const auth = require('../middleware/auth.middleware');
const admin = require('../middleware/admin.middleware');

router.use(auth, admin);

// An identity document: only here, never at a public address
router.get('/documents/:name', (req, res) => {
  const file = documentPath(req.params.name);
  if (!file) return res.status(404).json({ message: 'Pièce introuvable' });
  res.set({ 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
  return res.sendFile(file, { cacheControl: false });
});

// Vue d'ensemble du tableau de bord
router.get('/overview', async (req, res) => {
  const today = new Date(Date.now() + 3600000);
  const from = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth(), today.getUTCDate() - 6) - 3600000);
  const [users, technicians, services, bookings, pendingVerifications, openRequests, recent,
    openDisputes, refundsDue, payoutsDue, collected, owedToProviders] =
    await Promise.all([
      User.count({ where: { isDeleted: false } }), User.count({ where: { role: 'technician', isDeleted: false } }),
      Service.count(), Booking.count(),
      Verification.count({ where: { status: 'pending' } }),
      ContactRequest.count({ where: { handledAt: null } }),
      Booking.findAll({ where: { createdAt: { [Op.gte]: from } }, attributes: ['createdAt'], raw: true }),
      Dispute.count({ where: { status: 'open' } }),
      Payment.count({ where: { status: 'refund_due' } }),
      Payout.count({ where: { status: 'requested' } }),
      Payment.sum('amount', { where: { status: ['paid', 'refund_due', 'refunding'] } }),
      // balances, plus payouts asked for that have not left yet
      Promise.all([LedgerEntry.sum('amount'), Payout.sum('amount', { where: { status: ['requested', 'sending'] } })]).then(([a, b]) => (a || 0) + (b || 0)),
    ]);
  const revenue = await Booking.sum('price', { where: { status: { [Op.in]: ['confirmed', 'completed'] } } });
  // bookings received on each of the last 7 days (Cameroon time)
  const week = Array.from({ length: 7 }, (_, i) => ({ day: new Date(from.getTime() + i * 86400000 + 3600000).toISOString().slice(0, 10), total: 0 }));
  for (const b of recent) {
    const day = week.find((d) => d.day === new Date(b.createdAt.getTime() + 3600000).toISOString().slice(0, 10));
    if (day) day.total += 1;
  }
  res.json({ users, technicians, services, bookings, pendingVerifications, openRequests, openDisputes, refundsDue, payoutsDue, collected: collected || 0, owedToProviders, week, bookedValue: Number(revenue || 0), revenue: Number(revenue || 0) });
});

router.get('/users', async (req, res) => {
  const { role, search } = req.query;
  const where = {};
  if (role) where.role = role;
  if (search) {
    where[Op.or] = [
      { firstName: { [Op.iLike]: `%${search}%` } },
      { lastName: { [Op.iLike]: `%${search}%` } },
      { email: { [Op.iLike]: `%${search}%` } },
    ];
  }
  const users = await User.findAll({
    where,
    attributes: { exclude: ['password', 'resetToken', 'resetTokenExpiry', 'tokenVersion'] },
    order: [['createdAt', 'DESC']], limit: 200
  });
  res.json({ users });
});

router.put('/users/:id/verify', async (req, res) => {
  const user = await User.findByPk(req.params.id);
  if (!user) return res.status(404).json({ message: 'Not found' });
  await user.update({ isVerified: req.body.isVerified !== false });
  res.json({ user: ownUser(user) });
});

router.get('/verifications', async (req, res) => {
  const rows = await Verification.findAll({
    include: [{ model: User, as: 'user',
      attributes: ['id', 'firstName', 'lastName', 'email', 'phone', 'location'] }],
    order: [['createdAt', 'DESC']]
  });
  res.json({ verifications: rows });
});

router.put('/verifications/:id', async (req, res) => {
  const v = await Verification.findByPk(req.params.id);
  if (!v) return res.status(404).json({ message: 'Not found' });
  const { status } = req.body;
  if (!['approved', 'rejected'].includes(status)) return res.status(400).json({ message: 'Status must be approved or rejected' });
  await v.update({ status, reviewedById: req.user.id, reviewedAt: new Date(), notes: req.body.notes || v.notes });
  await User.update({ isVerified: status === 'approved' }, { where: { id: v.userId } });
  res.json({ verification: v });
});

router.get('/bookings', async (req, res) => {
  const { status } = req.query;
  const where = status ? { status } : {};
  const bookings = await Booking.findAll({
    where,
    include: [
      { model: User, as: 'customer', attributes: ['id', 'firstName', 'lastName'] },
      { model: User, as: 'technician', attributes: ['id', 'firstName', 'lastName'] },
      { model: Service, as: 'service', attributes: ['id', 'name', 'price'] },
    ],
    order: [['dateTime', 'DESC']], limit: 200
  });
  res.json({ bookings });
});

// Lists of the dashboard: /admin/{section}, one record, and a decision on it
const known = (req, res, next) => (sections.has(req.params.section) ? next() : res.status(404).json({ message: 'Not found' }));

router.get('/:section', known, async (req, res) => {
  res.json({ data: await sections.list(req.params.section) });
});

router.get('/:section/:id', known, async (req, res) => {
  const data = await sections.get(req.params.section, req.params.id);
  if (!data) return res.status(404).json({ message: 'Not found' });
  res.json({ data });
});

router.patch('/:section/:id', known, async (req, res) => {
  const reason = String(req.body.reason || '').trim();
  const decision = String(req.body.decision || '');
  if (reason.length < 3) return res.status(400).json({ message: 'Un motif est obligatoire' });
  try {
    res.json({ data: await sections.decide(req.params.section, req.params.id, { admin: req.user, decision, reason }) });
  } catch (error) {
    if (error instanceof BookingError) return res.status(error.status).json({ message: error.message });
    throw error;
  }
});

module.exports = router;
