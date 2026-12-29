const express = require('express');
const router = express.Router();
const { Op } = require('sequelize');
const { Subscription } = require('../models');
const auth = require('../middleware/auth.middleware');

const { PLANS, paySubscription } = require('../services/money');
const rules = require('../middleware/rules.middleware');

router.get('/mine', auth, async (req, res) => {
  const sub = await Subscription.findOne({
    where: { userId: req.user.id, status: 'active', [Op.or]: [{ expiresAt: null }, { expiresAt: { [Op.gt]: new Date() } }] },
    order: [['startedAt', 'DESC']]
  });
  res.json({ subscription: sub, plans: PLANS });
});

// The free plan starts at once; the others when their payment is confirmed
router.post('/', auth, rules(async (req, res) => {
  const plan = String(req.body.plan || 'basic').toLowerCase();
  if (!Object.hasOwn(PLANS, plan)) return res.status(400).json({ message: 'Plan inconnu' });
  if (PLANS[plan] > 0) {
    const payment = await paySubscription({ userId: req.user.id, plan, phone: req.body.phone });
    return res.status(202).json({ payment: { id: payment.id, status: payment.status, amount: payment.amount } });
  }
  await Subscription.update({ status: 'cancelled' }, { where: { userId: req.user.id, status: 'active' } });
  res.status(201).json({ subscription: await Subscription.create({ userId: req.user.id, plan, price: 0, status: 'active' }) });
}));

router.post('/cancel', auth, async (req, res) => {
  await Subscription.update({ status: 'cancelled' },
    { where: { userId: req.user.id, status: 'active' } });
  res.json({ message: 'Abonnement résilié' });
});

module.exports = router;
