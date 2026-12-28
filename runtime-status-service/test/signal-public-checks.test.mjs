import assert from "node:assert/strict";
import test from "node:test";
import { resolveSignalPublicChecks } from "../dist/signal-public-checks.js";

test("projects the seven public Signal checks with independent outcomes", () => {
  const checkedAt = "2026-12-28T13:00:00.000Z";
  const checks = [
    ["signal-entry", "operational", "website"],
    ["research-api-pods", "operational", "research-api"],
    ["research-collection-pods", "degraded", "collection-worker"],
    ["research-processing-pods", "outage", "processing-worker"],
    ["ollama-async", "unknown", "async-model-service"],
    ["ollama-pods", "operational", "ollama"],
    ["openwebui-pods", "operational", "openwebui"]
  ];
  const results = checks.map(([key, status]) => ({ key, status, checkedAt, message: "private detail" }));
  results.push({ key: "private-check", status: "outage", checkedAt, message: "private detail" });
  assert.deepEqual(resolveSignalPublicChecks(results), checks.map(([, status, key]) => ({
    key, status, checked_at: checkedAt
  })));
});
