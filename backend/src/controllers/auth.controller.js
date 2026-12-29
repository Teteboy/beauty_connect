const { validationResult } = require('express-validator');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { User, Booking, Service, Review, DeviceToken, Verification } = require('../models');
const { removeDocuments } = require('../utils/identity');
const { PUBLIC_USER, ownUser } = require('../utils/public-user');
const { balance, MIN_PAYOUT } = require('../services/money');
const { sendMail } = require('../utils/mailer');
const { Op } = require('sequelize');

const generateToken = (user) => {
  return jwt.sign(
    { 
      id: user.id, 
      email: user.email,
      role: user.role,
      v: user.tokenVersion
    },
    process.env.JWT_SECRET,
    { expiresIn: '7d' }
  );
};

exports.register = async (req, res) => {
  try {
    // Check for validation errors
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ errors: errors.array() });
    }
    
    const { firstName, lastName, email, password, phone, role, location, bio, specialty } = req.body;
    
    // Check if user already exists
    const existingUser = await User.findOne({ where: { email } });
    if (existingUser) {
      return res.status(400).json({ message: 'User already exists with this email' });
    }
    
    // Create user
    const user = await User.create({
      firstName,
      lastName,
      email,
      password,
      phone,
      role: role || 'customer',
      location,
      bio,
      specialty
    });
    
    // Generate token
    const token = generateToken(user);
    
    const userData = ownUser(user);
    
    res.status(201).json({
      message: 'User registered successfully',
      token,
      user: userData
    });
  } catch (error) {
    console.error('Registration error:', error);
    res.status(500).json({ message: 'Server error during registration' });
  }
};

exports.login = async (req, res) => {
  try {
    // Check for validation errors
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ errors: errors.array() });
    }
    
    const { email, password } = req.body;
    
    // Find user
    const user = await User.findOne({ where: { email } });
    if (!user) {
      return res.status(400).json({ message: 'Invalid credentials' });
    }
    
    // Check password
    const isMatch = await user.comparePassword(password);
    if (!isMatch) {
      return res.status(400).json({ message: 'Invalid credentials' });
    }
    
    if (user.isSuspended) {
      return res.status(403).json({ message: 'Compte suspendu' });
    }
    
    // Generate token
    const token = generateToken(user);
    
    const userData = ownUser(user);
    
    res.status(200).json({
      message: 'Login successful',
      token,
      user: userData
    });
  } catch (error) {
    console.error('Login error:', error);
    res.status(500).json({ message: 'Server error during login' });
  }
};

exports.getProfile = async (req, res) => {
  try {
    const user = req.account;
    
    const userData = ownUser(user);
    
    res.status(200).json(userData);
  } catch (error) {
    console.error('Get profile error:', error);
    res.status(500).json({ message: 'Server error while fetching profile' });
  }
};

exports.updateProfile = async (req, res) => {
  try {
    // Check for validation errors
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ errors: errors.array() });
    }
    
    const userId = req.user.id;
    const { firstName, lastName, phone, location, bio, specialty, profileImage } = req.body;
    
    // Find the user by ID to get a proper Sequelize instance
    const user = await User.findByPk(userId);
    if (!user) {
      return res.status(404).json({ 
        success: false,
        message: 'User not found' 
      });
    }
    
    // Update user fields
    const updateData = {};
    if (firstName !== undefined) updateData.firstName = firstName;
    if (lastName !== undefined) updateData.lastName = lastName;
    if (phone !== undefined) updateData.phone = phone;
    if (location !== undefined) updateData.location = location;
    if (bio !== undefined) updateData.bio = bio;
    if (specialty !== undefined) updateData.specialty = specialty;
    if (profileImage !== undefined) updateData.profileImage = profileImage;
    
    await user.update(updateData);
    
    const userData = ownUser(user);
    
    res.status(200).json({
      success: true,
      message: 'Profile updated successfully',
      user: userData
    });
  } catch (error) {
    console.error('Update profile error:', error);
    res.status(500).json({ 
      success: false,
      message: 'Server error while updating profile'
    });
  }
};

exports.changePassword = async (req, res) => {
  try {
    // Check for validation errors
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ errors: errors.array() });
    }
    
    const user = req.account;
    const { currentPassword, newPassword } = req.body;
    
    // Check current password
    const isMatch = await user.comparePassword(currentPassword);
    if (!isMatch) {
      return res.status(400).json({ message: 'Current password is incorrect' });
    }
    
    // Update password
    user.password = newPassword;
    user.tokenVersion += 1; // signs the other devices out
    await user.save();
    
    res.status(200).json({
      message: 'Password changed successfully',
      token: generateToken(user)
    });
  } catch (error) {
    console.error('Change password error:', error);
    res.status(500).json({ message: 'Server error while changing password' });
  }
};

// Get all technicians
exports.getTechnicians = async (req, res) => {
  try {
    // Find all users with role 'technician'
    const technicians = await User.findAll({
      where: { role: 'technician', isDeleted: false, isSuspended: false },
      attributes: PUBLIC_USER
    });
    
    res.status(200).json(technicians);
  } catch (error) {
    console.error('Get technicians error:', error);
    res.status(500).json({ message: 'Server error while fetching technicians' });
  }
};

