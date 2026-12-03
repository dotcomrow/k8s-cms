SET search_path TO directus,public;
DO $verify$
BEGIN
  IF (SELECT count(*) FROM cms_template_functions WHERE function_kind='runtime')<>4 THEN
    RAISE EXCEPTION 'expected four supported registrations on shared runtime';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_template_functions
    WHERE token_key='system.year'
      AND function_kind='runtime'
      AND handler_key='builtin.current_year'
      AND function_source IS NULL
  ) THEN
    RAISE EXCEPTION 'built-in registration was not migrated';
  END IF;
  IF (SELECT count(*) FROM cms_template_functions
      WHERE token_key IN ('system.article-detail','system.product_catalog','system.changelog_list')
        AND function_kind='runtime'
        AND handler_key IN ('outbound.cms_updates','outbound.cms_products','outbound.cms_changelog')
        AND function_source IS NULL)<>3 THEN
    RAISE EXCEPTION 'outbound registrations were not migrated';
  END IF;
  IF (SELECT function_config#>>'{outbound,query,q}' FROM cms_template_functions WHERE token_key='system.article-detail')
       IS DISTINCT FROM '{{@root.page.params.slug}}' THEN
    RAISE EXCEPTION 'runtime migration changed the function configuration';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_template_functions
    WHERE token_key='system.future'
      AND function_kind='outbound'
      AND handler_key='future_service'
      AND function_source='keep source'
  ) THEN
    RAISE EXCEPTION 'unknown outbound registration was changed';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM cms_template_functions
    WHERE token_key='system.custom'
      AND function_kind='javascript'
      AND handler_key='custom'
      AND function_source='custom source'
  ) THEN
    RAISE EXCEPTION 'custom registration was changed';
  END IF;
END
$verify$;
