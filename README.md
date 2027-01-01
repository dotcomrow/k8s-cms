# k8s-cms
Suncoast Systems CMS system

## Apply

```sh
kubectl apply -f manifests/
```

## Shell App Content Scope

Each deployed shell app receives `DIRECTUS_CONTENT_APP_ID` from its logical `cms_apps.id` and a `DIRECTUS_CONTENT_SITE_KEY` for the internal/external boundary. Directus page selection uses both values, so the same logical app can maintain separate internal and external page sets without colliding with another app's pages. `platform_apps.cms_app_id` links each site deployment to that logical application.

Site entries in `manifests/15-directus-sites.yaml` are limited to Directus service
identity and read-policy bootstrap for `internal` and `external`. Authored records,
app definitions, and cache-refresh endpoints are managed in Directus. Cache refresh
URLs remain app-specific on `platform_apps` (`production_cache_refresh_url` and
`preview_cache_refresh_url`). Generated URLs refresh the home page without
clearing other pages. The shell’s scheduled warmer refreshes the other public
URLs in the background.

## Platform Organization Management

The postschema reconcile creates Directus-managed registry collections for the internal Organization Management workflow: `cms_apps`, `platform_organizations`, `platform_apps`, `platform_app_operations`, and `platform_app_operation_steps`. `cms_apps` owns content across site boundaries; `platform_apps` represents deployable internal or external sites. These store non-secret desired state, operation history, and sanitized step status only; deployment credentials stay server-side in the platform deploy service.

The repository defines these collections and their editor metadata but does not
seed application, organization, or platform-app records. Those records are created
and maintained in Directus.

Directus site entries can opt into platform registry permissions with `platform_management.enabled: true`. The GraphQL audience alias used by the internal MFE is bound to the external site token today, so that site entry carries the platform-management grant while browser traffic still enters through Hasura and Gravitee.

## Platform Deploy Runtime

The platform deploy API service, Flink preparation job, runtime manifests, and
runtime image workflows now live in `platform-deploy-runtime`.

This repo still owns the Directus-managed registry collections used by
Organization Management: `platform_organizations`, `platform_apps`,
`platform_app_operations`, and `platform_app_operation_steps`.

## Docs

- `docs/directus-dynamic-selectors.md` - pattern for live Directus template/slot dropdowns used by pages/blocks.
- `docs/directus-db-change-management.md` - runbook for safe Directus DB schema/data/flow changes through GitOps.
- `docs/directus-image-action-openapi.yaml` - OpenAPI spec for the in-cluster image service used by Hasura actions.
- `docs/vm-stats-service-openapi.yaml` - OpenAPI spec for the VM stats reporting endpoints.
- `docs/cloud-billing-service-openapi.yaml` - OpenAPI spec for the cloud billing aggregation API and Hasura action.
- `docs/ui-module-contract.md` - universal module contract for page components and MFEs with mandatory async configuration.
- `docs/schemas/ui-module-definition.schema.json` - JSON Schema for module definition manifests produced by module repos.
- `docs/schemas/ui-module-instance.schema.json` - JSON Schema for per-page module instances stored in CMS.
- `docs/schemas/ui-module-event-envelope.schema.json` - JSON Schema for module event/message envelopes.
- `AGENTS.md` - mandatory instructions for AI agents, including required use of the DB change-management runbook.

## New: VM reporting endpoint

This service now includes a reporting framework for gathering VM health from one or more configured targets via SSH and Postgres querying.

- `GET /stats` -> gathers all default collectors (storage, system, hardware, processes, running services, ports, sessions, log files).
- `GET /stats?collector=storage` -> only the storage collector.
- `GET /stats?collector=hardware` or `GET /stats/sections/hardware` -> detailed CPU, DMI/platform, PCI, USB, block-device, and NIC inventory (`hardware_raw=false` suppresses verbose raw command output).
- `GET /stats?collector=services` -> running services by default.
- `GET /stats?collector=services&state=all` -> all services.
- `GET /stats?collector=processes&limit=50` -> top 50 processes by CPU.
- `GET /stats?collector=service_logs&service=directus&lines=200` -> today's service logs by default.
- `GET /stats?collector=service_logs&service=directus&range=all&level=error` -> error-only service logs across the available journal.
- `GET /stats?collector=sessions&scope=db` -> PostgreSQL session stats.
- `GET /stats?collector=sessions&scope=ssh` -> SSH login/session stats.
- `GET /stats?collector=all` -> same as no collector param.
- `POST /hasura/actions/stats` -> Hasura action payload wrapper around `getStats`.
- `GET /openapi.json` -> machine-readable OpenAPI for Gravitee/Hasura integration.

The VM stats code is now fully separated into the dedicated Kubernetes service (`manifests/71-vm-stats-service.yaml`)
and source directory (`vm-stats-service/`). The GitHub profile service file (`github-profile-service/src/server.ts`) is restored to
profile-only behavior.

The VM stats service is a dedicated Kubernetes service with Gravitee/Hasura discovery annotations.

