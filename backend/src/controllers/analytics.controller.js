const { Op } = require('sequelize');
const { Booking, Review, Service } = require('../models');
const { nowWallClock } = require('../utils/wall-clock');

const DAYS = { week: 7, month: 30, quarter: 90, year: 365 };

// A provider's activity over a period
exports.getAnalytics = async (req, res) => {
  try {
    const period = Object.hasOwn(DAYS, req.query.period) ? req.query.period : 'month';
    const technicianId = req.user.id;
    const to = nowWallClock();
    const from = new Date(to.getTime() - DAYS[period] * 24 * 3600 * 1000);
    const [bookings, reviews] = await Promise.all([
      Booking.findAll({
        where: { technicianId, dateTime: { [Op.between]: [from, to] } },
        include: [{ model: Service, as: 'service', attributes: ['id', 'name'] }],
      }),
      Review.findAll({ where: { technicianId, createdAt: { [Op.gte]: new Date(Date.now() - DAYS[period] * 24 * 3600 * 1000) } }, attributes: ['rating'] }),
    ]);

    const byStatus = { pending: 0, confirmed: 0, completed: 0, cancelled: 0 };
    const services = new Map();
    let revenue = 0;
    for (const b of bookings) {
      byStatus[b.status] += 1;
      if (b.status !== 'completed') continue;
      revenue += Number(b.price);
      const row = services.get(b.serviceId) || { id: b.serviceId, name: b.service?.name, bookings: 0, revenue: 0 };
      row.bookings += 1;
      row.revenue += Number(b.price);
      services.set(b.serviceId, row);
    }
    res.json({
      period, from, to,
      bookings: bookings.length, byStatus,
      customers: new Set(bookings.map((b) => b.customerId)).size,
      revenue, // completed bookings only
      ratingAvg: reviews.length ? reviews.reduce((sum, r) => sum + r.rating, 0) / reviews.length : null,
      reviews: reviews.length,
      topServices: [...services.values()].sort((a, b) => b.revenue - a.revenue).slice(0, 5),
    });
  } catch (error) {
    console.error('Analytics error:', error);
    res.status(500).json({ message: 'Server error while computing analytics' });
  }
};
