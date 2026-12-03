SET search_path TO directus,public;
DO $verify$
BEGIN
 IF (SELECT count(*) FROM cms_template_functions WHERE token_key='system.changelog_list' AND site_key='external' AND release_channel='preview' AND function_kind='runtime' AND handler_key='outbound.cms_changelog' AND function_config->'outbound'->>'service'='cms_changelog')<>1 THEN RAISE EXCEPTION 'function'; END IF;
 IF (SELECT count(*) FROM cms_content_templates WHERE site_key='external' AND release_channel='preview')<>2 THEN RAISE EXCEPTION 'scope'; END IF;
 IF NOT EXISTS (SELECT 1 FROM cms_content_templates WHERE template_key='changelog-controls' AND release_channel='preview' AND site_key='external' AND html_template LIKE '%system.changelog_list.selected.q%' AND html_template NOT LIKE '%@root.page.query.%' AND css='unchanged-css') THEN RAISE EXCEPTION 'controls'; END IF;
 IF NOT EXISTS (SELECT 1 FROM cms_content_templates t JOIN cms_block_content_ref b ON b.template_id=t.id WHERE b.id='30000000-0000-0000-0000-000000000002' AND t.site_key='external' AND t.release_channel='preview' AND t.html_template LIKE '%system.changelog_list.groups%' AND t.html_template LIKE '%system.changelog_list.has_pagination%' AND t.html_template LIKE '%content.pagination_aria_label%' AND t.html_template LIKE '%system.changelog_list.ok%' AND t.css='unchanged-css') THEN RAISE EXCEPTION 'entries'; END IF;
 IF (SELECT html_template FROM cms_content_templates WHERE id='20000000-0000-0000-0000-000000000002') NOT LIKE '%content.groups%' THEN RAISE EXCEPTION 'global changed'; END IF;
 IF (SELECT html_template FROM cms_content_templates WHERE id='20000000-0000-0000-0000-000000000003')<>'untouched-prod' THEN RAISE EXCEPTION 'prod changed'; END IF;
END $verify$;
