// What other people may see of a user. E-mail and phone are only shared inside a booking.
exports.PUBLIC_USER = ['id', 'firstName', 'lastName', 'role', 'location', 'bio', 'specialty', 'profileImage', 'isVerified', 'createdAt', 'updatedAt'];

/** A user's own data, without secrets. */
exports.ownUser = (user) => {
  const { password, resetToken, resetTokenExpiry, tokenVersion, ...rest } = user.get({ plain: true });
  return rest;
};
