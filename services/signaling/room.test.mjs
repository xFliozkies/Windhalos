import assert from "node:assert/strict";
import test from "node:test";
import { handleRoom, roomMs } from "./room.mjs";

function fixture() {
  const values = new Map();
  const storage = {
    get: key => structuredClone(values.get(key)),
    put: (key, value) => values.set(key, structuredClone(value)),
    delete: key => values.delete(key),
  };
  return async (input, now = 100) => {
    const response = await handleRoom(storage, input, now);
    return [response.status, await response.json()];
  };
}

test("one guest exchanges signals with the host and cannot impersonate the host", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [] });
  const [, guest] = await request({ action: "join" });
  assert.notEqual(host.token, guest.token);
  assert.equal((await request({ action: "join" }))[0], 409);
  const exchange = { action: "exchange", from: 0, after: 0 };
  const offer = { kind: "offer", sdp: "offer sdp" };
  const answer = { kind: "answer", sdp: "answer sdp" };
  assert.equal((await request({ ...exchange, token: "wrong", signals: [offer] }))[0], 403);
  assert.equal((await request({ ...exchange, token: guest.token, signals: [offer] }))[0], 400);
  for (let attempt = 0; attempt < 2; attempt++) {
    assert.deepEqual(await request({ ...exchange, token: host.token, signals: [offer] }),
      [200, { received: 1, signals: [] }]);
  }
  assert.deepEqual(await request({ ...exchange, token: guest.token, signals: [answer] }),
    [200, { received: 1, signals: [offer] }]);
  assert.deepEqual(await request({ ...exchange, token: host.token, from: 1, signals: [] }),
    [200, { received: 1, signals: [answer] }]);
});

test("rooms close, expire, and reject malformed batches", async () => {
  const request = fixture();
  const [, host] = await request({ action: "create", iceServers: [] });
  const invalid = { action: "exchange", from: 3, after: 0, signals: [], token: host.token };
  assert.equal((await request(invalid))[0], 400);
  assert.equal((await request({ action: "join" }, 100 + roomMs))[0], 404);
  assert.equal((await request({ action: "close", token: host.token }))[0], 200);
  assert.equal((await request({ action: "join" }))[0], 404);
});
