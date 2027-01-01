-- MandadosHN: recuperar perfiles de clientes antiguos y permitir lectura segura al repartidor.
-- Ejecutar una sola vez en Supabase > SQL Editor.
-- Las políticas RLS existentes siguen limitando qué filas puede consultar cada usuario.

INSERT INTO public.profiles (id, full_name, phone)
SELECT
  u.id,
  COALESCE(NULLIF(u.raw_user_meta_data ->> 'full_name', ''), NULLIF(u.raw_user_meta_data ->> 'name', ''), ''),
  COALESCE(NULLIF(u.raw_user_meta_data ->> 'phone', ''), '')
FROM auth.users AS u
WHERE
  COALESCE(u.raw_user_meta_data ->> 'full_name', u.raw_user_meta_data ->> 'name', '') <> ''
  OR COALESCE(u.raw_user_meta_data ->> 'phone', '') <> ''
ON CONFLICT (id) DO UPDATE
SET
  full_name = CASE WHEN EXCLUDED.full_name <> '' THEN EXCLUDED.full_name ELSE public.profiles.full_name END,
  phone = CASE WHEN EXCLUDED.phone <> '' THEN EXCLUDED.phone ELSE public.profiles.phone END;

GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT SELECT ON TABLE public.order_items TO authenticated;
