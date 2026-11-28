-- THE WALL ! — creación segura de pedidos a precio fijo
-- Esta migración:
-- 1) añade una caducidad de 15 minutos a los pedidos pendientes;
-- 2) crea una función RPC que valida la publicación y el stock;
-- 3) reserva unidades contando pedidos pendientes no caducados, sin modificar stock_quantity.
-- NO cobra dinero ni confirma pagos. Solo admite publicaciones FIXED_PRICE.
-- Ejecutar únicamente después de revisar el archivo.

BEGIN;

ALTER TABLE public.wall_orders
  ADD COLUMN IF NOT EXISTS expires_at timestamptz
  NOT NULL DEFAULT (now() + interval '15 minutes');

CREATE INDEX IF NOT EXISTS wall_orders_active_reservations_idx
  ON public.wall_orders (post_id, expires_at)
  WHERE status = 'PENDING_PAYMENT';

CREATE OR REPLACE FUNCTION public.create_fixed_price_order(
  p_post_id uuid,
  p_quantity integer
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_buyer_id uuid;
  v_seller_id uuid;
  v_title text;
  v_product_format text;
  v_publication_type text;
  v_visibility public.wall_visibility;
  v_scheduled_at timestamptz;
  v_price numeric(12,2);
  v_currency varchar(3);
  v_stock integer;
  v_reserved integer;
  v_order_id uuid;
BEGIN
  v_buyer_id := auth.uid();

  IF v_buyer_id IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión para realizar un pedido.';
  END IF;

  IF p_post_id IS NULL THEN
    RAISE EXCEPTION 'La publicación indicada no es válida.';
  END IF;

  IF p_quantity IS NULL OR p_quantity < 1 THEN
    RAISE EXCEPTION 'La cantidad debe ser al menos una unidad.';
  END IF;

  -- Bloquea la publicación mientras se comprueba la disponibilidad.
  -- Así, dos solicitudes simultáneas no pueden reservar las mismas unidades.
  SELECT
    p.creator_id,
    COALESCE(p.title, 'Publicación de THE WALL'),
    p.product_format,
    p.publication_type,
    p.visibility,
    p.scheduled_at,
    p.price,
    p.currency,
    p.stock_quantity
  INTO
    v_seller_id,
    v_title,
    v_product_format,
    v_publication_type,
    v_visibility,
    v_scheduled_at,
    v_price,
    v_currency,
    v_stock
  FROM public.wall_posts AS p
  WHERE p.id = p_post_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'No se ha encontrado la publicación.';
  END IF;

  IF v_visibility <> 'PUBLIC'::public.wall_visibility
     AND NOT (
       v_visibility = 'SCHEDULED'::public.wall_visibility
       AND v_scheduled_at IS NOT NULL
       AND v_scheduled_at <= now()
     )
  THEN
    RAISE EXCEPTION 'Esta publicación no está disponible para comprar.';
  END IF;

  IF v_publication_type <> 'FIXED_PRICE' THEN
    RAISE EXCEPTION 'Esta publicación no está configurada para venta a precio fijo.';
  END IF;

  IF v_seller_id = v_buyer_id THEN
    RAISE EXCEPTION 'No puedes comprar tu propia publicación.';
  END IF;

  IF v_price IS NULL OR v_price <= 0 THEN
    RAISE EXCEPTION 'El precio de esta publicación no es válido.';
  END IF;

  IF v_stock IS NULL OR v_stock < 1 THEN
    RAISE EXCEPTION 'Esta publicación no tiene existencias disponibles.';
  END IF;

  IF v_currency IS NULL OR v_currency !~ '^[A-Z]{3}$' THEN
    RAISE EXCEPTION 'La moneda de esta publicación no es válida.';
  END IF;

  IF v_product_format IS NOT NULL
     AND v_product_format NOT IN ('PHYSICAL', 'DIGITAL')
  THEN
    RAISE EXCEPTION 'El formato del producto no es válido.';
  END IF;

  -- Los pedidos pendientes cuya reserva de 15 minutos sigue activa
  -- cuentan como unidades reservadas. Los caducados dejan de contar.
  SELECT COALESCE(SUM(o.quantity), 0)::integer
  INTO v_reserved
  FROM public.wall_orders AS o
  WHERE o.post_id = p_post_id
    AND o.status = 'PENDING_PAYMENT'
    AND o.expires_at > now();

  IF p_quantity > (v_stock - v_reserved) THEN
    RAISE EXCEPTION 'No hay suficientes unidades disponibles para esa cantidad.';
  END IF;

  INSERT INTO public.wall_orders (
    buyer_id,
    seller_id,
    post_id,
    product_title,
    product_format,
    quantity,
    unit_price,
    currency,
    status,
    expires_at
  )
  VALUES (
    v_buyer_id,
    v_seller_id,
    p_post_id,
    v_title,
    v_product_format,
    p_quantity,
    v_price,
    v_currency,
    'PENDING_PAYMENT',
    now() + interval '15 minutes'
  )
  RETURNING id INTO v_order_id;

  RETURN v_order_id;
END;
$function$;

-- Solo usuarios autenticados pueden llamar a la función.
-- La función comprueba auth.uid() internamente y no acepta comprador,
-- vendedor ni precio enviados por el navegador.
REVOKE ALL ON FUNCTION public.create_fixed_price_order(uuid, integer)
  FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.create_fixed_price_order(uuid, integer)
  TO authenticated;

COMMENT ON FUNCTION public.create_fixed_price_order(uuid, integer) IS
  'Crea un pedido pendiente para una publicación pública FIXED_PRICE. Comprueba identidad, precio, vendedor y stock; reserva unidades durante 15 minutos sin descontar stock_quantity. No procesa pagos.';

COMMIT;

-- Comprobación de columnas y permisos de la función.
SELECT
  column_name,
  data_type,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'wall_orders'
  AND column_name = 'expires_at';

SELECT
  has_function_privilege('anon', 'public.create_fixed_price_order(uuid,integer)', 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', 'public.create_fixed_price_order(uuid,integer)', 'EXECUTE') AS authenticated_can_execute;
