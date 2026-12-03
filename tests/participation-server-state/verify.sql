SET search_path TO directus,public;

DO $verify$
DECLARE
  count_value integer;
BEGIN
  SELECT count(*) INTO count_value
  FROM cms_block_module
  WHERE props_json->>'version'='sha-b7871cd72347'
    AND props_json->>'manifestUrl'='https://cloudflare-mfe-module-registry-service.suncoast.systems/assets/modules/preview/mfe-participate/sha-b7871cd72347/manifest.json';
  IF count_value <> 6 THEN
    RAISE EXCEPTION 'Expected six modules on the new immutable version, found %', count_value;
  END IF;

  SELECT count(*) INTO count_value
  FROM cms_block_module
  WHERE props_json#>>'{__serverStateBindings,input.initialEnrollment}'='system.participation_enrollment';
  IF count_value <> 4 THEN
    RAISE EXCEPTION 'Expected four server-state bindings, found %', count_value;
  END IF;

  IF EXISTS (
    SELECT 1 FROM cms_block_module
    WHERE page_slug IN ('feedback','contact')
      AND props_json ? '__serverStateBindings'
  ) THEN
    RAISE EXCEPTION 'Feedback and contact must not receive enrollment state';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM cms_block_module
    WHERE page_slug='feedback'
      AND props_json#>>'{input,heading}'='Preserved feedback'
  ) THEN
    RAISE EXCEPTION 'Existing Directus labels were not preserved';
  END IF;

  SELECT count(*) INTO count_value
  FROM cms_template_functions
  WHERE token_key='system.participation_enrollment'
    AND site_key='external'
    AND release_channel='preview'
    AND status='published'
    AND function_kind='runtime'
    AND handler_key='outbound.notification_enrollment'
    AND function_config='{"outbound":{"service":"notification_enrollment","authentication":"service","query":{}}}'::jsonb
    AND output_type='json'
    AND review_status='approved';
  IF count_value <> 1 THEN
    RAISE EXCEPTION 'Expected one approved preview enrollment function, found %', count_value;
  END IF;
END
$verify$;
