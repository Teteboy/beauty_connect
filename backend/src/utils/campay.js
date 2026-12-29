// Campay client: MTN and Orange Money payments, and transfers back to a phone. https://documenter.getpostman.com/view/2391374/T1LV8PVA
const TIMEOUT_MS = 20000;

class CampayError extends Error {
  constructor(message, { refused = false } = {}) {
    super(message);
    this.refused = refused; // true: Campay said no, nothing was sent. false: the outcome is not known.
  }
}
exports.CampayError = CampayError;

const MESSAGES = {
  ER101: 'Numéro de téléphone invalide',
  ER102: 'Seuls les numéros MTN et Orange sont acceptés',
  ER201: 'Montant invalide',
  ER301: 'Solde Campay insuffisant pour cet opérateur',
};

const base = () => (process.env.CAMPAY_BASE_URL || (process.env.CAMPAY_ENV === 'live' ? 'https://www.campay.net/api' : 'https://demo.campay.net/api')).replace(/\/$/, '');
exports.enabled = () => Boolean(process.env.CAMPAY_TOKEN || (process.env.CAMPAY_USERNAME && process.env.CAMPAY_PASSWORD));

let cached = null;
async function send(method, path, body, token) {
  let response;
  try {
    response = await fetch(`${base()}${path}`, {
      method,
      signal: AbortSignal.timeout(TIMEOUT_MS),
      headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Token ${token}` } : {}) },
      body: body ? JSON.stringify(body) : undefined,
    });
  } catch (error) {
    throw new CampayError(`Campay ne répond pas (${error.name})`);
  }
  const data = await response.json().catch(() => null);
  if (!response.ok) {
    if (response.status === 401) cached = null;
    const refused = response.status >= 400 && response.status < 500 && response.status !== 408;
    throw new CampayError(MESSAGES[data?.error_code] || data?.message || data?.detail || `Campay a répondu ${response.status}`, { refused });
  }
  if (!data) throw new CampayError('Réponse de Campay illisible');
  return data;
}

async function token() {
  if (process.env.CAMPAY_TOKEN) return process.env.CAMPAY_TOKEN;
  if (cached && cached.until > Date.now()) return cached.token;
  let answer;
  try {
    answer = await send('POST', '/token/', { username: process.env.CAMPAY_USERNAME, password: process.env.CAMPAY_PASSWORD });
  } catch (error) {
    // no money moves while signing in, so a failure here is always a plain "no"
    throw new CampayError(error.message, { refused: true });
  }
  cached = { token: answer.token, until: Date.now() + Math.max(60, (answer.expires_in || 3600) - 120) * 1000 };
  return cached.token;
}

const call = async (method, path, body) => send(method, path, body, await token());

/** Asks the payer to confirm on their phone. */
exports.collect = ({ amount, phone, description, reference }) =>
  call('POST', '/collect/', { amount: String(amount), currency: 'XAF', from: phone, description: description.slice(0, 100), external_reference: reference });

/** Sends money to a phone. */
exports.withdraw = ({ amount, phone, description, reference }) =>
  call('POST', '/withdraw/', { amount: String(amount), currency: 'XAF', to: phone, description: description.slice(0, 100), external_reference: reference });

exports.transaction = (reference) => call('GET', `/transaction/${encodeURIComponent(reference)}/`);

/** "6 77 12 34 56" or "+237677123456" → "237677123456"; null when it is not a Cameroonian mobile number. */
exports.normalizePhone = (value) => {
  const digits = String(value || '').replace(/\D/g, '').replace(/^(00)?237/, '');
  return /^6\d{8}$/.test(digits) ? `237${digits}` : null;
};
