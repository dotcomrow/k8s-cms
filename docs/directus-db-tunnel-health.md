# Directus database tunnel health

The Directus database tunnel performs an authenticated PostgreSQL connection and
`SELECT 1` check every 30 seconds. A TCP-only check is insufficient because an
SSH forward can remain connected while PostgreSQL operations through it become
slow enough to exhaust the Directus connection pool.

## Health states

- `healthy`: the authenticated check completed within 750 ms.
- `degraded`: the check succeeded but exceeded 750 ms.
- `critical`: the authenticated check failed or timed out.
- `recovering`: the watchdog is reconnecting the SSH forward.

Three consecutive degraded or critical checks request a tunnel reconnect. A
ten-minute cooldown prevents repeated reconnects when the underlying database or
network remains unhealthy. The Directus process and pod are not restarted.

## Endpoints

The cluster-internal service `directus-db-tunnel-health` exposes:

- `/health.json` for runtime-status HTTP JSON checks.
- `/metrics` for Prometheus-compatible collection.

The JSON response contains only health state, latency, failure counts, timestamps,
and the number of watchdog reconnections. It does not expose database, SSH, or
credential values.

## Logs and alerting

The tunnel emits structured JSON events with
`component=directus-db-tunnel`. Pod logs are already collected by the platform's
logging pipeline. Alert on either of these conditions:

- `status` is `degraded` or `critical` for three consecutive checks.
- `event` is `self_heal` or `disconnect`.

The status page can reference the internal health URL through a configurable
`http_json` check. Status-page records remain Directus-owned content and must not
be added to these public manifests.

## Safe validation

Before rollout:

```sh
kubectl apply --dry-run=client -f manifests/20-directus-deployment.yaml
kubectl apply --dry-run=client -f manifests/30-directus-service.yaml
```

After rollout, verify the health endpoint and confirm that normal samples remain
below the degraded threshold. Do not force a production self-heal merely to test
the watchdog; validate the state transition with an isolated test container or a
non-production manifest rendering.
