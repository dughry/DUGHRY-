DO $migration$
DECLARE
  v_definition text;
  v_old text := '        (SELECT auth.uid()),(SELECT auth.uid()),now()';
  v_new text := '        now(),(SELECT auth.uid()),now()';
BEGIN
  SELECT pg_get_functiondef(
    'public.admin_close_transport_period(text,timestamptz,timestamptz)'::regprocedure
  ) INTO v_definition;

  IF strpos(v_definition, v_old) = 0 THEN
    RAISE EXCEPTION 'Expected daily restriction assignment was not found; aborting safely.';
  END IF;

  v_definition := replace(v_definition, v_old, v_new);
  EXECUTE v_definition;
END;
$migration$;
