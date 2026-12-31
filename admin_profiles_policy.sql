-- MandadosHN: permitir que el panel administrativo consulte los datos básicos de clientes.
-- Ejecutar una sola vez en Supabase > SQL Editor.
-- No habilita acceso público: solo usuarios autenticados con app_metadata.role = 'admin'.

CREATE POLICY "mandados_admin_read_customer_profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING ((SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'admin');
