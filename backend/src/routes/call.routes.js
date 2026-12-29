const express = require('express');
const crypto = require('crypto');
const { Booking } = require('../models');
const auth = require('../middleware/auth.middleware');

const router = express.Router();

// A private video room for the two people of a confirmed booking, on the Jitsi server set in VIDEO_BASE_URL
router.get('/booking/:id', auth, async (req, res) => {
  if (!process.env.VIDEO_BASE_URL) return res.status(501).json({ message: 'Les appels vidéo ne sont pas encore disponibles' });
  const booking = await Booking.findByPk(req.params.id);
  if (!booking || ![booking.customerId, booking.technicianId].includes(req.user.id)) return res.status(404).json({ message: 'Réservation introuvable' });
  if (booking.status !== 'confirmed') return res.status(409).json({ message: 'L’appel est possible quand la réservation est confirmée' });
  const room = crypto.createHmac('sha256', process.env.JWT_SECRET).update(`room:${booking.id}`).digest('hex').slice(0, 32);
  res.json({ url: `${process.env.VIDEO_BASE_URL.replace(/\/$/, '')}/BeautyConnect-${room}` });
});

module.exports = router;