For local/service discovery:
- VM stats: discover via `/vm-stats` context-path on Gravitee
- OpenAPI: `/openapi.json` from `vm-stats-service` service route

### Env vars for reporting

- `REPORTING_ENABLED` (`true`/`false`, default `false`)
- `REPORTING_REQUIRE_API_KEY` (`true`/`false`, default `true`)
- `REPORTING_SYSTEM_ID` (`oracle-db` default; used when `REPORTING_SYSTEMS_JSON` is unset)
- `REPORTING_SYSTEMS_JSON` (optional JSON array for multi-vm targeting; set through `vm-stats-service-targets` ConfigMap in `manifests/71-vm-stats-service.yaml`)
- `REPORTING_SSH_HOST` (required, e.g. `oracle-db-vm-ip`)
- `REPORTING_SSH_USER` (default `opc`)
- `REPORTING_SSH_KEY_PATH` (preferred) or `REPORTING_SSH_KEY` (inline key body)
- `REPORTING_SSH_PORT` (default `22`)
- `REPORTING_STRICT_HOST_KEY` (`true`/`false`, default `false`)
- `REPORTING_COMMAND_TIMEOUT_MS` (default `25000`)
- `REPORTING_CONNECT_TIMEOUT_MS` (default `12000`)
- `REPORTING_DB_HOST` (default `127.0.0.1`)
- `REPORTING_DB_PORT` (default `5432`)
- `REPORTING_DB_NAME` (default `directus`)
- `REPORTING_DB_USER` (default `postgres`)
- `REPORTING_DB_PASSWORD` (optional; if missing db sessions collector returns config error)
- `OPENAPI_SERVER_URL` (optional; sets `servers[].url` in `/openapi.json`, default `/`)

In this workspace, the default `REPORTING_SYSTEMS_JSON` is set in `manifests/71-vm-stats-service.yaml` to the Oracle VM target (`oracle-db`), using:

- `ssh_host`: `129.151.63.67`
- `db_host`: `127.0.0.1` (through the SSH tunnel)
- `db_user`: `directus_app_k7m2v9q4x6r1t8h3`

For collector metadata and thresholds, see `vm-stats-service/src/server.ts` env parsing section.

### Available collectors

- `storage` (storage utilization + threshold state)
- `system` (load, memory, swap)
- `hardware` (CPU details, cache/topology, DMI/platform, PCI, USB, block devices, network adapters)
- `processes` (top processes)
- `services` (systemd services; default `state=running`, use `state=all` for all units)
- `ports` (listening ports and process owners)
- `sessions` (`scope=db|ssh|all`, `limit=<n>`)
- `service_logs` (`service=<unit>`, `lines=<n>`, `range=today|all`, `level=all|warning|error`, `since=<timestamp>`)

## Cloud billing service

The cloud billing backend for the Internal Operations MFE lives in `cloud-billing-service/` and is deployed by `manifests/74-cloud-billing-service.yaml`.

- REST summary: `GET /billing/summary`
- Service metadata: `GET /billing/services`
- Hasura action: `POST /hasura/actions/billing`
- OpenAPI: `GET /openapi.json`
- Gravitee context path: `/cloud-billing`

Billing service definitions are stored in the `cloud-billing-service-config` ConfigMap as `BILLING_SERVICES_JSON`. Provider credentials are injected through optional Kubernetes Secrets:

- `cloud-billing-service-aws`
- `cloud-billing-service-azure`
- `cloud-billing-service-gcp`
- `cloud-billing-service-oci`
- `cloud-billing-service-serverpronto`

Billing runtime env vars:

- `BILLING_SERVICES_JSON` or `BILLING_CONFIG_FILE` - configurable service definitions.
- `BILLING_SHARED_BEARER_TOKEN` - optional shared bearer token for direct service calls.
- `CACHE_TTL_SECONDS`, `REQUEST_TIMEOUT_MS`, `DEFAULT_CURRENCY`, `CORS_ALLOW_ORIGIN`, `OPENAPI_SERVER_URL` - runtime behavior and API metadata.

Generic providers without billing APIs use `adapter: "generic"` and can read costs from direct config values or env-backed Secret keys. The ServerPronto Miami colocation entry reads:

- `monthly-recurring-cost` -> `SERVERPRONTO_MONTHLY_RECURRING_COST`
- `month-to-date-cost` -> `SERVERPRONTO_MONTH_TO_DATE_COST`
- `previous-month-cost` -> `SERVERPRONTO_PREVIOUS_MONTH_COST`
- `billing-breakdown-json` -> `SERVERPRONTO_BILLING_BREAKDOWN_JSON`

For portal-only vendors, keep browser automation or AI screen parsing in a scheduled ingestion job that writes these generic billing values. Do not put portal scraping in the request path for `/billing/summary`.

## License

Original work in this repository is licensed under the
[GNU Affero General Public License, version 3 only](LICENSE) (`AGPL-3.0-only`).
Third-party materials and files with separate license notices retain their own terms.
