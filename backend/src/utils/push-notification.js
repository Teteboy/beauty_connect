const { User, DeviceToken } = require('../models');
const { initializeApp, cert } = require('firebase-admin/app');
const { getMessaging } = require('firebase-admin/messaging');
const fs = require('fs');
const path = require('path');

// Without the service account file, notifications stay in the app and no push is sent.
const KEY_FILE = process.env.FIREBASE_SERVICE_ACCOUNT || path.join(__dirname, '../../config/firebase-service-account.json');
let messaging = null;
if (fs.existsSync(KEY_FILE)) {
  initializeApp({ credential: cert(JSON.parse(fs.readFileSync(KEY_FILE, 'utf8'))) });
  messaging = getMessaging();
} else if (process.env.NODE_ENV !== 'test') {
  console.warn('Push notifications are off: no Firebase service account file');
}
const GONE = ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token'];

/**
 * Send push notification to a user
 * @param {string} userId - The ID of the user to notify
 * @param {string} title - Notification title
 * @param {string} message - Notification message
 * @param {string} type - Type of notification (booking, message, reminder, marketing)
 * @param {string} relatedId - Optional ID related to the notification (e.g., bookingId, messageId)
 * @returns {Promise<void>}
 */
exports.sendPushNotification = async (userId, title, message, type, relatedId = null) => {
  if (!messaging) return;
  try {
    // Get user's device tokens
    const deviceTokens = await DeviceToken.findAll({
      where: { userId, isActive: true }
    });
    
    if (!deviceTokens || deviceTokens.length === 0) {
      return;
    }
    
    // Extract token values
    const tokens = deviceTokens.map(device => device.token);
    
    // Create notification payload
    const payload = {
      notification: {
        title,
        body: message,
      },
      data: {
        type,
        relatedId: relatedId ? relatedId.toString() : '',
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
    };
    
    try {
      // Send to all user devices
      const response = await messaging.sendEachForMulticast({
        tokens,
        ...payload,
      });
      
      console.log(`Successfully sent message: ${response.successCount} successful, ${response.failureCount} failed`);
      
      // Handle failed tokens
      if (response.failureCount > 0) {
        const failedTokens = [];
        response.responses.forEach((resp, idx) => {
          if (!resp.success && GONE.includes(resp.error?.code)) failedTokens.push(tokens[idx]);
        });
        
        // Only devices that uninstalled the app: a network error must not switch a phone off for good
        if (failedTokens.length > 0) {
          await DeviceToken.update(
            { isActive: false },
            { where: { token: failedTokens } }
          );
        }
      }
      
      return Promise.resolve();
    } catch (fcmError) {
      console.error('Error sending FCM notification:', fcmError);
      return Promise.resolve();
    }
  } catch (error) {
    console.error('Error sending push notification:', error);
    throw error;
  }
};

/**
 * Register a device for push notifications
 * @param {string} userId - The ID of the user
 * @param {string} deviceToken - The device token for push notifications
 * @param {string} platform - The device platform (ios, android, web)
 * @returns {Promise<void>}
 */
exports.registerDevice = async (userId, deviceToken, platform) => {
  try {
    // Check if token already exists
    const existingToken = await DeviceToken.findOne({
      where: { token: deviceToken }
    });
    
    if (existingToken) {
      // Update the userId if it's different
      if (existingToken.userId !== userId) {
        existingToken.userId = userId;
        await existingToken.save();
      }
      
      // Make sure it's active
      if (!existingToken.isActive) {
        existingToken.isActive = true;
        existingToken.lastUsed = new Date();
        await existingToken.save();
      }
    } else {
      // Create new device token
      await DeviceToken.create({
        userId,
        token: deviceToken,
        platform,
        isActive: true,
        lastUsed: new Date()
      });
    }
    
    console.log(`Device registered for user ${userId}`);
    return Promise.resolve();
  } catch (error) {
    console.error('Error registering device:', error);
    throw error;
  }
};

/**
 * Unregister a device from push notifications
 * @param {string} deviceToken - The device token to unregister
 * @returns {Promise<void>}
 */
exports.unregisterDevice = async (deviceToken) => {
  try {
    // Find the device token
    const token = await DeviceToken.findOne({
      where: { token: deviceToken }
    });
    
    if (token) {
      // Instead of deleting, mark as inactive
      token.isActive = false;
      await token.save();
      console.log(`Device token ${deviceToken} marked as inactive`);
    } else {
      console.log(`Device token ${deviceToken} not found`);
    }
    
    return Promise.resolve();
  } catch (error) {
    console.error('Error unregistering device:', error);
    throw error;
  }
};

/**
 * Get all device tokens for a user
 * @param {string} userId - The ID of the user
 * @returns {Promise<Array>} Array of device tokens
 */
exports.getUserDeviceTokens = async (userId) => {
  try {
    const deviceTokens = await DeviceToken.findAll({
      where: { userId, isActive: true }
    });
    
    return deviceTokens.map(device => device.token);
  } catch (error) {
    console.error('Error getting user device tokens:', error);
    throw error;
  }
};
