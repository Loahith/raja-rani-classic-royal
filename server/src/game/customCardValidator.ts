import { RoleType } from '../models/types.js';

export const ALLOWED_CARD_ROLES: ReadonlySet<RoleType> = new Set<RoleType>([
  'raja',
  'rani',
  'rajkumar',
  'mantri',
  'senapati',
  'soldier',
  'police',
  'thief',
]);

export const MAX_SHARED_CARD_BYTES = 250 * 1024;
export const MAX_SHARED_CARDS_PER_USER = 8;

export interface SharedCustomCardEntry {
  role: RoleType;
  mimeType: 'image/png' | 'image/jpeg' | 'image/webp';
  dataBase64: string;
}

function detectMimeFromMagicBytes(
  buf: Buffer,
): 'image/png' | 'image/jpeg' | 'image/webp' | null {
  if (buf.length < 12) return null;

  // JPEG: FF D8 FF
  if (buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) {
    return 'image/jpeg';
  }
  // PNG: 89 50 4E 47 0D 0A 1A 0A
  if (
    buf[0] === 0x89 &&
    buf[1] === 0x50 &&
    buf[2] === 0x4e &&
    buf[3] === 0x47 &&
    buf[4] === 0x0d &&
    buf[5] === 0x0a &&
    buf[6] === 0x1a &&
    buf[7] === 0x0a
  ) {
    return 'image/png';
  }
  // WebP: "RIFF" + 4 bytes + "WEBP"
  if (
    buf[0] === 0x52 &&
    buf[1] === 0x49 &&
    buf[2] === 0x46 &&
    buf[3] === 0x46 &&
    buf[8] === 0x57 &&
    buf[9] === 0x45 &&
    buf[10] === 0x42 &&
    buf[11] === 0x50
  ) {
    return 'image/webp';
  }

  return null;
}

export function validateSharedCardsPayload(
  rawCards: unknown,
): SharedCustomCardEntry[] {
  if (!Array.isArray(rawCards)) {
    throw new Error('Custom cards payload must be an array.');
  }
  if (rawCards.length > MAX_SHARED_CARDS_PER_USER) {
    throw new Error('Too many custom cards in payload.');
  }

  const seenRoles = new Set<RoleType>();
  const validated: SharedCustomCardEntry[] = [];

  for (const item of rawCards) {
    if (!item || typeof item !== 'object') {
      throw new Error('Invalid custom card entry.');
    }
    const obj = item as Record<string, unknown>;
    if ('storageKey' in obj || 'filePath' in obj || 'path' in obj) {
      throw new Error('Private file paths must never be transmitted.');
    }

    const roleRaw = typeof obj.role === 'string' ? obj.role.trim() : '';
    if (!ALLOWED_CARD_ROLES.has(roleRaw as RoleType)) {
      throw new Error(`Unsupported role "${roleRaw}" for custom card sharing.`);
    }
    const role = roleRaw as RoleType;
    if (seenRoles.has(role)) {
      throw new Error(`Duplicate custom card for role "${role}".`);
    }
    seenRoles.add(role);

    const mimeTypeRaw = typeof obj.mimeType === 'string' ? obj.mimeType.trim() : '';
    if (
      mimeTypeRaw !== 'image/png' &&
      mimeTypeRaw !== 'image/jpeg' &&
      mimeTypeRaw !== 'image/webp'
    ) {
      throw new Error('Unsupported custom card image format.');
    }

    const b64 = typeof obj.dataBase64 === 'string' ? obj.dataBase64.trim() : '';
    if (!b64 || b64.length > MAX_SHARED_CARD_BYTES * 2) {
      throw new Error('Custom card image payload is empty or exceeds size limits.');
    }
    if (!/^[A-Za-z0-9+/=]+$/.test(b64)) {
      throw new Error('Invalid base64 encoding for custom card image.');
    }

    const decoded = Buffer.from(b64, 'base64');
    if (decoded.length === 0 || decoded.length > MAX_SHARED_CARD_BYTES) {
      throw new Error('Custom card image exceeds 250 KB limit.');
    }

    const actualMime = detectMimeFromMagicBytes(decoded);
    if (!actualMime) {
      throw new Error('Corrupted or unsupported image data.');
    }

    validated.push({
      role,
      mimeType: actualMime,
      dataBase64: decoded.toString('base64'),
    });
  }

  return validated;
}