// Get user by ID
exports.getUserById = async (req, res) => {
  try {
    const { id } = req.params;
    
    // Find user by ID
    const user = await User.findByPk(id, {
      attributes: PUBLIC_USER
    });
    
    if (!user) {
      return res.status(404).json({ message: 'User not found' });
    }
    
    res.status(200).json(user);
  } catch (error) {
    console.error('Get user by ID error:', error);
    res.status(500).json({ message: 'Server error while fetching user' });
  }
};

const hashToken = (token) => crypto.createHash('sha256').update(String(token)).digest('hex');
const RESET_MINUTES = 60;

// Forgot password. The answer is the same whether or not the address has an account.
exports.forgotPassword = async (req, res) => {
  try {
    const user = await User.findOne({ where: { email: req.body.email } });
    let resetToken;
    if (user) {
      resetToken = crypto.randomBytes(24).toString('hex');
      await user.update({ resetToken: hashToken(resetToken), resetTokenExpiry: new Date(Date.now() + RESET_MINUTES * 60000) });
      const link = process.env.RESET_URL ? `${process.env.RESET_URL}?token=${resetToken}` : null;
      await sendMail({
        to: user.email,
        subject: 'BeautyConnect — réinitialisation du mot de passe',
        text: `Bonjour ${user.firstName},\n\n${link ? `Choisissez un nouveau mot de passe : ${link}` : `Votre code de réinitialisation : ${resetToken}`}\n\nIl est valable ${RESET_MINUTES} minutes. Si vous n'avez rien demandé, ignorez ce message.`,
      });
    }
    res.status(200).json({
      message: 'If this address has an account, a reset message has been sent',
      resetToken: process.env.NODE_ENV === 'development' ? resetToken : undefined,
    });
  } catch (error) {
    console.error('Forgot password error:', error);
    res.status(500).json({ message: 'Server error during password reset request' });
  }
};

// Reset password: the token works once
exports.resetPassword = async (req, res) => {
  try {
    const user = await User.findOne({ where: { resetToken: hashToken(req.body.token), resetTokenExpiry: { [Op.gt]: new Date() } } });
    if (!user) return res.status(400).json({ message: 'Invalid or expired reset token' });
    await user.update({ password: req.body.password, tokenVersion: user.tokenVersion + 1, resetToken: null, resetTokenExpiry: null });
    res.status(200).json({ message: 'Password reset successful', token: generateToken(user) });
  } catch (error) {
    console.error('Reset password error:', error);
    res.status(500).json({ message: 'Server error during password reset' });
  }
};

// Figures shown on the profile screen
exports.getProfileStats = async (req, res) => {
  try {
    const { id, role } = req.user;
    const mine = role === 'technician' ? { technicianId: id } : { customerId: id };
    const [bookings, completed, services, reviews, average] = await Promise.all([
      Booking.count({ where: mine }),
      Booking.count({ where: { ...mine, status: 'completed' } }),
      role === 'technician' ? Service.count({ where: { technicianId: id } }) : 0,
      Review.count({ where: mine }),
      role === 'technician' ? Review.aggregate('rating', 'avg', { where: mine, dataType: 'float' }) : null,
    ]);
    res.json({ bookings, completed, services, reviews, ratingAvg: average === null ? null : Number(average) });
  } catch (error) {
    console.error('Profile stats error:', error);
    res.status(500).json({ message: 'Server error while fetching profile stats' });
  }
};

// Delete my account. Past bookings and reviews concern the other person too, so the row stays but nothing personal does.
exports.deleteAccount = async (req, res) => {
  try {
    const user = req.account;
    const mine = { [Op.or]: [{ customerId: user.id }, { technicianId: user.id }] };
    const open = await Booking.count({ where: { ...mine, status: ['pending', 'confirmed'] } });
    if (open) return res.status(409).json({ message: 'Cancel or complete your open bookings first' });
    if ((await balance(user.id)).available >= MIN_PAYOUT) return res.status(409).json({ message: 'Demandez d’abord le versement de vos gains' });
    await DeviceToken.destroy({ where: { userId: user.id } });
    await Verification.destroy({ where: { userId: user.id } });
    removeDocuments(user.id);
    await Service.update({ isAvailable: false }, { where: { technicianId: user.id } });
    await user.update({
      firstName: 'Compte', lastName: 'supprimé', email: `deleted-${user.id}-${crypto.randomBytes(6).toString('hex')}@deleted.invalid`,
      password: crypto.randomBytes(32).toString('hex'), phone: null, location: null, bio: null, profileImage: null, specialty: null,
      isVerified: false, isDeleted: true, tokenVersion: user.tokenVersion + 1, resetToken: null, resetTokenExpiry: null,
    });
    res.json({ message: 'Account deleted' });
  } catch (error) {
    console.error('Delete account error:', error);
    res.status(500).json({ message: 'Server error while deleting the account' });
  }
};

// Get users by role
exports.getUsersByRole = async (req, res) => {
  try {
    const { role } = req.query;
    
    if (!['customer', 'technician'].includes(role)) {
      return res.status(400).json({ message: 'Role must be customer or technician' });
    }

    const users = await User.findAll({
      where: { 
        role: role,
        isDeleted: false,
        isSuspended: false,
        id: { [Op.ne]: req.user.id } // Exclude current user
      },
      attributes: PUBLIC_USER
    });

    res.json({ users });
  } catch (error) {
    console.error('Get users by role error:', error);
    res.status(500).json({ message: 'Server error' });
  }
};
