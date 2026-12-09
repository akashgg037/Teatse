// utils/normalise.js
// Utility to normalize strings for duplicate detection
// Trims whitespace, converts to lowercase, and removes non‑alphanumeric characters.

function normalizeString(str) {
  if (typeof str !== 'string') return '';
  return str.trim().toLowerCase().replace(/[^a-z0-9]/g, '');
}

module.exports = { normalizeString };
