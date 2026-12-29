const express = require('express');
const router = express.Router();
const { Verification } = require('../models');
const auth = require('../middleware/auth.middleware');
const { savePicture } = require('../controllers/upload.controller');
const { DIR, isOwnDocument, removeDocuments } = require('../utils/identity');

const providersOnly = (req, res, next) => (req.user.role === 'technician' ? next() : res.status(403).json({ message: 'Only providers can be verified' }));

// Statut du dossier de vérification
router.get('/status', auth, async (req, res) => {
  const v = await Verification.findOne({ where: { userId: req.user.id } });
  res.json({ verification: v ? { status: v.status, notes: v.notes, sent: v.documents.length } : { status: 'none', sent: 0 } });
});

// Envoyer une pièce : elle reste privée, seul son nom est rendu
router.post('/documents', auth, providersOnly, (req, res) => {
  try {
    const document = savePicture(req, res, DIR, `${req.user.id}-`);
    if (document) res.status(201).json({ document });
  } catch (e) {
    console.error('Identity document error:', e.message);
    res.status(500).json({ message: 'Server error' });
  }
});

// Soumettre le dossier, avec les noms des pièces envoyées
router.post('/', auth, providersOnly, async (req, res) => {
  try {
    const documents = Array.isArray(req.body.documents) ? req.body.documents : [];
    if (!documents.length || documents.length > 10) return res.status(400).json({ message: 'Send 1 to 10 documents' });
    if (!documents.every((name) => isOwnDocument(name, req.user.id))) return res.status(400).json({ message: 'Envoyez d’abord vos pièces' });
    const [v] = await Verification.upsert({
      userId: req.user.id, documents, status: 'pending', reviewedAt: null, reviewedById: null, notes: null,
    });
    removeDocuments(req.user.id, documents);
    res.json({ verification: v });
  } catch (e) {
    console.error(e);
    res.status(500).json({ message: 'Server error' });
  }
});

module.exports = router;
