import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { test } from "node:test";
import { accessToken, isVoiceAddress, joinCode, roomOf } from "./voice-token";

const keys = { url: "wss://voice.example", key: "APIkey", secret: "a-secret-of-some-length" };
const now = new Date("2027-02-06T19:00:00Z");
const pass = { room: roomOf("abc"), identity: "member-1", name: "Starman Kit Marlow", expiresAt: new Date("2027-02-06T23:00:00Z") };

test("a join code is the server's address and a token that opens one room until it expires", () => {
  const code = joinCode(pass, keys, now);
  const [address, token] = code.split("#");
  assert.equal(address, "wss://voice.example");
  const [header, payload, signature] = token.split(".");
  assert.deepEqual(JSON.parse(Buffer.from(header, "base64url").toString()), { alg: "HS256", typ: "JWT" });
  const claims = JSON.parse(Buffer.from(payload, "base64url").toString());
  assert.equal(claims.iss, "APIkey");
  assert.equal(claims.sub, "member-1");
  assert.equal(claims.name, "Starman Kit Marlow");
  assert.equal(claims.exp, Date.parse("2027-02-06T23:00:00Z") / 1000);
  assert.deepEqual(claims.video, { room: "event-abc", roomJoin: true, canPublish: true, canSubscribe: true, canPublishData: false });
  assert.equal(signature, createHmac("sha256", keys.secret).update(`${header}.${payload}`).digest("base64url"));
});

test("the secret is not in the code, and another secret signs it differently", () => {
  const token = accessToken(pass, keys, now);
  assert.ok(!token.includes(keys.secret));
  assert.notEqual(token, accessToken(pass, { ...keys, secret: "another-secret" }, now));
});

test("only a voice server's address is handed out", () => {
  assert.ok(isVoiceAddress("wss://ninth.livekit.cloud"));
  assert.ok(isVoiceAddress("ws://127.0.0.1:7880"));
  assert.ok(!isVoiceAddress("https://example.com"));
  assert.ok(!isVoiceAddress("wss://example.com/path#x"));
  assert.ok(!isVoiceAddress(""));
});
