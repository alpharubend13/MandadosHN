-- MandadosHN: permitir que transportistas vean los detalles de pedidos disponibles.
-- Ejecutar en Supabase SQL Editor.
-- Solo usuarios con app_metadata.role = 'driver' pueden acceder a estos datos.
-- order_items solo se expone cuando pertenece a un pedido pendiente sin asignar
-- o a un pedido asignado al propio transportista.

DROP POLICY IF EXISTS "mandados_driver_read_available_customer_profiles" ON public.profiles;
CREATE POLICY "mandados_driver_read_available_customer_profiles"
ON public.profiles
FOR SELECT
TO authenticated
USING (
  (SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'driver'
  AND EXISTS (
    SELECT 1
    FROM public.orders o
    WHERE o.customer_id = profiles.id
      AND (
        (o.status = 'pending' AND o.assigned_driver_id IS NULL)
        OR o.assigned_driver_id = (SELECT auth.uid())
      )
  )
);

DROP POLICY IF EXISTS "mandados_driver_read_available_order_items" ON public.order_items;
CREATE POLICY "mandados_driver_read_available_order_items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.orders o
    WHERE o.id = order_items.order_id
      AND (
        (
          (SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'driver'
          AND o.status = 'pending'
          AND o.assigned_driver_id IS NULL
        )
        OR (
          (SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'driver'
          AND o.assigned_driver_id = (SELECT auth.uid())
        )
      )
  )
);

GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT SELECT ON TABLE public.order_items TO authenticated;
