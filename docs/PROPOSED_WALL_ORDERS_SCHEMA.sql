-- THE WALL ! — base segura para pedidos
-- Migración aditiva: crea únicamente la tabla de pedidos.
-- NO activa compras, cobros, reservas de stock ni pagos.
-- Los pedidos solo podrán escribirse más adelante mediante una función
-- segura del servidor que valide precio, vendedor, publicación y existencias.

BEGIN;

CREATE TABLE IF NOT EXISTS public.wall_orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  buyer_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  seller_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE RESTRICT,
  post_id uuid NOT NULL REFERENCES public.wall_posts(id) ON DELETE RESTRICT,

  -- Copia de los datos comerciales en el momento de crear el pedido.
  product_title text NOT NULL,
  product_format text,
  quantity integer NOT NULL,
  unit_price numeric(12,2) NOT NULL,
  currency varchar(3) NOT NULL DEFAULT 'EUR',

  status text NOT NULL DEFAULT 'PENDING_PAYMENT',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT wall_orders_buyer_seller_different
    CHECK (buyer_id <> seller_id),
  CONSTRAINT wall_orders_quantity_positive
    CHECK (quantity > 0),
  CONSTRAINT wall_orders_unit_price_nonnegative
    CHECK (unit_price >= 0),
  CONSTRAINT wall_orders_currency_format
    CHECK (currency ~ '^[A-Z]{3}$'),
  CONSTRAINT wall_orders_product_format_valid
    CHECK (product_format IS NULL OR product_format IN ('PHYSICAL', 'DIGITAL')),
  CONSTRAINT wall_orders_status_valid
    CHECK (status IN (
      'PENDING_PAYMENT',
      'PAID',
      'PROCESSING',
      'SHIPPED',
      'COMPLETED',
      'CANCELLED',
      'REFUNDED'
    ))
);

CREATE INDEX IF NOT EXISTS wall_orders_buyer_created_idx
  ON public.wall_orders (buyer_id, created_at DESC);

CREATE INDEX IF NOT EXISTS wall_orders_seller_created_idx
  ON public.wall_orders (seller_id, created_at DESC);

CREATE INDEX IF NOT EXISTS wall_orders_post_id_idx
  ON public.wall_orders (post_id);

ALTER TABLE public.wall_orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view their own orders"
  ON public.wall_orders;

CREATE POLICY "Users can view their own orders"
  ON public.wall_orders
  FOR SELECT
  TO authenticated
  USING (
    buyer_id = (SELECT auth.uid())
    OR seller_id = (SELECT auth.uid())
  );

-- Los clientes no pueden crear, modificar ni borrar pedidos directamente.
-- Más adelante se habilitará la creación mediante una función segura.
REVOKE ALL ON TABLE public.wall_orders FROM anon, authenticated;
GRANT SELECT ON TABLE public.wall_orders TO authenticated;

COMMENT ON TABLE public.wall_orders IS
  'Pedidos de THE WALL. Escritura directa bloqueada para clientes; crear mediante función segura del servidor.';

COMMIT;

-- Comprobación: debe devolver las columnas de wall_orders.
SELECT
  column_name,
  data_type,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'wall_orders'
ORDER BY ordinal_position;
