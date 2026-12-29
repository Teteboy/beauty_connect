const nodemailer = require('nodemailer');

const transport = process.env.SMTP_URL ? nodemailer.createTransport(process.env.SMTP_URL) : null;

/** Sends an e-mail when SMTP_URL is set. Returns false when it could not be sent; never throws. */
exports.sendMail = async ({ to, subject, text }) => {
  if (!transport) {
    console.warn(`E-mail not sent (SMTP_URL is not set): "${subject}"`);
    return false;
  }
  try {
    await transport.sendMail({ from: process.env.MAIL_FROM || 'BeautyConnect <no-reply@beautyconnect.local>', to, subject, text });
    return true;
  } catch (error) {
    console.error('E-mail error:', error.message);
    return false;
  }
};
