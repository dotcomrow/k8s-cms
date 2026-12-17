const TRANSIENT_PROBE_ERRORS = new Set([
  "ECONNRESET",
  "ECONNREFUSED",
  "EAI_AGAIN",
  "ETIMEDOUT",
  "UND_ERR_CONNECT_TIMEOUT",
  "UND_ERR_HEADERS_TIMEOUT",
  "UND_ERR_BODY_TIMEOUT",
  "UND_ERR_SOCKET",
  "UND_ERR_ABORTED",
  "AbortError",
]);

export function publicProbeErrorCode(error: unknown): string {
  if (error instanceof Error) {
    for (const code of [(error as NodeJS.ErrnoException).code, error.name]) {
      if (code && TRANSIENT_PROBE_ERRORS.has(code)) return code;
    }
  }
  return "unexpected_error";
}

export async function probePublicHttp<T>(
  method: string,
  timeoutMs: number,
  request: (timeoutMs: number) => Promise<T>
): Promise<T> {
  try {
    return await request(timeoutMs);
  } catch (error) {
    if ((method !== "GET" && method !== "HEAD") || publicProbeErrorCode(error) === "unexpected_error") {
      throw error;
    }

    return request(Math.min(timeoutMs, 1_250));
  }
}
