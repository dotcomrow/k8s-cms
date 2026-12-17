import assert from "node:assert/strict";
import test from "node:test";
import { probePublicHttp, publicProbeErrorCode } from "../dist/public-status-probe.js";

test("retries one transient health probe with a short timeout", async () => {
  const timeouts = [];
  const result = await probePublicHttp("GET", 3_000, async (timeout) => {
    timeouts.push(timeout);
    if (timeouts.length === 1) throw Object.assign(new Error("aborted"), { code: "UND_ERR_ABORTED" });
    return { statusCode: 200 };
  });
  assert.deepEqual(result, { statusCode: 200 });
  assert.deepEqual(timeouts, [3_000, 1_250]);
});

test("returns genuine HTTP error responses immediately", async () => {
  let requests = 0;
  const result = await probePublicHttp("GET", 3_000, async () => {
    requests++;
    return { statusCode: 503 };
  });
  assert.deepEqual(result, { statusCode: 503 });
  assert.equal(requests, 1);
});

test("does not retry a request with side effects or expose an unexpected error message", async () => {
  const transient = Object.assign(new Error("sensitive detail"), { code: "ECONNRESET" });
  const unexpected = new Error("sensitive detail");
  let requests = 0;
  for (const [method, failure] of [["POST", transient], ["GET", unexpected]]) {
    await assert.rejects(probePublicHttp(method, 3_000, async () => {
      requests++;
      throw failure;
    }), (error) => error === failure);
  }
  assert.equal(requests, 2);
  assert.equal(publicProbeErrorCode(unexpected), "unexpected_error");
});
