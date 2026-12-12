import test from "node:test";
import assert from "node:assert/strict";
import { onRequest } from "../functions/api/[[path]].js";
import relay from "../relay/worker.mjs";

test("Pages forwards the connecting IP and preserves a streamed request body", async () => {
  const request = new Request("https://mcgee.arivibes.com/api/speech", {
    method: "POST", headers: { "CF-Connecting-IP": "192.0.2.1", "X-McGee-Client-IP": "other" }, body: "payload",
  });
  const result = await onRequest({ request, env: { RELAY: { async fetch(forwarded) {
    assert.equal(forwarded.headers.get("X-McGee-Client-IP"), "192.0.2.1");
    assert.equal(await forwarded.text(), "payload");
    return new Response("ok");
  } } } });
  assert.equal(await result.text(), "ok");
});

test("each provider route has its own per-IP limit before provider calls", async () => {
  for (const path of ["/api/speech", "/api/narration/responses"]) {
    const req = new Request("https://mcgee.arivibes.com" + path, { method: "POST", headers: { "X-McGee-Client-IP": "192.0.2.1" } });
    const res = await relay.fetch(req, { REQUEST_LIMITER: { async limit({ key }) {
      assert.equal(key, path + ":192.0.2.1");
      return { success: false };
    } } });
    assert.equal(res.status, 429);
    assert.equal(res.headers.get("Retry-After"), "60");
  }
});
