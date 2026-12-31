# Directus DB Change Management

This runbook defines how to make safe database changes for Directus in this repo.

## Scope

This applies to:

- Schema/metadata changes in `manifests/19-directus-postschema-script.yaml`.
- Reconcile execution controls in `manifests/20-directus-deployment.yaml`.
- Access-control bootstrap in `manifests/15-directus-sites.yaml`.
- Embedded Directus extension code in `manifests/10-directus-config.yaml`.

Directus record data is outside the GitOps manifest boundary. It is authored and
stored in the externally hosted Directus database, which is protected by the
database backup process. This includes pages, blocks, content items, products,
updates, layout/template rows, themes, modules, notification/email templates,
translation-language choices, canary definitions, application records,
organization records, platform-app records, and Directus settings values.

## Core Rules

1. Make schema, metadata, access-control, runtime, and Kubernetes changes through
   manifests and Argo sync.
2. Make record-data changes through Directus or an approved database change. Never
   publish record values or record seeds in this repository.
3. Keep schema changes idempotent with `CREATE ... IF NOT EXISTS` and
   `ALTER ... ADD COLUMN IF NOT EXISTS`.
4. Prefer additive/forward-only patches; avoid dropping columns/tables in routine changes.
5. Use retries for DB writes that can race by reusing `_psql_yb_retry`.
6. Respect Directus operation graph constraints:
   `directus.directus_operations.resolve` and `.reject` are unique; do not create fan-in patterns.
7. Keep Directus API calls bounded with connect and total timeouts.

## Reconcile Model

`directus-postschema` uses a patch ledger:

- `directus.schema_patch_log`
- `directus.schema_patch_runs`

Reconcile key:

- `postschema_reconcile_v1`

Reconcile checksum inputs include:

- `DIRECTUS_POSTSCHEMA_RECONCILE_VERSION`
- `sites.yaml` SHA
- postschema script SHA

This means script-only changes are tracked and can re-run without manual DB edits.

## Change Workflow

1. Edit manifests in Git:
   Schema and metadata logic belongs in `manifests/19-directus-postschema-script.yaml`.
   If behavior must re-run regardless of checksum history, bump `DIRECTUS_POSTSCHEMA_RECONCILE_VERSION` in `manifests/20-directus-deployment.yaml`.
2. Validate manifests locally:
   `kubectl apply --dry-run=client -f manifests/19-directus-postschema-script.yaml`
   `kubectl apply --dry-run=client -f manifests/20-directus-deployment.yaml`
3. Sync with ArgoCD.
4. Verify postschema completed:
   `kubectl -n directus logs deploy/directus -c directus-postschema --tail=400`
5. Confirm no blocking errors before operational handoff.

## Required Verification Before Merge

Check logs for:

- No repeated `duplicate key value violates unique constraint "directus_operations_resolve_unique"`
- No repeated `Failed to persist links for operation`
- No long-running/hung token verification loops

Expected terminal state:

- Script reaches completion and idles (or equivalent success markers).

## Troubleshooting

### Symptom: Cache refresh endpoint called, but content stays stale/missing

Check:

1. `directus-postschema` completed flow provisioning.
2. Refresh flows are active for intended site/target.
3. App shell cache key includes site scope (for example `...:external:home`).

Likely causes:

- Flow graph partially provisioned due postschema failure/hang.
- Constraint violations in `directus_operations` link wiring.
- Downstream refresh auth or endpoint failures.

### Symptom: `directus_operations_resolve_unique` errors

Cause:

- Multiple operations linking `resolve` to the same target.

Fix pattern:

- Use single-path token mint op (no multi-attempt fan-in for operation links).
- Clear conflicting `resolve`/`reject` links in-flow before assigning new links.

### Symptom: postschema appears stuck during flow provisioning

Cause:

- Unbounded `curl` call while verifying Directus token or calling Directus API.

Fix pattern:

- Ensure API calls use connect timeout and max time.

## Operational Guardrails

1. Do not hot-edit schema, metadata, access control, or runtime configuration as steady-state practice.
2. Directus record-data changes remain in Directus/the external database and must
   not be mirrored into public manifests.
3. Keep `DIRECTUS_POSTSCHEMA_FORCE_RECONCILE=false` by default.
4. Use `DIRECTUS_POSTSCHEMA_FORCE_RECONCILE=true` only for targeted recovery, then revert.

## PR Checklist For DB Changes

- [ ] Change is idempotent.
- [ ] Unique/foreign key constraints were considered.
- [ ] Retry/timeouts added where needed.
- [ ] Reconcile behavior considered (checksum inputs and/or version bump).
- [ ] Dry-run validation commands executed.
- [ ] Verification steps documented in PR notes.

## Apple sign-in association for managed apps

The new app form can opt into iOS sign-in preparation. In Directus, set the
organization's `settings_json.nativeStore.ios.teamId` and `bundleIdPrefix`.
Set `enabled` to `true` there to prepare iOS sign-in by default. An individual
app can override these settings in `config_json.nativeStore.ios`, including a
`bundleId` and `previewBundleId` if it already has store identities.

App creation and changes to saved hostnames or iOS settings write one published Apple association per hostname in
`cms_content_items`. Production uses the `prod` channel and preview uses
`preview`. The default bundle IDs append the app key to the configured prefix
and add `.preview` for the preview bundle. The shell serves the records at
`/.well-known/apple-app-site-association`. Existing associations stay
editable in Directus, and the app hook preserves records already
configured for a hostname. The Apple bundle itself is prepared separately
by the store workflow.
