// Identity documents. They live outside the public /uploads folder and only an administrator can read them.
const fs = require('fs');
const path = require('path');

const DIR = path.resolve(process.env.PRIVATE_DIR || path.join(__dirname, '..', '..', 'private'), 'identity');
const NAME = /^(\d+)-[0-9a-f]{24}\.(jpg|png|webp|gif)$/;

/** Whether `name` is a document that this user sent. */
exports.isOwnDocument = (name, userId) => typeof name === 'string' && NAME.exec(name)?.[1] === String(userId) && fs.existsSync(path.join(DIR, name));

/** The file behind a document name, or null. */
exports.documentPath = (name) => {
  const file = path.join(DIR, String(name));
  return NAME.test(name) && fs.existsSync(file) ? file : null;
};

/** Deletes what a user sent, except the documents in `keep`. */
exports.removeDocuments = (userId, keep = []) => {
  if (!fs.existsSync(DIR)) return;
  for (const name of fs.readdirSync(DIR)) {
    if (NAME.exec(name)?.[1] === String(userId) && !keep.includes(name)) fs.unlinkSync(path.join(DIR, name));
  }
};

exports.DIR = DIR;
