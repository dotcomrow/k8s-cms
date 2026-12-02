DROP SCHEMA IF EXISTS directus CASCADE;
CREATE SCHEMA directus;
SET search_path TO directus,public;

CREATE TABLE cms_apps(
  id uuid primary key,
  app_key text,
  status text,
  display_name text,
  description text,
  date_created timestamptz,
  date_updated timestamptz
);
CREATE TABLE cms_pages(
  id uuid primary key,
  app_id uuid,
  slug text,
  site_key text,
  release_channel text,
  layout_template_key text
);
CREATE TABLE cms_page_blocks(page_id uuid,collection text,item text,slot text);
CREATE TABLE cms_block_content_ref(
  id uuid primary key,
  template_id uuid,
  template_key text,
  content_item_id uuid,
  date_updated timestamptz
);
CREATE TABLE cms_content_items(
  id uuid primary key,
  content_json jsonb
);
CREATE TABLE cms_content_templates(
  id uuid primary key,
  template_key text,
  name text,
  status text,
  html_template text,
  css text,
  content_schema jsonb,
  site_key text,
  release_channel text,
  refresh_target text,
  date_created timestamptz,
  date_updated timestamptz
);
CREATE UNIQUE INDEX tpl_site ON cms_content_templates(site_key,release_channel,template_key)
WHERE site_key IS NOT NULL AND btrim(site_key)<>'';
CREATE UNIQUE INDEX tpl_global ON cms_content_templates(release_channel,template_key)
WHERE site_key IS NULL OR btrim(site_key)='';
CREATE TABLE cms_template_functions(
  id uuid primary key,
  token_key text,
  name text,
  status text,
  function_kind text,
  handler_key text,
  function_config jsonb,
  output_type text,
  description text,
  review_status text,
  reviewed_by text,
  reviewed_at timestamptz,
  site_key text,
  release_channel text,
  refresh_target text,
  date_created timestamptz,
  date_updated timestamptz
);
CREATE UNIQUE INDEX fn_site ON cms_template_functions(site_key,release_channel,token_key);
CREATE TABLE cms_products(
  id uuid primary key,
  app_id uuid not null,
  status text not null,
  slug text not null,
  name text not null,
  short_description text,
  description text,
  lifecycle_stage text not null,
  progress_percent integer not null,
  featured boolean not null,
  currently_building boolean not null,
  card_image uuid,
  card_image_url text,
  card_image_alt text,
  public_href text,
  sort integer,
  site_key text not null,
  release_channel text not null,
  refresh_target text not null,
  published_at timestamptz,
  date_created timestamptz,
  date_updated timestamptz
);
CREATE UNIQUE INDEX product_scope_slug ON cms_products(app_id,site_key,release_channel,slug);

INSERT INTO cms_apps(id,app_key,status,display_name) VALUES
('10000000-0000-0000-0000-000000000001','suncoast-systems','active','Suncoast Systems'),
('10000000-0000-0000-0000-000000000002','research','active','Research');
INSERT INTO cms_pages VALUES
('20000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','home','external','preview','studio-home'),
('20000000-0000-0000-0000-000000000002','10000000-0000-0000-0000-000000000002','home','external','preview','spa-fullscreen-mfe'),
('20000000-0000-0000-0000-000000000003','10000000-0000-0000-0000-000000000001','home','external','prod','studio-home');
INSERT INTO cms_content_items VALUES
('30000000-0000-0000-0000-000000000001','{"title":"Products","products":[{"href":"/snapspot","name":"SnapSpot","image":"https://example.com/world-map.png?v:1","status":"New","description":"Request pictures of any location."}]}'::jsonb),
('30000000-0000-0000-0000-000000000002','{"title":"Currently Building","progress_percent":20,"project_name":"project"}'::jsonb);
INSERT INTO cms_content_templates(id,template_key,name,status,html_template,css,content_schema,site_key,release_channel,refresh_target) VALUES
('40000000-0000-0000-0000-000000000001','product-showcase','Product Showcase','published','<div>{{#each content.products}}{{this.name}}{{this.image}}{{/each}}</div>','product-css','{"type":"object"}',NULL,'preview','both'),
('40000000-0000-0000-0000-000000000002','currently-building','Currently Building','published',E'<section>\n    <article class="currently-building__project">{{content.status}}{{content.project_name}}{{content.stage}}{{content.project_description}}{{content.progress_value}}{{content.progress_percent}}{{content.project_href}}{{content.project_link_label}}</article>\n</section>','building-css','{"type":"object"}',NULL,'preview','both'),
('40000000-0000-0000-0000-000000000003','product-showcase','Product Showcase Prod','published','untouched-prod-product','prod-product-css','{}',NULL,'prod','both'),
('40000000-0000-0000-0000-000000000004','currently-building','Currently Building Prod','published','untouched-prod-building','prod-building-css','{}',NULL,'prod','both');
INSERT INTO cms_block_content_ref VALUES
('50000000-0000-0000-0000-000000000001',NULL,'product-showcase','30000000-0000-0000-0000-000000000001',NULL),
('50000000-0000-0000-0000-000000000002',NULL,'currently-building','30000000-0000-0000-0000-000000000002',NULL);
INSERT INTO cms_page_blocks VALUES
('20000000-0000-0000-0000-000000000001','cms_block_content_ref','50000000-0000-0000-0000-000000000001','products'),
('20000000-0000-0000-0000-000000000001','cms_block_content_ref','50000000-0000-0000-0000-000000000002','building');
