-- THE WALL ! — publicación comercial: modalidades y datos básicos
-- Revisión: 2026-11-28
-- Migración aditiva: no elimina ni modifica las publicaciones existentes.
-- Los registros actuales quedan como SHOWCASE (solo exposición).
-- Ejecutar en Supabase SQL Editor después de revisar este archivo.

BEGIN;

ALTER TABLE public.wall_posts
  ADD COLUMN IF NOT EXISTS publication_type text NOT NULL DEFAULT 'SHOWCASE',
  ADD COLUMN IF NOT EXISTS product_format text,
  ADD COLUMN IF NOT EXISTS price numeric(12,2),
  ADD COLUMN IF NOT EXISTS currency varchar(3) NOT NULL DEFAULT 'EUR',
  ADD COLUMN IF NOT EXISTS stock_quantity integer,
  ADD COLUMN IF NOT EXISTS auction_start_price numeric(12,2),
  ADD COLUMN IF NOT EXISTS auction_min_increment numeric(12,2),
  ADD COLUMN IF NOT EXISTS auction_starts_at timestamptz,
  ADD COLUMN IF NOT EXISTS auction_ends_at timestamptz,
  ADD COLUMN IF NOT EXISTS auction_max_units_per_winner integer;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.wall_posts'::regclass
      AND conname = 'wall_posts_publication_type_check'
  ) THEN
    ALTER TABLE public.wall_posts
      ADD CONSTRAINT wall_posts_publication_type_check
      CHECK (publication_type IN ('SHOWCASE','FIXED_PRICE','AUCTION'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.wall_posts'::regclass
      AND conname = 'wall_posts_product_format_check'
  ) THEN
    ALTER TABLE public.wall_posts
      ADD CONSTRAINT wall_posts_product_format_check
      CHECK (product_format IS NULL OR product_format IN ('PHYSICAL','DIGITAL'));
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.wall_posts'::regclass
      AND conname = 'wall_posts_price_nonnegative_check'
  ) THEN
    ALTER TABLE public.wall_posts
      ADD CONSTRAINT wall_posts_price_nonnegative_check
      CHECK (price IS NULL OR price >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.wall_posts'::regclass
      AND conname = 'wall_posts_stock_nonnegative_check'
  ) THEN
    ALTER TABLE public.wall_posts
      ADD CONSTRAINT wall_posts_stock_nonnegative_check
      CHECK (stock_quantity IS NULL OR stock_quantity >= 0);
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conrelid = 'public.wall_posts'::regclass
      AND conname = 'wall_posts_auction_values_check'
  ) THEN
    ALTER TABLE public.wall_posts
      ADD CONSTRAINT wall_posts_auction_values_check
      CHECK (
        (auction_start_price IS NULL OR auction_start_price >= 0)
        AND (auction_min_increment IS NULL OR auction_min_increment > 0)
        AND (auction_max_units_per_winner IS NULL OR auction_max_units_per_winner > 0)
      );
  END IF;
END $$;

COMMIT;

-- Verificación de columnas:
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name = 'wall_posts'
  AND column_name IN (
    'publication_type','product_format','price','currency','stock_quantity',
    'auction_start_price','auction_min_increment','auction_starts_at',
    'auction_ends_at','auction_max_units_per_winner'
  )
ORDER BY column_name;

-- Nota: esta migración solo prepara los datos del anuncio.
-- No crea cobros, pedidos ni pujas; esos flujos requieren tablas y políticas RLS
-- específicas y la integración del proveedor de pagos antes de habilitar botones transaccionales.
