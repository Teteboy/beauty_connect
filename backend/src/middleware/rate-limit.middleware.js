const rateLimit = require('express-rate-limit');

// Counted per e-mail address and client, so that customers behind one mobile network do not block each other.
const perAccount = (options) => rateLimit({
  standardHeaders: true,
  legacyHeaders: false,
  validate: false,
  keyGenerator: (req) => `${req.ip}|${String(req.body?.email || '').toLowerCase()}`,
  message: { message: 'Too many attempts: try again later' },
  ...options,
});

exports.loginLimiter = perAccount({ windowMs: 15 * 60000, limit: 10, skipSuccessfulRequests: true });
exports.contactLimiter = rateLimit({
  windowMs: 60 * 60000, limit: 10, standardHeaders: true, legacyHeaders: false, validate: false,
  message: { message: 'Too many messages: try again later' },
});
exports.resetLimiter = perAccount({ windowMs: 60 * 60000, limit: 5 });
