-- THE WALL ! — Safe mark-as-read functions
-- Users can only mark their own notifications as read.

BEGIN;

CREATE OR REPLACE FUNCTION public.mark_wall_notification_read(p_notification_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_rows integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión.';
  END IF;

  UPDATE public.wall_notifications
  SET read_at = now()
  WHERE id = p_notification_id
    AND recipient_id = auth.uid()
    AND read_at IS NULL;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows > 0;
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_wall_notification_read(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_wall_notification_read(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.mark_all_wall_notifications_read()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_rows integer;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión.';
  END IF;

  UPDATE public.wall_notifications
  SET read_at = now()
  WHERE recipient_id = auth.uid()
    AND read_at IS NULL;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows;
END;
$function$;

REVOKE ALL ON FUNCTION public.mark_all_wall_notifications_read()
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.mark_all_wall_notifications_read()
  TO authenticated;

COMMIT;
