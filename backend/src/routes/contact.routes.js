const express = require('express');
const { check } = require('express-validator');
const { ContactRequest } = require('../models');
const { contactLimiter } = require('../middleware/rate-limit.middleware');
const validationMiddleware = require('../middleware/validation.middleware');
const { sendMail } = require('../utils/mailer');

const router = express.Router();

// Message from the website's contact form
router.post('/', contactLimiter, [
  check('name', 'Name is required').trim().isLength({ min: 1, max: 120 }),
  check('contact', 'E-mail or phone is required').trim().isLength({ min: 5, max: 160 }),
  check('subject', 'Subject is required').trim().isLength({ min: 1, max: 200 }),
  check('message', 'Message is required').trim().isLength({ min: 1, max: 5000 }),
  validationMiddleware,
], async (req, res) => {
  const { name, contact, subject, message } = req.body;
  const request = await ContactRequest.create({ name, contact, subject, message });
  if (process.env.CONTACT_EMAIL) {
    await sendMail({
      to: process.env.CONTACT_EMAIL,
      subject: `Contact BeautyConnect — ${subject.replace(/[\r\n]+/g, ' ')}`,
      text: `${name} (${contact})\n\n${message}`,
    });
  }
  res.status(201).json({ id: request.id, message: 'Message received' });
});

module.exports = router;
