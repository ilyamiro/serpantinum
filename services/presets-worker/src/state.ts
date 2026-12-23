import { base64url, fromBase64url, randomHex } from "./util";

export interface OAuthState {
  return: string;
  ts: number;
  nonce: string;
}

export const STATE_MAX_AGE_MS = 10 * 60 * 1000;

const encoder = new TextEncoder();

async function hmacKey(secret: string, usage: "sign" | "verify"): Promise<CryptoKey> {
  return crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, [usage]);
}

export async function signState(secret: string, returnUrl: string, now: number): Promise<string> {
  const payload: OAuthState = { return: returnUrl, ts: now, nonce: randomHex(8) };
  const body = base64url(encoder.encode(JSON.stringify(payload)));
  const signature = new Uint8Array(await crypto.subtle.sign("HMAC", await hmacKey(secret, "sign"), encoder.encode(body)));
  return `${body}.${base64url(signature)}`;
}

export async function verifyState(secret: string, state: string, now: number): Promise<OAuthState | null> {
  const parts = state.split(".");
  if (parts.length !== 2 || !parts[0] || !parts[1]) return null;
  let signature: Uint8Array;
  try {
    signature = fromBase64url(parts[1]);
  } catch {
    return null;
  }
  const valid = await crypto.subtle.verify("HMAC", await hmacKey(secret, "verify"), signature, encoder.encode(parts[0]));
  if (!valid) return null;
  let payload: OAuthState;
  try {
    payload = JSON.parse(new TextDecoder().decode(fromBase64url(parts[0])));
  } catch {
    return null;
  }
  if (typeof payload.return !== "string" || typeof payload.ts !== "number") return null;
  if (now - payload.ts > STATE_MAX_AGE_MS || payload.ts - now > 60_000) return null;
  return payload;
}
