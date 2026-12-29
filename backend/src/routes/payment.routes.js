const express = require('express');
const { Payment, Payout } = require('../models');
const auth = require('../middleware/auth.middleware');
const money = require('../services/money');
const campay = require('../utils/campay');
const rules = require('../middleware/rules.middleware');

const router = express.Router();
const view = (p) => ({ id: p.id, kind: p.kind, bookingId: p.bookingId, plan: p.plan, amount: p.amount, phone: p.phone, status: p.status, problem: p.status === 'failed' ? p.problem : null, createdAt: p.createdAt });

router.get('/config', (req, res) => res.json({
  enabled: campay.enabled(), fee: money.FEE, freeCancelHours: money.FREE_CANCEL_H, payWithinMinutes: money.PAY_WITHIN_MIN, minPayout: money.MIN_PAYOUT, plans: money.PLANS,
}));

// Campay calls this with GET or POST. Nothing in it is trusted.
router.all('/campay', rules(async (req, res) => {
  await money.webhook({ ...req.query, ...(req.body || {}) });
  res.json({ received: true });
}));

router.post('/booking-fee', auth, rules(async (req, res) => {
  res.status(201).json({ payment: view(await money.payBookingFee({ bookingId: req.body.bookingId, userId: req.user.id, phone: req.body.phone })) });
}));

router.get('/', auth, async (req, res) => {
  const payments = await Payment.findAll({ where: { userId: req.user.id }, order: [['createdAt', 'DESC']], limit: 100 });
  res.json({ payments: payments.map(view) });
});

router.get('/earnings', auth, async (req, res) => {
  const { available, waiting, entries } = await money.balance(req.user.id);
  const payouts = await Payout.findAll({ where: { userId: req.user.id }, order: [['createdAt', 'DESC']], limit: 50 });
  res.json({
    available, waiting, minPayout: money.MIN_PAYOUT,
    entries: entries.slice(0, 100).map((e) => ({ id: e.id, amount: e.amount, kind: e.kind, sourceId: e.sourceId, availableAt: e.availableAt, createdAt: e.createdAt })),
    payouts: payouts.map((p) => ({ id: p.id, amount: p.amount, phone: p.phone, status: p.status, createdAt: p.createdAt })),
  });
});

router.post('/payouts', auth, rules(async (req, res) => {
  const payout = await money.requestPayout({ userId: req.user.id, phone: req.body.phone });
  res.status(201).json({ payout: { id: payout.id, amount: payout.amount, status: payout.status } });
}));

router.get('/:id', auth, async (req, res) => {
  const payment = await Payment.findOne({ where: { id: req.params.id, userId: req.user.id } });
  if (!payment) return res.status(404).json({ message: 'Paiement introuvable' });
  res.json({ payment: view(await money.refresh(payment)) });
});

module.exports = router;
