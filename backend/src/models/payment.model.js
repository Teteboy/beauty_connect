const { Op } = require('sequelize');

// Money asked from a customer (booking fee) or a provider (subscription)
module.exports = (sequelize, DataTypes) => {
  const Payment = sequelize.define('Payment', {
    id: { type: DataTypes.UUID, defaultValue: DataTypes.UUIDV4, primaryKey: true },
    userId: { type: DataTypes.INTEGER, allowNull: false, references: { model: 'Users', key: 'id' } },
    bookingId: { type: DataTypes.UUID, allowNull: true, references: { model: 'Bookings', key: 'id' } },
    kind: { type: DataTypes.STRING(20), allowNull: false, validate: { isIn: [['booking_fee', 'subscription']] } },
    plan: { type: DataTypes.STRING(20), allowNull: true },
    amount: { type: DataTypes.INTEGER, allowNull: false },
    phone: { type: DataTypes.STRING(20), allowNull: false },
    // pending → paid | failed; paid → refund_due → refunding → refunded
    status: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'pending' },
    providerRef: { type: DataTypes.STRING, allowNull: true, unique: true },
    refundRef: { type: DataTypes.STRING, allowNull: true },
    problem: { type: DataTypes.TEXT, allowNull: true },
    paidAt: { type: DataTypes.DATE, allowNull: true },
  }, {
    // one payment at a time for a booking
    indexes: [{ name: 'one_live_payment_per_booking', unique: true, fields: ['bookingId'], where: { status: { [Op.ne]: 'failed' } } }],
  });
  Payment.associate = (models) => {
    Payment.belongsTo(models.User, { foreignKey: 'userId', as: 'user' });
    Payment.belongsTo(models.Booking, { foreignKey: 'bookingId', as: 'booking' });
  };
  return Payment;
};
