const MAX_STATUS_SCOPES = 64;
const FAILED_REFRESH_BACKOFF_MS = 5_000;

type CacheEntry<T> = {
  snapshot?: { result: Promise<T>; expiresAt: number; staleUntil: number };
  inFlight?: Promise<T>;
  retryAt?: number;
};

export function createPublicStatusCache<T>(
  load: (siteKey: string, releaseChannel: string) => Promise<T>,
  ttlMs: number,
  staleGraceMs = 0,
  now: () => number = () => performance.now()
): (siteKey: string, releaseChannel: string) => Promise<T> {
  const entries = new Map<string, CacheEntry<T>>();

  return (siteKey, releaseChannel) => {
    const key = `${siteKey}/${releaseChannel}`;
    const current = entries.get(key);
    const snapshot = current?.snapshot;
    const time = now();
    if (snapshot && snapshot.expiresAt > time) {
      return snapshot.result;
    }

    const stale = snapshot && snapshot.staleUntil > time ? snapshot.result : undefined;
    if (current?.inFlight) {
      return stale ?? current.inFlight;
    }
    if (stale && (current?.retryAt ?? 0) > time) {
      return stale;
    }

    if (!current && entries.size >= MAX_STATUS_SCOPES) {
      const oldestKey = entries.keys().next().value;
      if (oldestKey !== undefined) entries.delete(oldestKey);
    }
    const entry: CacheEntry<T> = current ?? {};
    const refresh = Promise.resolve().then(() => load(siteKey, releaseChannel)).then((value) => {
      const expiresAt = now() + ttlMs;
      entry.snapshot = { result: Promise.resolve(value), expiresAt, staleUntil: expiresAt + staleGraceMs };
      entry.inFlight = undefined;
      entry.retryAt = undefined;
      return value;
    }, (error: unknown) => {
      entry.inFlight = undefined;
      if (entries.get(key) === entry) {
        if (snapshot && snapshot.staleUntil > now()) {
          entry.retryAt = now() + FAILED_REFRESH_BACKOFF_MS;
        } else {
          entries.delete(key);
        }
      }
      throw error;
    });
    entry.inFlight = refresh;
    entries.set(key, entry);
    if (stale) {
      // The request can return the last completed snapshot while this refresh continues.
      void refresh.catch(() => {});
    }
    return stale ?? refresh;
  };
}
