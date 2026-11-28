-- THE WALL ! — chat privado entre creadores
-- Migración aditiva: crea conversaciones y mensajes privados.
-- Solo cuentas con profiles.role = 'CREATOR' pueden iniciar conversaciones
-- o enviar mensajes. Los participantes solo pueden leer sus propias conversaciones.
-- Ejecutar en Supabase SQL Editor después de revisar.

BEGIN;

CREATE TABLE IF NOT EXISTS public.creator_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  participant_a uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  participant_b uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT creator_conversations_distinct_participants CHECK (participant_a <> participant_b),
  CONSTRAINT creator_conversations_sorted_participants CHECK (participant_a < participant_b),
  CONSTRAINT creator_conversations_unique_pair UNIQUE (participant_a, participant_b)
);

CREATE TABLE IF NOT EXISTS public.creator_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES public.creator_conversations(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  body text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT creator_messages_body_length CHECK (char_length(btrim(body)) BETWEEN 1 AND 4000)
);

CREATE INDEX IF NOT EXISTS creator_conversations_participant_a_idx
  ON public.creator_conversations (participant_a, updated_at DESC);
CREATE INDEX IF NOT EXISTS creator_conversations_participant_b_idx
  ON public.creator_conversations (participant_b, updated_at DESC);
CREATE INDEX IF NOT EXISTS creator_messages_conversation_created_idx
  ON public.creator_messages (conversation_id, created_at);

ALTER TABLE public.creator_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.creator_messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Creators can view their conversations"
  ON public.creator_conversations;
CREATE POLICY "Creators can view their conversations"
ON public.creator_conversations
FOR SELECT
TO authenticated
USING (
  participant_a = (SELECT auth.uid())
  OR participant_b = (SELECT auth.uid())
);

DROP POLICY IF EXISTS "Creators can view messages in their conversations"
  ON public.creator_messages;
CREATE POLICY "Creators can view messages in their conversations"
ON public.creator_messages
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.creator_conversations c
    WHERE c.id = creator_messages.conversation_id
      AND (
        c.participant_a = (SELECT auth.uid())
        OR c.participant_b = (SELECT auth.uid())
      )
  )
);

DROP POLICY IF EXISTS "Creators can send messages in their conversations"
  ON public.creator_messages;
CREATE POLICY "Creators can send messages in their conversations"
ON public.creator_messages
FOR INSERT
TO authenticated
WITH CHECK (
  sender_id = (SELECT auth.uid())
  AND EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = (SELECT auth.uid())
      AND p.role = 'CREATOR'
  )
  AND EXISTS (
    SELECT 1
    FROM public.creator_conversations c
    WHERE c.id = creator_messages.conversation_id
      AND (
        c.participant_a = (SELECT auth.uid())
        OR c.participant_b = (SELECT auth.uid())
      )
  )
);

REVOKE ALL ON TABLE public.creator_conversations FROM anon, authenticated;
REVOKE ALL ON TABLE public.creator_messages FROM anon, authenticated;
GRANT SELECT ON TABLE public.creator_conversations TO authenticated;
GRANT SELECT, INSERT ON TABLE public.creator_messages TO authenticated;

CREATE OR REPLACE FUNCTION public.create_creator_conversation(p_other_creator_id uuid)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_me uuid;
  v_my_role text;
  v_other_role text;
  v_a uuid;
  v_b uuid;
  v_conversation_id uuid;
BEGIN
  v_me := auth.uid();
  IF v_me IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión para iniciar una conversación.';
  END IF;
  IF p_other_creator_id IS NULL OR p_other_creator_id = v_me THEN
    RAISE EXCEPTION 'Selecciona otro creador para conversar.';
  END IF;

  SELECT p.role INTO v_my_role
  FROM public.profiles p
  WHERE p.id = v_me;

  SELECT p.role INTO v_other_role
  FROM public.profiles p
  WHERE p.id = p_other_creator_id;

  IF v_my_role IS DISTINCT FROM 'CREATOR' THEN
    RAISE EXCEPTION 'Solo las cuentas de creador pueden iniciar conversaciones.';
  END IF;
  IF v_other_role IS DISTINCT FROM 'CREATOR' THEN
    RAISE EXCEPTION 'Solo puedes conversar con otros creadores.';
  END IF;

  IF v_me < p_other_creator_id THEN
    v_a := v_me;
    v_b := p_other_creator_id;
  ELSE
    v_a := p_other_creator_id;
    v_b := v_me;
  END IF;

  INSERT INTO public.creator_conversations (participant_a, participant_b)
  VALUES (v_a, v_b)
  ON CONFLICT (participant_a, participant_b)
  DO UPDATE SET updated_at = now()
  RETURNING id INTO v_conversation_id;

  RETURN v_conversation_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_creator_conversation(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.create_creator_conversation(uuid)
  TO authenticated;

CREATE OR REPLACE FUNCTION public.touch_creator_conversation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  UPDATE public.creator_conversations
  SET updated_at = now()
  WHERE id = NEW.conversation_id;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.touch_creator_conversation()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_creator_message_created
  ON public.creator_messages;
CREATE TRIGGER on_creator_message_created
AFTER INSERT ON public.creator_messages
FOR EACH ROW
EXECUTE FUNCTION public.touch_creator_conversation();

COMMENT ON TABLE public.creator_conversations IS
  'Conversaciones privadas uno a uno entre cuentas CREATOR de THE WALL.';
COMMENT ON TABLE public.creator_messages IS
  'Mensajes privados. RLS limita la lectura a los dos creadores participantes.';

COMMIT;

SELECT
  to_regclass('public.creator_conversations') AS conversations_table,
  to_regclass('public.creator_messages') AS messages_table,
  has_function_privilege('anon', 'public.create_creator_conversation(uuid)', 'EXECUTE') AS anon_can_start_chat,
  has_function_privilege('authenticated', 'public.create_creator_conversation(uuid)', 'EXECUTE') AS authenticated_can_start_chat;
