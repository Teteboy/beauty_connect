// Booking times are wall-clock times in Cameroon (UTC+1, no daylight saving). The mobile app sends them without an
// offset and shows them as received, so they are stored as if they were UTC, whatever the server's own time zone is.
const OFFSET_MS = 60 * 60 * 1000;

/** "2026-01-05T09:00:00.000" → Date holding 09:00. A value with an offset is converted to Cameroon time first. */
exports.parseWallClock = (value) => {
  const text = String(value);
  const hasOffset = /(Z|[+-]\d{2}:?\d{2})$/i.test(text);
  if (!hasOffset) return new Date(`${text.includes('T') ? text : `${text}T00:00:00`}Z`);
  const date = new Date(text);
  // the app sends back what the API returned ("…Z"), which already is a wall-clock time
  return /Z$/i.test(text) ? date : new Date(date.getTime() + OFFSET_MS);
};

exports.nowWallClock = () => new Date(Date.now() + OFFSET_MS);
