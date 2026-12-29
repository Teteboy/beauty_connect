// A message sent from the public website
module.exports = (sequelize, DataTypes) => sequelize.define('ContactRequest', {
  id: { type: DataTypes.INTEGER, autoIncrement: true, primaryKey: true },
  name: { type: DataTypes.STRING(120), allowNull: false },
  contact: { type: DataTypes.STRING(160), allowNull: false }, // e-mail or phone
  subject: { type: DataTypes.STRING(200), allowNull: false },
  message: { type: DataTypes.TEXT, allowNull: false },
  handledAt: { type: DataTypes.DATE, allowNull: true },
});
