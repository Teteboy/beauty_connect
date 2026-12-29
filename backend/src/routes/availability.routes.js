const express = require('express');
const router = express.Router();
const { Availability, Service } = require('../models');
const { freeSlots, BookingError } = require('../services/booking.rules');
const auth = require('../middleware/auth.middleware');

// Mes disponibilités (prestataire)
router.get('/me', auth, async (req, res) => {
  const days = await Availability.findAll({ where: { userId: req.user.id }, order: [['dayOfWeek', 'ASC']] });
  res.json({ availability: days });
});

// Remplacer mes disponibilités : { days: [{dayOfWeek, isEnabled, slots[]}] }
router.put('/me', auth, async (req, res) => {
  try {
    const days = Array.isArray(req.body.days) ? req.body.days : [];
    for (const d of days) {
      const dayOfWeek = parseInt(d.dayOfWeek, 10);
      if (Number.isNaN(dayOfWeek) || dayOfWeek < 0 || dayOfWeek > 6) continue;
      await Availability.upsert({
        userId: req.user.id,
        dayOfWeek,
        isEnabled: !!d.isEnabled,
        slots: Array.isArray(d.slots) ? d.slots.map(String).filter((t) => /^([01]\d|2[0-3]):[0-5]\d$/.test(t)).sort() : [],
      });
    }
    const updated = await Availability.findAll({ where: { userId: req.user.id }, order: [['dayOfWeek', 'ASC']] });
    res.json({ availability: updated });
  } catch (e) {
    console.error(e);
    res.status(500).json({ message: 'Server error' });
  }
});

// Créneaux encore libres : /:technicianId/slots?serviceId=1&date=2026-01-05
router.get('/:technicianId/slots', async (req, res) => {
  const { serviceId, date } = req.query;
  if (!/^\d+$/.test(serviceId || '') || !/^\d{4}-\d{2}-\d{2}$/.test(date || '')) {
    return res.status(400).json({ message: 'serviceId and date (YYYY-MM-DD) are required' });
  }
  const service = await Service.findOne({ where: { id: serviceId, technicianId: req.params.technicianId, isAvailable: true, moderation: 'published' } });
  if (!service) return res.status(404).json({ message: 'Service not found' });
  try {
    res.json({ date, durationMinutes: service.durationMinutes, slots: await freeSlots(service, date) });
  } catch (error) {
    if (error instanceof BookingError) return res.status(error.status).json({ message: error.message });
    throw error;
  }
});

// Disponibilités publiques d'un prestataire (créneaux affichés à la réservation)
router.get('/:technicianId', async (req, res) => {
  const days = await Availability.findAll({
    where: { userId: req.params.technicianId, isEnabled: true },
    order: [['dayOfWeek', 'ASC']]
  });
  res.json({ availability: days });
});

module.exports = router;
