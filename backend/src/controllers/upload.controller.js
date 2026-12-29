const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const UPLOAD_DIR = path.join(__dirname, '..', '..', 'uploads');
const ALLOWED_TYPES = {
  'image/jpeg': 'jpg',
  'image/jpg': 'jpg',
  'image/png': 'png',
  'image/webp': 'webp',
  'image/gif': 'gif',
};
const MAX_BYTES = 8 * 1024 * 1024; // 8MB

/** Reads the picture of a request and saves it in `dir` as `<prefix><random>.<ext>`. Answers the request itself when it is refused. */
exports.savePicture = (req, res, dir, prefix) => {
  let { image, imageBase64, mimeType } = req.body;
  let base64Data = image || imageBase64;

  if (!base64Data || typeof base64Data !== 'string') {
    res.status(400).json({ message: 'No image data provided' });
    return null;
  }
  // Strip data URI prefix if present
  const dataUriMatch = base64Data.match(/^data:(image\/[\w.+-]+);base64,(.+)$/s);
  if (dataUriMatch) {
    mimeType = mimeType || dataUriMatch[1];
    base64Data = dataUriMatch[2];
  }
  mimeType = String(mimeType || 'image/jpeg').toLowerCase();
  const ext = ALLOWED_TYPES[mimeType];
  if (!ext) {
    res.status(415).json({ message: `Unsupported image type: ${mimeType}` });
    return null;
  }
  const buffer = Buffer.from(base64Data, 'base64');
  if (!buffer.length) {
    res.status(400).json({ message: 'Invalid base64 image data' });
    return null;
  }
  if (buffer.length > MAX_BYTES) {
    res.status(413).json({ message: 'Image too large (max 8MB)' });
    return null;
  }
  fs.mkdirSync(dir, { recursive: true });
  const filename = `${prefix}${crypto.randomBytes(12).toString('hex')}.${ext}`;
  fs.writeFileSync(path.join(dir, filename), buffer);
  return filename;
};

/**
 * POST /api/upload/image
 * Body: { "image": "data:image/png;base64,...." } or raw base64 string in
 * { "imageBase64": "...", "mimeType": "image/png" }
 * Returns: { "imageUrl": "<absolute-or-relative-url>" }
 */
exports.uploadImage = async (req, res) => {
  try {
    const filename = exports.savePicture(req, res, path.join(UPLOAD_DIR, 'images'), `${Date.now()}-`);
    // relative path, reachable by the client
    if (filename) res.status(201).json({ imageUrl: `/uploads/images/${filename}` });
  } catch (error) {
    console.error('Image upload error:', error);
    return res.status(500).json({ message: 'Failed to upload image' });
  }
};
