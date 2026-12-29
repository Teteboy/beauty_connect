const express = require('express');
const router = express.Router();
const { check } = require('express-validator');
const messageController = require('../controllers/message.controller');
const authMiddleware = require('../middleware/auth.middleware');
const validationMiddleware = require('../middleware/validation.middleware');

// Get all conversations for current user
router.get('/conversations', authMiddleware, messageController.getConversations);

// Get messages between current user and another user
router.get('/conversations/:userId', authMiddleware, messageController.getMessagesByUser);
router.get('/conversation/:userId', authMiddleware, messageController.getMessagesByUser); // the name the mobile app uses

// Send a message
router.post(
  '/',
  [
    authMiddleware,
    check('receiverId', 'Receiver ID is required').not().isEmpty(),
    check('content', 'Message content is required').not().isEmpty(),
    validationMiddleware
  ],
  messageController.sendMessage
);

// Mark as read: one message (its id) or everything from one person (the user's id)
router.put('/:id/read', authMiddleware, messageController.markAsRead);

module.exports = router;
