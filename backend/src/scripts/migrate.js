// Applies the SQL files in src/migrations/sql once each, in name order. Safe to run on every deployment.
const fs = require('fs');
const path = require('path');
const { sequelize } = require('../models');

const DIR = path.join(__dirname, '..', 'migrations', 'sql');

module.exports = async function migrate() {
  // a new database gets its tables from the models; existing tables are left alone
  await sequelize.sync();
  await sequelize.query('CREATE TABLE IF NOT EXISTS "SchemaMigrations" (name text PRIMARY KEY, "appliedAt" timestamptz NOT NULL DEFAULT now())');
  const [rows] = await sequelize.query('SELECT name FROM "SchemaMigrations"');
  const done = new Set(rows.map((r) => r.name));
  for (const name of fs.readdirSync(DIR).filter((f) => f.endsWith('.sql')).sort()) {
    if (done.has(name)) continue;
    await sequelize.transaction(async (transaction) => {
      await sequelize.query(fs.readFileSync(path.join(DIR, name), 'utf8'), { transaction });
      await sequelize.query('INSERT INTO "SchemaMigrations" (name) VALUES (:name)', { replacements: { name }, transaction });
    });
    console.log(`Applied ${name}`);
  }
};

if (require.main === module) {
  module.exports().then(() => process.exit(0), (error) => { console.error(error); process.exit(1); });
}
