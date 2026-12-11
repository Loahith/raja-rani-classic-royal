import { randomInt } from 'node:crypto';

// Unambiguous uppercase alphanumeric characters (excludes 0, O, 1, I, L)
const ROOM_CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const ROOM_CODE_LENGTH = 6;

export function normalizeRoomCode(raw: string): string {
  return raw.trim().toUpperCase().replace(/[^A-Z0-9]/g, '');
}

export function isValidRoomCodeFormat(raw: string): boolean {
  const normalized = normalizeRoomCode(raw);
  return /^[A-Z0-9]{6}$/.test(normalized);
}

export function generateUniqueRoomCode(activeCodes: Set<string>): string {
  for (let attempt = 0; attempt < 50; attempt += 1) {
    let code = '';
    for (let i = 0; i < ROOM_CODE_LENGTH; i += 1) {
      code += ROOM_CODE_ALPHABET[randomInt(0, ROOM_CODE_ALPHABET.length)];
    }
    if (!activeCodes.has(code)) {
      return code;
    }
  }
  throw new Error('Failed to generate a unique room code. Please try again.');
}
