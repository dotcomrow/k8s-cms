import assert from "node:assert/strict";
import test from "node:test";
import { createPublicStatusCache } from "../dist/public-status-cache.js";

test("reuses cached results per site and channel until expiration", async () => {
  let time = 0;
  let generation = 0;
  const summary = createPublicStatusCache(async (site, channel) => ({
    site, channel, generation: ++generation
  }), 60_000, () => time);

  const preview = await summary("external", "preview");
  assert.equal(summary.hasSnapshot("external", "preview"), true);
  assert.equal(summary.hasSnapshot("external", "prod"), false);
  assert.notDeepEqual(await summary("external", "prod"), preview);
  assert.notDeepEqual(await summary("internal", "preview"), preview);
  time = 59_999;
  assert.deepEqual(await summary("external", "preview"), preview);
  time = 60_000;
  assert.deepEqual(await summary("external", "preview"), preview);
  await new Promise(resolve => setImmediate(resolve));
  assert.notDeepEqual(await summary("external", "preview"), preview);
  assert.equal(generation, 4);
});

test("shares an in-flight check and starts the TTL after the check finishes", async () => {
  let time = 0;
  let loadCount = 0;
  let finish;
  const pending = new Promise((resolve) => { finish = resolve; });
  const summary = createPublicStatusCache(() => {
    loadCount++;
    return pending;
  }, 60_000, () => time);

  const firstRequest = summary("external", "preview");
  time = 10_000;
  assert.equal(summary("external", "preview"), firstRequest);
  finish("operational");
  assert.equal(await firstRequest, "operational");
  time = 69_999;
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(loadCount, 1);
});

test("retries a failed refresh on the next request", async () => {
  let loadCount = 0;
  const summary = createPublicStatusCache(async () => {
    if (++loadCount === 1) throw new Error("Directus unavailable");
    return "operational";
  }, 60_000);

  await assert.rejects(summary("external", "preview"), /Directus unavailable/);
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(loadCount, 2);
});

test("serves the previous completed snapshot while one refresh runs, then publishes its real outage result", async () => {
  let time = 0;
  let calls = 0;
  let finishRefresh;
  const next = new Promise(resolve => { finishRefresh = resolve; });
  const summary = createPublicStatusCache(async () => ++calls === 1 ? "operational" : next, 60_000, () => time);

  assert.equal(await summary("external", "preview"), "operational");
  time = 60_000;
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(calls, 2);

  time = 80_000;
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(await summary("external", "preview"), "operational");
  finishRefresh("outage");
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(await summary("external", "preview"), "outage");
});

test("backs off a failed background refresh and keeps the last successful snapshot", async () => {
  let time = 0;
  let calls = 0;
  const summary = createPublicStatusCache(async () => {
    if (++calls === 1) return "operational";
    throw new Error("Directus unavailable");
  }, 60_000, () => time);

  assert.equal(await summary("external", "preview"), "operational");
  time = 60_000;
  assert.equal(await summary("external", "preview"), "operational");
  await new Promise(resolve => setImmediate(resolve));
  time = 61_000;
  assert.equal(await summary("external", "preview"), "operational");
  assert.equal(calls, 2);
  time = 66_000;
  assert.equal(await summary("external", "preview"), "operational");
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(calls, 3);
  time = 86_000;
  assert.equal(await summary("external", "preview"), "operational");
  await new Promise(resolve => setImmediate(resolve));
  assert.equal(calls, 4);
});
