DROP SCHEMA IF EXISTS directus CASCADE;
CREATE SCHEMA directus;
SET search_path TO directus,public;

CREATE TABLE cms_pages (
  id uuid PRIMARY KEY,
  site_key text NOT NULL,
  release_channel text NOT NULL,
  slug text NOT NULL
);

CREATE TABLE cms_page_blocks (
  id uuid PRIMARY KEY,
  page_id uuid NOT NULL,
  collection text NOT NULL,
  item text NOT NULL,
  slot text,
  site_key text,
  release_channel text,
  page_slug text,
  refresh_target text,
  date_updated timestamptz
);

CREATE TABLE cms_block_module (
  id uuid PRIMARY KEY,
  status text,
  sort integer,
  module_provider text,
  module_key text,
  props_json jsonb,
  site_key text,
  release_channel text,
  page_slug text,
  refresh_target text,
  date_created timestamptz,
  date_updated timestamptz
);

CREATE TABLE cms_block_content_ref (
  id uuid PRIMARY KEY,
  status text,
  sort integer,
  template_key text,
  content_item_id uuid,
  site_key text,
  release_channel text,
  page_slug text,
  refresh_target text
);

CREATE TABLE cms_content_items (
  id uuid PRIMARY KEY,
  status text,
  content_json jsonb,
  site_key text,
  release_channel text,
  content_template_key text
);

CREATE TABLE cms_template_functions (
  id uuid PRIMARY KEY,
  token_key text,
  name text,
  status text,
  function_kind text,
  handler_key text,
  function_config jsonb,
  output_type text,
  description text,
  function_source text,
  review_status text,
  reviewed_by text,
  reviewed_at timestamptz,
  site_key text,
  release_channel text,
  refresh_target text,
  date_created timestamptz,
  date_updated timestamptz
);

INSERT INTO cms_pages(id,site_key,release_channel,slug) VALUES
  ('10000000-0000-0000-0000-000000000001','external','preview','waitlist'),
  ('10000000-0000-0000-0000-000000000002','external','preview','subscribe'),
  ('10000000-0000-0000-0000-000000000003','external','preview','feedback'),
  ('10000000-0000-0000-0000-000000000004','external','preview','contact'),
  ('4bf29054-7aa6-4036-abe2-7d692e4574d2','external','preview','changelog'),
  ('832a0dd9-9dae-45b5-b66a-25467265bf60','external','preview','updates');

INSERT INTO cms_block_module(
  id,status,module_provider,module_key,props_json,site_key,release_channel,page_slug,refresh_target,date_created,date_updated
)
SELECT
  module_id::uuid,'published','mfe','mfe-generic-remote',
  jsonb_build_object(
    'registryKey','mfe-participate',
    'channel','preview',
    'version','sha-de61d0b909b2',
    'manifestUrl','https://cloudflare-mfe-module-registry-service.suncoast.systems/assets/modules/preview/mfe-participate/sha-de61d0b909b2/manifest.json',
    'input',jsonb_build_object('experience',slug,'presentation','page','heading','Preserved ' || slug)
  ),
  'external','preview',slug,'preview',now(),now()
FROM (VALUES
  ('20000000-0000-0000-0000-000000000001','waitlist'),
  ('20000000-0000-0000-0000-000000000002','subscribe'),
  ('20000000-0000-0000-0000-000000000003','feedback'),
  ('20000000-0000-0000-0000-000000000004','contact')
) AS standalone(module_id,slug);

INSERT INTO cms_page_blocks(id,page_id,collection,item,slot,site_key,release_channel,page_slug,refresh_target,date_updated) VALUES
  ('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','cms_block_module','20000000-0000-0000-0000-000000000001','main','external','preview','waitlist','preview',now()),
  ('30000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','cms_block_module','20000000-0000-0000-0000-000000000002','main','external','preview','subscribe','preview',now()),
  ('30000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000003','cms_block_module','20000000-0000-0000-0000-000000000003','main','external','preview','feedback','preview',now()),
  ('30000000-0000-0000-0000-000000000004','10000000-0000-0000-0000-000000000004','cms_block_module','20000000-0000-0000-0000-000000000004','main','external','preview','contact','preview',now()),
  ('85bede3e-d166-4ad6-baf3-8ecf60cf5312','4bf29054-7aa6-4036-abe2-7d692e4574d2','cms_block_module','09d676c9-5401-4e60-9cc8-d788f162f8b2','subscribe','external','preview','changelog','preview',now()),
  ('81448aa9-171b-421b-b378-b3be1665afe6','832a0dd9-9dae-45b5-b66a-25467265bf60','cms_block_module','e17820f2-ef97-41d1-8bb5-ecb211486a7a','subscribe','external','preview','updates','preview',now());

INSERT INTO cms_block_module(
  id,status,sort,module_provider,module_key,props_json,site_key,release_channel,page_slug,refresh_target,date_created,date_updated
) VALUES
  ('09d676c9-5401-4e60-9cc8-d788f162f8b2','published',10,'mfe','mfe-generic-remote',
   '{"registryKey":"mfe-participate","channel":"preview","version":"sha-de61d0b909b2","manifestUrl":"https://cloudflare-mfe-module-registry-service.suncoast.systems/assets/modules/preview/mfe-participate/sha-de61d0b909b2/manifest.json","input":{"experience":"waitlist","presentation":"inline","eyebrow":"Stay informed","heading":"Updates","description":"Preserved description","emailLabel":"Email","emailPlaceholder":"you@example.com","submitLabel":"Subscribe","privacyNotice":"Preserved privacy"}}',
   'external','preview','changelog','preview',now(),now()),
  ('e17820f2-ef97-41d1-8bb5-ecb211486a7a','published',10,'mfe','mfe-generic-remote',
   '{"registryKey":"mfe-participate","channel":"preview","version":"sha-de61d0b909b2","manifestUrl":"https://cloudflare-mfe-module-registry-service.suncoast.systems/assets/modules/preview/mfe-participate/sha-de61d0b909b2/manifest.json","input":{"experience":"waitlist","presentation":"inline","eyebrow":"Stay informed","heading":"Updates","description":"Preserved description","emailLabel":"Email","emailPlaceholder":"you@example.com","submitLabel":"Subscribe","privacyNotice":"Preserved privacy"}}',
   'external','preview','updates','preview',now(),now());
