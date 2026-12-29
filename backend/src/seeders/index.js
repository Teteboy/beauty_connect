'use strict';

const fs = require('fs');
const path = require('path');
const { sequelize } = require('../models');

// This empties the database
if (process.env.NODE_ENV === 'production') {
  console.error('Refused: this command deletes all data');
  process.exit(1);
}

const userSeeder = require('./01-user-seeder');
const serviceSeeder = require('./02-service-seeder');
const bookingSeeder = require('./03-booking-seeder');
const messageSeeder = require('./04-message-seeder');
const notificationSeeder = require('./05-notification-seeder');
const reviewSeeder = require('./06-review-seeder');
const deviceTokenSeeder = require('./07-device-token-seeder');
const notificationSettingSeeder = require('./08-notification-setting-seeder');

async function seedDatabase() {
  try {
    console.log('Starting database seeding...');
    
    // First, sync the database to create tables
    console.log('Creating database tables...');
    await sequelize.sync({ force: true });
    console.log('✓ Database tables created');
    
    // Run seeders in order
    console.log('Seeding users...');
    await userSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Users seeded');
    
    console.log('Seeding services...');
    await serviceSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Services seeded');
    
    // The few demo pictures are the app's own licensed photographs (assets/photos/README.md)
    const uploads = path.join(__dirname, '..', '..', 'uploads', 'images');
    fs.mkdirSync(uploads, { recursive: true });
    for (const name of ['hair', 'together', 'nails']) {
      fs.copyFileSync(path.join(__dirname, '..', '..', '..', 'assets', 'photos', `${name}.jpg`), path.join(uploads, `demo-${name}.jpg`));
    }
    
    console.log('Seeding bookings...');
    await bookingSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Bookings seeded');
    
    console.log('Seeding messages...');
    await messageSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Messages seeded');
    
    console.log('Seeding notifications...');
    await notificationSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Notifications seeded');
    
    console.log('Seeding reviews...');
    await reviewSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Reviews seeded');
    
    console.log('Seeding device tokens...');
    await deviceTokenSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Device tokens seeded');
    
    console.log('Seeding notification settings...');
    await notificationSettingSeeder.up(sequelize.getQueryInterface(), sequelize);
    console.log('✓ Notification settings seeded');
    
    console.log('Database seeding completed successfully!');
  } catch (error) {
    console.error('Error seeding database:', error);
    throw error;
  } finally {
    await sequelize.close();
    process.exit();
  }
}

// Only run if this file is executed directly
if (require.main === module) {
  seedDatabase();
}

module.exports = { seedDatabase };


