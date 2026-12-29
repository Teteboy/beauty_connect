// What the platform owes a provider: positive when earned, negative when paid out. Rows are only ever added.
module.exports = (sequelize, DataTypes) => {
  const LedgerEntry = sequelize.define('LedgerEntry', {
    id: { type: DataTypes.INTEGER, autoIncrement: true, primaryKey: true },
    userId: { type: DataTypes.INTEGER, allowNull: false, references: { model: 'Users', key: 'id' } },
    amount: { type: DataTypes.INTEGER, allowNull: false },
    kind: { type: DataTypes.STRING(20), allowNull: false }, // fee_share, fee_share_reversal, payout, payout_reversal
    sourceId: { type: DataTypes.UUID, allowNull: false }, // the booking or the payout
    availableAt: { type: DataTypes.DATE, allowNull: false },
  }, { updatedAt: false, indexes: [{ unique: true, fields: ['kind', 'sourceId'] }, { fields: ['userId'] }] });
  LedgerEntry.associate = (models) => { LedgerEntry.belongsTo(models.User, { foreignKey: 'userId', as: 'user' }); };
  return LedgerEntry;
};
