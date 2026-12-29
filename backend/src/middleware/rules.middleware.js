const { BookingError } = require('../services/booking.rules');

/** Turns a broken rule into its own status and message; anything else goes to the error handler. */
module.exports = (handler) => async (req, res, next) => {
  try {
    await handler(req, res, next);
  } catch (error) {
    if (error instanceof BookingError) return res.status(error.status).json({ message: error.message });
    next(error);
  }
};
