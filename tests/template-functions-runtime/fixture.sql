DROP SCHEMA IF EXISTS directus CASCADE;
CREATE SCHEMA directus;
SET search_path TO directus,public;

CREATE TABLE cms_template_functions(
  id uuid primary key,
  token_key text,
  name text,
  status text,
  function_kind text,
  handler_key text,
  function_config jsonb,
  function_source text,
  date_updated timestamptz
);

INSERT INTO cms_template_functions(
  id,token_key,name,status,function_kind,handler_key,function_config,function_source,date_updated
) VALUES
('10000000-0000-0000-0000-000000000001','system.year','Year','published','builtin','current_year','{}','legacy source','2026-01-01T00:00:00Z'),
('10000000-0000-0000-0000-000000000002','system.article-detail','Article','published','outbound','current_year','{"outbound":{"service":"cms_updates","query":{"q":"{{@root.page.params.slug}}"}}}','legacy source','2026-01-01T00:00:00Z'),
('10000000-0000-0000-0000-000000000003','system.product_catalog','Products','published','outbound','cms_products','{"outbound":{"service":"cms_products","query":{"limit":12}}}','legacy source','2026-01-01T00:00:00Z'),
('10000000-0000-0000-0000-000000000004','system.changelog_list','Changelog','published','outbound','cms_changelog','{"outbound":{"service":"cms_changelog","query":{"limit":10}}}','legacy source','2026-01-01T00:00:00Z'),
('10000000-0000-0000-0000-000000000005','system.future','Future','published','outbound','future_service','{"outbound":{"service":"future_service"}}','keep source','2026-01-01T00:00:00Z'),
('10000000-0000-0000-0000-000000000006','system.custom','Custom','published','javascript','custom','{}','custom source','2026-01-01T00:00:00Z');
