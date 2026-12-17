import { readFile } from "node:fs/promises";
import { Agent } from "undici";

const SERVICE_ACCOUNT_DIR = "/var/run/secrets/kubernetes.io/serviceaccount";
const READY_URL = "https://kubernetes.default.svc/readyz";

let readinessDispatcher: Agent | undefined;

export function isKubernetesReadinessRequest(
  url: string,
  method: string,
  headers: Record<string, string>,
  body: unknown
): boolean {
  return url === READY_URL && method === "GET" && Object.keys(headers).length === 0 && body === undefined;
}

export async function kubernetesReadinessCredentials(
  url: string,
  method: string,
  headers: Record<string, string>,
  body: unknown
): Promise<{
  dispatcher: Agent;
  authorization: string;
}> {
  if (!isKubernetesReadinessRequest(url, method, headers, body)) {
    throw new Error("Invalid Kubernetes readiness probe request");
  }

  const token = (await readFile(`${SERVICE_ACCOUNT_DIR}/token`, "utf8")).trim();
  if (!token) throw new Error("Kubernetes readiness token is unavailable");

  if (!readinessDispatcher) {
    const ca = await readFile(`${SERVICE_ACCOUNT_DIR}/ca.crt`);
    readinessDispatcher ??= new Agent({ connect: { ca } });
  }

  return { dispatcher: readinessDispatcher, authorization: `Bearer ${token}` };
}
