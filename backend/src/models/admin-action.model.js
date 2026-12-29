// Who decided what, when and why. Rows are only ever added.
module.exports = (sequelize, DataTypes) => {
  const AdminAction = sequelize.define('AdminAction', {
    id: { type: DataTypes.INTEGER, autoIncrement: true, primaryKey: true },
    adminId: { type: DataTypes.INTEGER, allowNull: false, references: { model: 'Users', key: 'id' } },
    section: { type: DataTypes.STRING, allowNull: false },
    targetId: { type: DataTypes.STRING, allowNull: false },
    decision: { type: DataTypes.STRING, allowNull: false },
    reason: { type: DataTypes.TEXT, allowNull: false },
  }, { updatedAt: false });

  AdminAction.associate = (models) => {
    AdminAction.belongsTo(models.User, { foreignKey: 'adminId', as: 'admin' });
  };
  return AdminAction;
};
