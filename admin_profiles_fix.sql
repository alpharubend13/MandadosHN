-- MandadosHN: permitir que administracion consulte datos de clientes.
-- Ejecutar una sola vez en Supabase > SQL Editor.
-- La política solo permite lectura a cuentas con app_metadata.role = 'admin'.

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "mandados_admin_read_all_profiles" ON public.profiles;

CREATE POLICY "mandados_admin_read_all_profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING ((SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'admin');

-- Completa perfiles que ya existían antes de activar el guardado desde la tienda.
INSERT INTO public.profiles (id, full_name, phone)
SELECT
  u.id,
  COALESCE(
    NULLIF(u.raw_user_meta_data ->> 'full_name', ''),
    NULLIF(u.raw_user_meta_data ->> 'name', ''),
    ''
  ),
  COALESCE(
    NULLIF(u.raw_user_meta_data ->> 'phone', ''),
    ''
  )
FROM auth.users AS u
WHERE
  COALESCE(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '') <> ''
  OR COALESCE(u.raw_user_meta_data ->> 'phone', '') <> ''
ON CONFLICT (id) DO UPDATE
SET
  full_name = CASE
    WHEN EXCLUDED.full_name <> '' THEN EXCLUDED.full_name
    ELSE public.profiles.full_name
  END,
  phone = CASE
    WHEN EXCLUDED.phone <> '' THEN EXCLUDED.phone
    ELSE public.profiles.phone
  END;
