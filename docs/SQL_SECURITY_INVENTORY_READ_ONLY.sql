-- THE WALL ! — inventario de seguridad ampliado (SOLO LECTURA)
-- Ejecutar en Supabase SQL Editor.
-- Este script SOLO consulta metadatos de PostgreSQL/Supabase.
-- No crea, modifica ni elimina tablas, políticas, usuarios, pedidos o archivos.
-- No consulta datos personales de auth.users.

-- 1) Todas las tablas públicas y su estado RLS.
SELECT
  n.nspname AS schema_name,
  c.relname AS table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS force_rls
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'public'
  AND c.relkind IN ('r', 'p')
ORDER BY c.relname;

-- 2) Todas las políticas RLS de public y storage.
SELECT
  schemaname,
  tablename,
  policyname,
  permissive,
  roles,
  cmd,
  qual,
  with_check
FROM pg_policies
WHERE schemaname IN ('public', 'storage')
ORDER BY schemaname, tablename, policyname;

-- 3) Permisos de tabla concedidos a anon y authenticated.
SELECT
  table_schema,
  table_name,
  grantee,
  privilege_type
FROM information_schema.role_table_grants
WHERE table_schema IN ('public', 'storage')
  AND grantee IN ('anon', 'authenticated')
ORDER BY table_schema, table_name, grantee, privilege_type;

-- 4) Columnas de las tablas relevantes para cuentas, publicaciones,
-- pedidos, conversaciones y notificaciones. No devuelve filas de datos.
SELECT
  table_schema,
  table_name,
  ordinal_position,
  column_name,
  data_type,
  is_nullable,
  column_default
FROM information_schema.columns
WHERE table_schema = 'public'
  AND table_name IN (
    'profiles',
    'wall_posts',
    'wall_post_media',
    'wall_orders',
    'creator_conversations',
    'creator_messages',
    'wall_notifications'
  )
ORDER BY table_name, ordinal_position;

-- 5) Claves foráneas y comportamiento ON DELETE de las tablas públicas.
-- Es especialmente importante detectar CASCADE, SET NULL y RESTRICT.
SELECT
  child_ns.nspname AS table_schema,
  child.relname AS table_name,
  con.conname AS constraint_name,
  parent_ns.nspname AS referenced_schema,
  parent.relname AS referenced_table,
  CASE con.confdeltype
    WHEN 'a' THEN 'NO ACTION'
    WHEN 'r' THEN 'RESTRICT'
    WHEN 'c' THEN 'CASCADE'
    WHEN 'n' THEN 'SET NULL'
    WHEN 'd' THEN 'SET DEFAULT'
    ELSE con.confdeltype::text
  END AS on_delete,
  pg_get_constraintdef(con.oid) AS definition
FROM pg_constraint con
JOIN pg_class child ON child.oid = con.conrelid
JOIN pg_namespace child_ns ON child_ns.oid = child.relnamespace
JOIN pg_class parent ON parent.oid = con.confrelid
JOIN pg_namespace parent_ns ON parent_ns.oid = parent.relnamespace
WHERE con.contype = 'f'
  AND child_ns.nspname = 'public'
ORDER BY child.relname, con.conname;

-- 6) Triggers de tablas públicas y del alta de usuarios.
SELECT
  event_object_schema,
  event_object_table,
  trigger_name,
  action_timing,
  event_manipulation,
  action_statement
FROM information_schema.triggers
WHERE event_object_schema IN ('public', 'auth')
ORDER BY event_object_schema, event_object_table, trigger_name;

-- 7) Funciones relevantes y sus propiedades de seguridad.
-- Incluye funciones de pedidos, mensajes, notificaciones y cierre de cuenta.
SELECT
  n.nspname AS schema_name,
  p.proname AS function_name,
  pg_get_function_identity_arguments(p.oid) AS arguments,
  p.prosecdef AS security_definer,
  p.proconfig AS function_settings,
  has_function_privilege('anon', p.oid, 'EXECUTE') AS anon_can_execute,
  has_function_privilege('authenticated', p.oid, 'EXECUTE') AS authenticated_can_execute
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname IN ('public', 'auth')
  AND (
    p.proname ILIKE '%account%'
    OR p.proname ILIKE '%close%'
    OR p.proname ILIKE '%delete%'
    OR p.proname ILIKE '%order%'
    OR p.proname ILIKE '%conversation%'
    OR p.proname ILIKE '%message%'
    OR p.proname ILIKE '%notification%'
    OR p.proname ILIKE '%profile%'
  )
ORDER BY n.nspname, p.proname, arguments;

-- 8) Restricciones CHECK y UNIQUE de perfiles y pedidos.
SELECT
  n.nspname AS schema_name,
  t.relname AS table_name,
  con.conname AS constraint_name,
  con.contype AS constraint_type,
  pg_get_constraintdef(con.oid) AS definition
FROM pg_constraint con
JOIN pg_class t ON t.oid = con.conrelid
JOIN pg_namespace n ON n.oid = t.relnamespace
WHERE n.nspname = 'public'
  AND t.relname IN ('profiles', 'wall_orders')
  AND con.contype IN ('c', 'u', 'p')
ORDER BY t.relname, con.conname;

-- 9) Configuración básica de los buckets de Storage.
SELECT
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
FROM storage.buckets
ORDER BY id;

-- Interpretación:
-- * No compartas contraseñas, tokens ni claves secretas.
-- * Revisa especialmente tablas públicas sin RLS, políticas amplias,
--   funciones SECURITY DEFINER sin search_path fijo y FKs con CASCADE.
-- * Un resultado vacío en una consulta de funciones/columnas puede significar
--   que ese objeto aún no existe; no es por sí solo un error.
-- * Este inventario no demuestra que la aplicación sea segura: después habrá
--   que contrastar resultados con reglas de negocio y pruebas por rol.
