const MAX_STATUS_SCOPES = 64;
const FAILED_REFRESH_BACKOFF_MS = 5_000;

type CacheEntry<T> = {
  snapshot?: { result: Promise<T>; expiresAt: number };
  inFlight?: Promise<T>;
  retryAt?: number;
};

export type PublicStatusCache<T> = ((siteKey: string, releaseChannel: string) => Promise<T>) & {
  hasSnapshot(siteKey: string, releaseChannel: string): boolean;
};

export function createPublicStatusCache<T>(
  load: (siteKey: string, releaseChannel: string) => Promise<T>,
  ttlMs: number,
  now: () => number = () => performance.now()
): PublicStatusCache<T> {
  const entries = new Map<string, CacheEntry<T>>();

  const read = ((siteKey: string, releaseChannel: string) => {
    const key = `${siteKey}/${releaseChannel}`;
    const current = entries.get(key);
    const snapshot = current?.snapshot;
    const time = now();
    if (snapshot && snapshot.expiresAt > time) {
      return snapshot.result;
    }

    // A completed public snapshot is always safer and faster than replacing the
    // page with an empty fallback while a refresh is slow or unavailable.
    const stale = snapshot?.result;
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
      entry.snapshot = { result: Promise.resolve(value), expiresAt };
      entry.inFlight = undefined;
      entry.retryAt = undefined;
      return value;
    }, (error: unknown) => {
      entry.inFlight = undefined;
      if (entries.get(key) === entry) {
        if (snapshot) {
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
  }) as PublicStatusCache<T>;
  read.hasSnapshot = (siteKey, releaseChannel) =>
    entries.get(`${siteKey}/${releaseChannel}`)?.snapshot !== undefined;
  return read;
}
