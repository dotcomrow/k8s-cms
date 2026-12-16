const MAX_STATUS_SCOPES = 64;

export function createPublicStatusCache<T>(
  load: (siteKey: string, releaseChannel: string) => Promise<T>,
  ttlMs: number,
  now: () => number = () => performance.now()
): (siteKey: string, releaseChannel: string) => Promise<T> {
  const entries = new Map<string, { result: Promise<T>; expiresAt: number }>();

  return (siteKey, releaseChannel) => {
    const key = `${siteKey}/${releaseChannel}`;
    const current = entries.get(key);
    if (current && current.expiresAt > now()) {
      return current.result;
    }

    entries.delete(key);
    if (entries.size >= MAX_STATUS_SCOPES) {
      const oldestKey = entries.keys().next().value;
      if (oldestKey !== undefined) entries.delete(oldestKey);
    }

    const entry = {
      result: Promise.resolve().then(() => load(siteKey, releaseChannel)),
      expiresAt: Number.POSITIVE_INFINITY
    };
    entry.result = entry.result.then((result) => {
      entry.expiresAt = now() + ttlMs;
      return result;
    }, (error: unknown) => {
      if (entries.get(key) === entry) entries.delete(key);
      throw error;
    });
    entries.set(key, entry);
    return entry.result;
  };
}
