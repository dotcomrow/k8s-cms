import assert from "node:assert/strict";
import test from "node:test";
import { isKubernetesReadinessRequest, kubernetesReadinessCredentials } from "../dist/kubernetes-readiness.js";

test("accepts the in-cluster API readiness endpoint", () => {
  assert.equal(isKubernetesReadinessRequest("https://kubernetes.default.svc/readyz", "GET", {}, undefined), true);
});

test("denies alternate hosts, paths, query parameters, and TLS settings", () => {
  for (const url of [
    "http://kubernetes.default.svc/readyz",
    "https://kubernetes.default.svc.external.test/readyz",
    "https://kubernetes.default.svc:6443/readyz",
    "https://kubernetes.default.svc/api",
    "https://kubernetes.default.svc/readyz?exclude=etcd",
    "https://kubernetes.default.svc@external.test/readyz",
  ]) {
    assert.equal(isKubernetesReadinessRequest(url, "GET", {}, undefined), false, url);
  }
});

test("denies custom headers, methods, and request bodies", () => {
  const url = "https://kubernetes.default.svc/readyz";
  assert.equal(isKubernetesReadinessRequest(url, "GET", { host: "alternate.test" }, undefined), false);
  assert.equal(isKubernetesReadinessRequest(url, "POST", {}, undefined), false);
  assert.equal(isKubernetesReadinessRequest(url, "GET", {}, null), false);
});

test("loads no service account credentials for a request outside the readiness endpoint", async () => {
  await assert.rejects(kubernetesReadinessCredentials("https://external.test/readyz", "GET", {}, undefined),
    /Invalid Kubernetes readiness probe request/);
});
