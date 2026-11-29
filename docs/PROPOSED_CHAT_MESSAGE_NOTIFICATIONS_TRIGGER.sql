-- THE WALL ! — Notifications for incoming chat messages
-- Creates one private notification for the other participant whenever a message is sent.

BEGIN;

CREATE OR REPLACE FUNCTION public.notify_on_creator_message()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_recipient uuid;
BEGIN
  SELECT CASE
    WHEN c.participant_a = NEW.sender_id THEN c.participant_b
    WHEN c.participant_b = NEW.sender_id THEN c.participant_a
    ELSE NULL
  END
  INTO v_recipient
  FROM public.creator_conversations c
  WHERE c.id = NEW.conversation_id;

  IF v_recipient IS NULL THEN
    RETURN NEW;
  END IF;

  INSERT INTO public.wall_notifications
    (recipient_id, notification_type, title, body, link, metadata)
  VALUES
    (v_recipient, 'CHAT_MESSAGE', 'Nuevo mensaje', NEW.body,
     'chat.html?conversation=' || NEW.conversation_id::text,
     jsonb_build_object('conversation_id', NEW.conversation_id, 'message_id', NEW.id));

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_on_creator_message()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_creator_message_notify
  ON public.creator_messages;

CREATE TRIGGER on_creator_message_notify
AFTER INSERT ON public.creator_messages
FOR EACH ROW
EXECUTE FUNCTION public.notify_on_creator_message();

COMMIT;
