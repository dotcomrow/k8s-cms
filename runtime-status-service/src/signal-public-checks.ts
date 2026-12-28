const publicCheckKeys = new Map([
  ["signal-entry", "website"],
  ["research-api-pods", "research-api"],
  ["research-collection-pods", "collection-worker"],
  ["research-processing-pods", "processing-worker"],
  ["ollama-async", "async-model-service"],
  ["ollama-pods", "ollama"],
  ["openwebui-pods", "openwebui"]
]);

type ResolvedCheck = { key: string; status: string; checkedAt: string };

export function resolveSignalPublicChecks(checks: ResolvedCheck[]) {
  return checks.flatMap((check) => {
    const key = publicCheckKeys.get(check.key);
    return key ? [{ key, status: check.status, checked_at: check.checkedAt }] : [];
  });
}
