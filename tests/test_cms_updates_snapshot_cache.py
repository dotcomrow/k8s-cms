"""Exercise the Updates route from the resolver's deployed ConfigMap source."""

import asyncio
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import AsyncMock, patch

import httpx
import yaml
from fastapi import HTTPException


def load_resolver():
    manifest = Path(__file__).resolve().parents[1] / "manifests/72-cms-content-resolver.yaml"
    with manifest.open() as source:
        config = next(yaml.safe_load_all(source))["data"]
    for module_name in ("updates_snapshot_cache", "updates_resolver_under_test"):
        filename = "app.py" if module_name == "updates_resolver_under_test" else module_name + ".py"
        module = types.ModuleType(module_name)
        sys.modules[module_name] = module
        exec(compile(config[filename], filename, "exec"), module.__dict__)
    return module


resolver = load_resolver()
fetch_from_directus = resolver.fetch_cms_updates
preview = {"site_key": "external", "release_channel": "preview"}


def snapshot(title):
    return {"ok": True, "items": [{"title": title}], "pagination": {"count": 1, "total": 1, "limit": 5, "offset": 0}}


class UpdatesSnapshotTests(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.time = 0
        self.cache = resolver.UpdatesSnapshotCache(now=lambda: self.time, max_entries=2)
        self.load = AsyncMock(return_value=snapshot("Original"))
        self.policy_source = AsyncMock(return_value={"/updates": 300, "/": 300, "/updates/*": 300})
        patches = (
            patch.object(resolver, "_updates_snapshot_cache", self.cache),
            patch.object(resolver, "fetch_cms_updates", self.load),
            patch.object(resolver, "_updates_cache_policies", resolver.UpdatesCachePolicies(now=lambda: self.time)),
            patch.object(resolver, "fetch_updates_cache_policies", self.policy_source),
        )
        for scoped_patch in patches:
            scoped_patch.start()
            self.addCleanup(scoped_patch.stop)
        self.client = httpx.AsyncClient(transport=httpx.ASGITransport(app=resolver.app), base_url="http://resolver.test")
        self.addAsyncCleanup(self.client.aclose)

    async def updates(self, **query):
        response = await self.client.get("/updates", params={"limit": 5, **query})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.headers["cache-control"], "no-store")
        return response.json()

    async def test_same_public_query_shares_one_origin_request(self):
        responses = await asyncio.gather(*(self.updates(**preview, q="  article  ") for _ in range(4)))
        self.assertEqual(responses, [snapshot("Original")] * 4)
        self.assertEqual(await self.updates(**preview, q="article"), snapshot("Original"))
        self.load.assert_awaited_once_with("", "", "article", 5, 0)

    async def test_uses_exact_wildcard_and_filter_policies(self):
        self.policy_source.return_value = {"/updates": 60, "/": 60, "/updates/*": 300, "/updates/live": 0}
        original = await self.updates(**preview)
        self.load.return_value = snapshot("Changed")
        self.assertEqual(await self.updates(**preview, cache_path="/"), original)
        self.assertEqual(await self.updates(**preview, cache_path="/updates"), original)
        self.load.assert_awaited_once()
        article = await self.updates(**preview, cache_path="/updates/article")
        self.assertEqual(article, snapshot("Changed"))

        self.load.return_value = snapshot("Live")
        self.time = 59
        self.assertEqual(await self.updates(**preview, cache_path="/updates"), original)
        self.assertEqual(await self.updates(**preview, cache_path="/updates/live"), snapshot("Live"))
        self.assertEqual(await self.updates(**preview, cache_path="/about"), snapshot("Live"))
        self.assertEqual(await self.updates(**preview, cache_path="/updates?private=1"), snapshot("Live"))
        self.assertEqual(await self.updates(**preview, cache_path="/updates/article"), article)
        self.time = 60
        self.assertEqual(await self.updates(**preview, cache_path="/updates"), original)
        await asyncio.sleep(0)
        self.assertEqual(await self.updates(**preview, cache_path="/updates"), snapshot("Live"))

    async def test_policy_edits_bypass_old_snapshots_and_disabled_pages_fetch_live(self):
        original = await self.updates(**preview)
        self.policy_source.return_value = {"/updates": 0}
        self.load.return_value = snapshot("Fresh")
        self.time = 29
        self.assertEqual(await self.updates(**preview), original)
        self.policy_source.assert_awaited_once()
        self.time = 30
        self.assertEqual(await self.updates(**preview), snapshot("Fresh"))
        self.load.return_value = snapshot("Fresh again")
        self.assertEqual(await self.updates(**preview), snapshot("Fresh again"))
        self.policy_source.return_value = {"/updates": 300}
        self.time = 60
        self.assertEqual(await self.updates(**preview), snapshot("Fresh again"))
        self.assertEqual(self.policy_source.await_count, 3)

    async def test_unavailable_policy_falls_back_to_live_and_rate_limits_retries(self):
        self.policy_source.side_effect = RuntimeError("Directus unavailable")
        self.assertEqual(await self.updates(**preview), snapshot("Original"))
        self.load.return_value = snapshot("Fresh")
        self.assertEqual(await self.updates(**preview), snapshot("Fresh"))
        self.policy_source.assert_awaited_once()
        self.policy_source.side_effect = None
        self.time = 5
        self.assertEqual(await self.updates(**preview), snapshot("Fresh"))
        self.assertEqual(self.policy_source.await_count, 2)

    async def test_policy_refresh_failure_keeps_last_known_cache_policy(self):
        original = await self.updates(**preview)
        self.policy_source.side_effect = RuntimeError("Directus unavailable")
        self.load.return_value = snapshot("Should not be fetched")
        self.time = 30
        self.assertEqual(await self.updates(**preview), original)
        self.assertEqual(self.load.await_count, 1)

    async def test_refreshes_after_five_minutes_and_preserves_complete_snapshot_while_loading(self):
        original = await self.updates(**preview)
        self.time = 299
        self.assertEqual(await self.updates(**preview), original)

        ready = asyncio.Event()
        started = asyncio.Event()

        async def refresh(*args):
            started.set()
            await ready.wait()
            return snapshot("Newly published")

        self.load.side_effect = refresh
        self.time = 300
        self.assertEqual(await self.updates(**preview), original)
        await started.wait()
        self.assertEqual(await self.updates(**preview), original)
        self.assertEqual(self.load.await_count, 2)
        ready.set()
        await asyncio.sleep(0)
        self.assertEqual(await self.updates(**preview), snapshot("Newly published"))

    async def test_keeps_previous_success_during_extended_origin_failure(self):
        original = await self.updates(**preview)
        self.load.side_effect = HTTPException(503, "upstream unavailable")
        self.time = 300
        self.assertEqual(await self.updates(**preview), original)
        await asyncio.sleep(0)
        self.time = 302
        self.assertEqual(await self.updates(**preview), original)
        self.assertEqual(self.load.await_count, 2)
        self.time = 3600
        self.assertEqual(await self.updates(**preview), original)
        await asyncio.sleep(0)
        self.assertEqual(self.load.await_count, 3)
        self.load.side_effect = None
        self.load.return_value = snapshot("Recovered")
        self.time = 3605
        self.assertEqual(await self.updates(**preview), original)
        await asyncio.sleep(0)
        self.assertEqual(await self.updates(**preview), snapshot("Recovered"))

    async def test_filters_and_pages_do_not_share_values_and_capacity_is_bounded(self):
        await self.updates(**preview, q="article", offset=0)
        self.load.return_value = snapshot("Different page")
        self.assertEqual(await self.updates(**preview, q="article", offset=5), snapshot("Different page"))
        self.load.return_value = snapshot("Different filter")
        self.assertEqual(await self.updates(**preview, category="launch"), snapshot("Different filter"))
        self.load.return_value = snapshot("Fetched again")
        self.assertEqual(await self.updates(**preview, q="article", offset=0), snapshot("Fetched again"))
        self.assertEqual(self.load.await_count, 4)

    async def test_legacy_production_and_internal_callers_fetch_fresh(self):
        await self.updates(**preview)
        self.load.return_value = snapshot("Fresh")
        self.assertEqual(await self.updates(site_key="external", release_channel="prod"), snapshot("Fresh"))
        self.assertEqual(await self.updates(site_key="internal", release_channel="preview"), snapshot("Fresh"))
        self.assertEqual(await self.updates(), snapshot("Fresh"))
        self.assertEqual(await self.updates(**preview), snapshot("Original"))
        self.assertEqual(self.load.await_count, 4)

    async def test_rejects_malformed_success_without_losing_legitimate_empty_results(self):
        upstream = AsyncMock()
        upstream.__aenter__.return_value = upstream
        upstream.get.side_effect = [
            httpx.Response(200, request=httpx.Request("GET", "http://directus.test/items/cms_updates"), json={}),
            httpx.Response(200, request=httpx.Request("GET", "http://directus.test/items/cms_updates"),
                           json={"data": [], "meta": {"filter_count": 0}}),
        ]
        with patch.object(resolver.httpx, "AsyncClient", return_value=upstream), \
             patch.object(resolver, "directus_token", AsyncMock(return_value="fixture")):
            with self.assertRaises(HTTPException) as failed:
                await fetch_from_directus(None, None, None, 5, 0)
            self.assertEqual(failed.exception.status_code, 502)
            valid_empty = await fetch_from_directus(None, None, None, 5, 0)
        self.assertEqual(valid_empty, {
            "ok": True, "items": [],
            "pagination": {"limit": 5, "offset": 0, "count": 0, "total": 0},
        })
