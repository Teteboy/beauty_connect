// A provider asking for their balance on their phone
module.exports = (sequelize, DataTypes) => {
  const Payout = sequelize.define('Payout', {
    id: { type: DataTypes.UUID, defaultValue: DataTypes.UUIDV4, primaryKey: true },
    userId: { type: DataTypes.INTEGER, allowNull: false, references: { model: 'Users', key: 'id' } },
    amount: { type: DataTypes.INTEGER, allowNull: false },
    phone: { type: DataTypes.STRING(20), allowNull: false },
    status: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'requested' }, // requested → sending → paid; or refused
    providerRef: { type: DataTypes.STRING, allowNull: true },
    problem: { type: DataTypes.TEXT, allowNull: true },
  });
  Payout.associate = (models) => { Payout.belongsTo(models.User, { foreignKey: 'userId', as: 'user' }); };
  return Payout;
};
