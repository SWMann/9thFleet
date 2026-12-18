import { createHmac } from "node:crypto";

/**
 * A join code for the fleet's voice app: the voice server's address and a
 * short-lived token in one line, as voice/scripts/token.mjs makes them by hand.
 * Kept apart from the server's settings so it can be tested.
 */

export type Pass = {
  /** The voice room: one for each event. */
  room: string;
  /** Who the holder is to the voice server. One connection each. */
  identity: string;
  /** The name the others see. */
  name: string;
  /** When the code stops working. */
  expiresAt: Date;
};

export type VoiceKeys = { url: string; key: string; secret: string };

const encode = (value: object) => Buffer.from(JSON.stringify(value)).toString("base64url");

/** The room of an event. The voice server makes a room the first time someone joins it. */
export const roomOf = (eventId: string) => `event-${eventId}`;

/** The token alone: a LiveKit access token that lets its holder join one room, speak and listen, and nothing else. */
export function accessToken(pass: Pass, keys: Pick<VoiceKeys, "key" | "secret">, now = new Date()): string {
  const body = [
    encode({ alg: "HS256", typ: "JWT" }),
    encode({
      iss: keys.key,
      sub: pass.identity,
      jti: pass.identity,
      name: pass.name,
      nbf: Math.floor(now.getTime() / 1000) - 10,
      exp: Math.floor(pass.expiresAt.getTime() / 1000),
      video: { room: pass.room, roomJoin: true, canPublish: true, canSubscribe: true, canPublishData: false },
    }),
  ].join(".");
  return `${body}.${createHmac("sha256", keys.secret).update(body).digest("base64url")}`;
}

/** The line a member pastes into the voice app. */
export const joinCode = (pass: Pass, keys: VoiceKeys, now = new Date()) => `${keys.url}#${accessToken(pass, keys, now)}`;

/** A voice server's address, and nothing else: a mistyped setting must not be handed out as a code. */
export const isVoiceAddress = (value: string) => /^wss?:\/\/[a-z0-9.-]+(?::\d+)?\/?$/i.test(value);
