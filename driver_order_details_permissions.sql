-- MandadosHN: permisos mínimos para que los repartidores vean los detalles necesarios.
-- Ejecutar en Supabase SQL Editor.

ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "mandados_driver_read_relevant_order_items" ON public.order_items;
CREATE POLICY "mandados_driver_read_relevant_order_items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
  (auth.jwt() -> 'app_metadata' ->> 'role') = 'driver'
  AND EXISTS (
    SELECT 1
    FROM public.orders o
    WHERE o.id = order_items.order_id
      AND (
        (o.status = 'pending' AND o.assigned_driver_id IS NULL)
        OR o.assigned_driver_id = (SELECT auth.uid())
      )
  )
);

DROP POLICY IF EXISTS "mandados_driver_read_assigned_customer_profiles" ON public.profiles;
CREATE POLICY "mandados_driver_read_assigned_customer_profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING (
  (auth.jwt() -> 'app_metadata' ->> 'role') = 'driver'
  AND EXISTS (
    SELECT 1
    FROM public.orders o
    WHERE o.customer_id = profiles.id
      AND o.assigned_driver_id = (SELECT auth.uid())
  )
);

-- Conceder EXECUTE al rol autenticado en todas las sobrecargas existentes
-- de esta función, sin asumir el tipo exacto de p_order_ids.
DO $$
DECLARE fn record;
BEGIN
  FOR fn IN
    SELECT p.oid::regprocedure AS signature
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = 'driver_order_item_counts'
  LOOP
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', fn.signature);
  END LOOP;
END
$$;
