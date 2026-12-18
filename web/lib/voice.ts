import "server-only";
import { isVoiceAddress, type VoiceKeys } from "@/lib/voice-token";

/**
 * The voice service's address and key, for signing join codes.
 *
 * The three values are secrets of the server. They are read from its
 * environment, where the Fleet Commander puts them, and are never written to a
 * log, the database or the repository. With any of them missing, the site
 * gives out no join codes and says so.
 */
export function voiceKeys(): VoiceKeys | null {
  const url = process.env.LIVEKIT_URL?.trim();
  const key = process.env.LIVEKIT_API_KEY?.trim();
  const secret = process.env.LIVEKIT_API_SECRET?.trim();
  if (!url || !key || !secret || !isVoiceAddress(url)) return null;
  return { url: url.replace(/\/$/, ""), key, secret };
}

/** Whether join codes can be given, so the event page can say so. */
export const voiceIsOn = () => voiceKeys() !== null;
