// A customer contesting a booking; the provider answers and an administrator decides
module.exports = (sequelize, DataTypes) => {
  const Dispute = sequelize.define('Dispute', {
    id: { type: DataTypes.INTEGER, autoIncrement: true, primaryKey: true },
    bookingId: { type: DataTypes.UUID, allowNull: false, unique: true, references: { model: 'Bookings', key: 'id' } },
    openedById: { type: DataTypes.INTEGER, allowNull: false, references: { model: 'Users', key: 'id' } },
    category: { type: DataTypes.STRING(30), allowNull: false },
    statement: { type: DataTypes.TEXT, allowNull: false },
    answer: { type: DataTypes.TEXT, allowNull: true },
    answeredAt: { type: DataTypes.DATE, allowNull: true },
    status: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'open' }, // open → customer | provider (who was right)
    resolution: { type: DataTypes.TEXT, allowNull: true },
    resolvedAt: { type: DataTypes.DATE, allowNull: true },
  });
  Dispute.associate = (models) => {
    Dispute.belongsTo(models.Booking, { foreignKey: 'bookingId', as: 'booking' });
    Dispute.belongsTo(models.User, { foreignKey: 'openedById', as: 'openedBy' });
  };
  return Dispute;
};
