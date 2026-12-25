import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const yaml = readFileSync(process.env.DIRECTUS_CONFIG_UNDER_TEST || new URL('../../manifests/10-directus-config.yaml', import.meta.url), 'utf8');
const origin = 'https://cloudflare-mfe-module-registry-service.suncoast.systems';
const extensionNames = ['cms-content-model-select', 'cms-module-props-editor', 'cms-page-blocks-manager'];
function extension(name) {
  const lines = yaml.split('\n');
  const start = lines.indexOf(`  ${name}.index.js: |`);
  assert.ok(start >= 0, `Missing ${name}`);
  const end = lines.findIndex((line, i) => i > start && /^  \S/.test(line));
  return lines.slice(start + 1, end < 0 ? undefined : end).map(line => line.slice(4)).join('\n');
}
function functionSource(source, name) {
  const start = source.indexOf(`    const ${name} = async `);
  assert.ok(start >= 0, `Missing ${name}`);
  const end = source.indexOf('\n    };', start);
  assert.ok(end >= 0, `Missing end of ${name}`);
  return source.slice(start, end + '\n    };'.length);
}
function getRegistryFetch(source, { cached = null, network = {}, calls = [] } = {}) {
  const factory = new Function('asString','asInteger','moduleRegistryCacheTtlMs','readRegistryCache','writeRegistryCache','fetch', `${functionSource(source, 'externalApiGet')}\nreturn externalApiGet;`);
  return factory(v => v == null ? '' : String(v), (v, f) => Number(v) || f, { value: 180000 }, () => cached, () => {}, async (url, options) => { calls.push({ url, options }); return { ok: true, json: async () => network }; });
}
for (const name of extensionNames) {
  test(`${name}: fixed production registry origin and no redirects`, async () => {
    const source = extension(name);
    const getter = source.match(/const moduleRegistryUrl = computed\(\(\) => ([^;]+)\);/);
    assert.ok(getter);
    assert.ok(getter[1] === 'DEFAULT_MODULE_REGISTRY_URL' || getter[1] === `'${origin}'`);
    if (getter[1] === 'DEFAULT_MODULE_REGISTRY_URL') assert.ok(source.includes(`const DEFAULT_MODULE_REGISTRY_URL = '${origin}';`));
    const calls = [];
    const fetchRegistry = getRegistryFetch(source, { network: { ok: true }, calls });
    await assert.rejects(fetchRegistry('https://cloudflare-mfe-module-registry-service-preview.suncoast.systems', '/api/modules'), /Only the production/);
    assert.equal(calls.length, 0);
    assert.deepEqual(await fetchRegistry(origin, '/api/modules', { channel: 'prod' }), { ok: true });
    assert.equal(calls[0].url, `${origin}/api/modules?channel=prod`);
    assert.equal(calls[0].options.redirect, 'error');
  });
}
test('version refresh ignores stale browser data and keeps channel semantics', async () => {
  const editor = extension('cms-module-props-editor');
  const stale = { versions: [{ module_version: 'sha-old', channel: 'prod' }] };
  const fresh = { versions: [{ module_version: 'sha-new', channel: 'prod' }, { module_version: 'sha-new', channel: 'preview' }] };
  const calls = [];
  const registryFetch = getRegistryFetch(editor, { cached: stale, network: fresh, calls });
  assert.deepEqual(await registryFetch(origin, '/api/modules/example', {}, { cacheKey: 'detail' }), stale);
  assert.deepEqual(await registryFetch(origin, '/api/modules/example', {}, { cacheKey: 'detail', fresh: true }), fresh);
  assert.equal(calls.length, 1);
  assert.equal(calls[0].options.cache, 'no-store');
  const detail = { value: { example: stale } };
  const requests = [];
  const ensure = new Function('asString','mfeRegistryDetailByKey','moduleRegistryHasUrl','buildModuleRegistryDetailPath','externalApiGet','moduleRegistryUrl','resolveRegistryChannel','moduleRegistryCacheTtlMs','normalizeObject','parseJsonLike', `${functionSource(editor, 'ensureMfeRegistryDetail')}\nreturn ensureMfeRegistryDetail;`)(String, detail, { value: true }, key => `/api/modules/${key}`, async (base, path, params, config) => { requests.push({ base, path, params, config }); return fresh; }, { value: origin }, () => 'prod', { value: 180000 }, value => value, value => value);
  await ensure('example');
  assert.equal(requests.length, 0);
  await ensure('example', true);
  assert.equal(requests.length, 1);
  assert.equal(requests[0].config.fresh, true);
  assert.deepEqual(detail.value.example, fresh);
  assert.ok(editor.includes('Refresh registry versions'));
  assert.ok(editor.includes('versionRows.filter((row) => toLower(row?.channel) === channelValue)'));
});
