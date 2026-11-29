CREATE SCHEMA directus;
SET search_path TO directus,public;
CREATE TABLE cms_pages(id uuid primary key,slug text,site_key text,release_channel text);
CREATE TABLE cms_page_blocks(page_id uuid,collection text,item text,slot text);
CREATE TABLE cms_block_content_ref(id uuid primary key,template_id uuid,template_key text,date_updated timestamptz);
CREATE TABLE cms_content_templates(id uuid primary key,template_key text,name text,status text,html_template text,css text,content_schema jsonb,site_key text,release_channel text,refresh_target text,date_created timestamptz,date_updated timestamptz);
CREATE UNIQUE INDEX tpl_site ON cms_content_templates(site_key,release_channel,template_key) WHERE site_key IS NOT NULL AND btrim(site_key)<>'';
CREATE UNIQUE INDEX tpl_global ON cms_content_templates(release_channel,template_key) WHERE site_key IS NULL OR btrim(site_key)='';
CREATE TABLE cms_template_functions(id uuid primary key,token_key text,name text,status text,function_kind text,handler_key text,function_config jsonb,output_type text,description text,review_status text,reviewed_by text,reviewed_at timestamptz,site_key text,release_channel text,refresh_target text,date_created timestamptz,date_updated timestamptz);
CREATE UNIQUE INDEX fn_site ON cms_template_functions(site_key,release_channel,token_key);
INSERT INTO cms_pages VALUES('10000000-0000-0000-0000-000000000001','changelog','external','preview'),('10000000-0000-0000-0000-000000000002','changelog','external','prod'),('10000000-0000-0000-0000-000000000003','other','internal','preview');
INSERT INTO cms_content_templates(id,template_key,name,status,html_template,css,content_schema,site_key,release_channel) VALUES
('20000000-0000-0000-0000-000000000001','changelog-controls','Controls','published','{{#each content.filters}}{{href}}{{/each}}{{#each content.products}}{{label}}{{/each}}{{@root.page.query.type}}{{@root.page.query.product}}{{@root.page.query.q}}','unchanged-css','{}','external','preview'),
('20000000-0000-0000-0000-000000000002','changelog-entries','Entries','published','{{#each content.groups}}{{label}}{{/each}}{{#if content.pagination}}{{content.pagination.next_href}}{{content.pagination_aria_label}}{{/if}}{{@root.content.clear_href}}','unchanged-css','{}',NULL,'preview'),
('20000000-0000-0000-0000-000000000003','changelog-controls','Prod','published','untouched-prod','prod-css','{}','external','prod');
INSERT INTO cms_block_content_ref VALUES
('30000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','changelog-controls',NULL),
('30000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000002','changelog-entries',NULL),
('30000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000003','changelog-controls',NULL),
('30000000-0000-0000-0000-000000000004','20000000-0000-0000-0000-000000000002','changelog-entries',NULL);
INSERT INTO cms_page_blocks VALUES
('10000000-0000-0000-0000-000000000001','cms_block_content_ref','30000000-0000-0000-0000-000000000001','controls'),
('10000000-0000-0000-0000-000000000001','cms_block_content_ref','30000000-0000-0000-0000-000000000002','entries'),
('10000000-0000-0000-0000-000000000002','cms_block_content_ref','30000000-0000-0000-0000-000000000003','controls'),
('10000000-0000-0000-0000-000000000003','cms_block_content_ref','30000000-0000-0000-0000-000000000004','entries');
