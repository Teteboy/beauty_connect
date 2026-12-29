require('dotenv').config();
const app = require('./app');
const { sequelize } = require('./models');
const money = require('./services/money');

const PORT = process.env.PORT || 5000;
const production = process.env.NODE_ENV === 'production';
const secret = process.env.JWT_SECRET || '';

async function startServer() {
  if (!secret || (production && (secret.length < 32 || /^your_/i.test(secret)))) {
    console.error('JWT_SECRET must be set to at least 32 random characters (openssl rand -base64 48)');
    process.exit(1);
  }
  try {
    await sequelize.authenticate();
    // models are only synchronized automatically in development
    if (process.env.NODE_ENV === 'development') await sequelize.sync({ alter: true });
    // late payments, expired requests and reminders
    let running = false;
    setInterval(async () => {
      if (running) return;
      running = true;
      try {
        await money.sweep();
        await money.sweepTransfers();
      } catch (error) {
        console.error('Sweep error:', error);
      } finally {
        running = false;
      }
    }, 60000);
    app.listen(PORT, '0.0.0.0', () => console.log(`Server running on port ${PORT}`));
  } catch (error) {
    console.error('Unable to connect to the database:', error);
    process.exit(1);
  }
}

startServer();
