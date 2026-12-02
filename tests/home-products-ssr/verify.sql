SET search_path TO directus,public;
DO $verify$
BEGIN
  IF (SELECT count(*) FROM cms_products)<>1 THEN
    RAISE EXCEPTION 'expected one product';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_products
    WHERE app_id='10000000-0000-0000-0000-000000000001'
      AND status='published' AND slug='snapspot' AND name='SnapSpot'
      AND short_description='Request pictures of any location.'
      AND lifecycle_stage='building' AND progress_percent=20
      AND featured=true AND currently_building=true
      AND card_image_url='https://example.com/world-map.png?v:1'
      AND public_href='/snapspot'
      AND site_key='external' AND release_channel='preview' AND refresh_target='preview'
  ) THEN
    RAISE EXCEPTION 'product mapping';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_template_functions
    WHERE token_key='system.product_catalog'
      AND site_key='external' AND release_channel='preview'
      AND status='published' AND function_kind='outbound'
      AND handler_key='cms_products' AND output_type='json'
      AND review_status='approved'
      AND function_config->'outbound'->>'service'='cms_products'
      AND function_config->'outbound'->>'authentication'='service'
      AND function_config#>>'{outbound,query,app_key}'='suncoast-systems'
  ) THEN
    RAISE EXCEPTION 'SSR function';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_content_templates t
    JOIN cms_block_content_ref br ON br.template_id=t.id
    WHERE br.id='50000000-0000-0000-0000-000000000001'
      AND t.site_key='external' AND t.release_channel='preview'
      AND t.template_key='product-showcase'
      AND t.html_template LIKE '%system.product_catalog.featured%'
      AND t.html_template NOT LIKE '%#each content.products%'
      AND t.css='product-css' AND t.content_schema='{"type":"object"}'::jsonb
  ) THEN
    RAISE EXCEPTION 'product template';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_content_templates t
    JOIN cms_block_content_ref br ON br.template_id=t.id
    WHERE br.id='50000000-0000-0000-0000-000000000002'
      AND t.site_key='external' AND t.release_channel='preview'
      AND t.template_key='currently-building'
      AND t.html_template LIKE '%#with system.product_catalog.currently_building%'
      AND t.html_template LIKE '%{{this.name}}%'
      AND t.html_template LIKE '%{{this.description}}%'
      AND t.html_template LIKE '%{{this.progress_percent}}%'
      AND t.html_template LIKE '%{{content.project_link_label}}%'
      AND t.css='building-css' AND t.content_schema='{"type":"object"}'::jsonb
  ) THEN
    RAISE EXCEPTION 'building template';
  END IF;
  IF (SELECT html_template FROM cms_content_templates WHERE id='40000000-0000-0000-0000-000000000001') NOT LIKE '%content.products%' THEN
    RAISE EXCEPTION 'global product template changed';
  END IF;
  IF (SELECT html_template FROM cms_content_templates WHERE id='40000000-0000-0000-0000-000000000002') NOT LIKE '%content.project_name%' THEN
    RAISE EXCEPTION 'global building template changed';
  END IF;
  IF (SELECT html_template FROM cms_content_templates WHERE id='40000000-0000-0000-0000-000000000003')<>'untouched-prod-product' THEN
    RAISE EXCEPTION 'production product template changed';
  END IF;
  IF (SELECT html_template FROM cms_content_templates WHERE id='40000000-0000-0000-0000-000000000004')<>'untouched-prod-building' THEN
    RAISE EXCEPTION 'production building template changed';
  END IF;
  IF (SELECT content_json->'products'->0->>'name' FROM cms_content_items WHERE id='30000000-0000-0000-0000-000000000001')<>'SnapSpot' THEN
    RAISE EXCEPTION 'source content changed';
  END IF;
END $verify$;
