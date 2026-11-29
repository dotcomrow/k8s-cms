# Preview changelog SSR binding

This content-data migration registers system.changelog_list for external/preview,
then changes the existing /changelog controls and entries HTML references to
consume the shell's cms_changelog result. It does not create a database,
collections, release records, or workloads. Static labels, CSS, schema,
subscription, hero, and prod channel are preserved. If a template is global,
the migration creates an external preview copy and points only the existing
page block at it. Unexpected/missing content or shared references are guarded;
a mismatch rolls back the transaction and logs a warning without blocking
CMS startup. No sample releases are inserted.

## Deploy and verify

Follow docs/directus-db-change-management.md. This is an idempotent targeted
data migration, not a bulk seed. The postschema script and data mutation
checksum are tracked; the reconcile version is bumped to initiate a normal
rollout. Both directus_operations unique link constraints are unaffected.

Before merge run kubectl apply --dry-run=client on manifests/19-directus-postschema-script.yaml,
manifests/19-directus-postschema-data-mutations.yaml and manifests/20-directus-deployment.yaml
using the real cluster context. Check the branch CI fixture result and
review the live preview page/block/template records before applying.
After Argo sync and rollout verify directus-postschema logs for
"Changelog SSR: verified preview controls, entries and system.changelog_list"
and no warning, reconcile completion, and absence of blocking errors.
If the page was absent or a mismatch was reported, do not claim success;
inspect the existing content and retry a reviewed targeted patch.

Use the existing CMS Cache Refresh manual action for the external preview
target. Confirm /changelog, /changelog?type=fix and combined filters render
without static sample data. With the empty feed, normal empty state is
expected. The source remains the public GitHub JSON feed. A GitHub outage
must display the separate unavailable message.

The runtime migration leaves the production release channel alone. Promote
preview content through the usual CMS release workflow only after verification.
