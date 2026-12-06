CREATE OR REPLACE FUNCTION public.admin_close_transport_period(
  p_period_type text,
  p_period_start timestamp with time zone,
  p_period_end timestamp with time zone
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_close uuid;
  v_period_end timestamptz;
BEGIN
  IF NOT private.transport_is_admin() THEN
    RAISE EXCEPTION 'admin only';
  END IF;

  IF p_period_type IS NULL
     OR p_period_type NOT IN ('daily','weekly')
     OR p_period_start IS NULL
     OR p_period_end IS NULL
     OR p_period_start >= now() THEN
    RAISE EXCEPTION 'لا يمكن إقفال فترة غير صحيحة أو لم تبدأ بعد.';
  END IF;

  -- Use the database clock when the phone clock is slightly ahead.
  v_period_end := LEAST(p_period_end, now());

  IF v_period_end <= p_period_start THEN
    RAISE EXCEPTION 'لا يمكن إقفال فترة غير صحيحة أو لم تبدأ بعد.';
  END IF;

  -- Serialize close requests for the same period and make retries idempotent.
  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(
      p_period_type || ':' || extract(epoch FROM p_period_start)::text,
      0
    )
  );

  SELECT c.id INTO v_close
  FROM public.transport_period_closes c
  WHERE c.period_type = p_period_type
    AND c.period_start = p_period_start
  ORDER BY c.closed_at DESC
  LIMIT 1;

  IF v_close IS NOT NULL THEN
    RETURN v_close;
  END IF;

  INSERT INTO public.transport_period_closes(
    period_type, period_start, period_end, closed_by
  )
  VALUES (
    p_period_type, p_period_start, v_period_end, (SELECT auth.uid())
  )
  ON CONFLICT(period_type, period_start, period_end) DO NOTHING
  RETURNING id INTO v_close;

  IF v_close IS NULL THEN
    SELECT c.id INTO v_close
    FROM public.transport_period_closes c
    WHERE c.period_type = p_period_type
      AND c.period_start = p_period_start
    ORDER BY c.closed_at DESC
    LIMIT 1;
    RETURN v_close;
  END IF;

  INSERT INTO public.transport_period_close_lines(
    close_id, driver_provider_id, rides_count, fare_total,
    commission_total, paid_total, outstanding_total
  )
  WITH driver_set AS (
    SELECT DISTINCT a.driver_provider_id
    FROM public.transport_ride_accounting a
    WHERE a.completed_at < v_period_end
  ),
  period_totals AS (
    SELECT a.driver_provider_id, count(*)::integer rides_count,
      coalesce(sum(a.fare_collected),0) fare_total,
      coalesce(sum(a.commission_amount),0) commission_total
    FROM public.transport_ride_accounting a
    WHERE a.completed_at >= p_period_start
      AND a.completed_at < v_period_end
    GROUP BY a.driver_provider_id
  ),
  paid_period AS (
    SELECT p.driver_provider_id, coalesce(sum(p.amount_confirmed),0) paid_total
    FROM public.transport_payment_submissions p
    WHERE p.status IN ('confirmed','partially_confirmed')
      AND p.reviewed_at >= p_period_start
      AND p.reviewed_at < v_period_end
    GROUP BY p.driver_provider_id
  ),
  lifetime_due AS (
    SELECT d.driver_provider_id,
      greatest(coalesce(sum(a.commission_amount),0)
        - coalesce((SELECT sum(p.amount_confirmed)
          FROM public.transport_payment_submissions p
          WHERE p.driver_provider_id=d.driver_provider_id
            AND p.status IN ('confirmed','partially_confirmed')),0),0) outstanding_total
    FROM driver_set d
    LEFT JOIN public.transport_ride_accounting a
      ON a.driver_provider_id=d.driver_provider_id
    GROUP BY d.driver_provider_id
  )
  SELECT v_close,d.driver_provider_id,coalesce(pt.rides_count,0),
    coalesce(pt.fare_total,0),coalesce(pt.commission_total,0),
    coalesce(pp.paid_total,0),coalesce(ld.outstanding_total,0)
  FROM driver_set d
  LEFT JOIN period_totals pt USING(driver_provider_id)
  LEFT JOIN paid_period pp USING(driver_provider_id)
  LEFT JOIN lifetime_due ld USING(driver_provider_id);

  IF p_period_type='daily' THEN
    WITH newly_restricted AS (
      INSERT INTO public.transport_driver_restrictions(
        driver_provider_id,is_restricted,reason,restricted_at,restricted_by,updated_at
      )
      SELECT l.driver_provider_id,true,'مستحقات غير مسددة بعد إقفال اليوم',
        (SELECT auth.uid()),(SELECT auth.uid()),now()
      FROM public.transport_period_close_lines l
      WHERE l.close_id=v_close AND l.outstanding_total>0
      ON CONFLICT(driver_provider_id) DO UPDATE SET
        is_restricted=true,reason=excluded.reason,restricted_at=now(),
        restricted_by=(SELECT auth.uid()),updated_at=now()
      WHERE NOT public.transport_driver_restrictions.is_restricted
      RETURNING driver_provider_id
    )
    INSERT INTO public.transport_driver_restriction_events(
      driver_provider_id,action,reason,actor_user_id
    )
    SELECT driver_provider_id,'restricted',
      'مستحقات غير مسددة بعد إقفال اليوم',(SELECT auth.uid())
    FROM newly_restricted;
  END IF;

  RETURN v_close;
END;
$function$;
