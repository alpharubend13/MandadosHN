-- MandadosHN: asignación de transportistas y confirmación segura de entrega.
-- Ejecutar una sola vez en Supabase SQL Editor.
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS assigned_driver_id UUID REFERENCES auth.users(id);
ALTER TABLE public.orders ADD COLUMN IF NOT EXISTS delivered_at TIMESTAMPTZ;

-- El transportista solo puede consultar pedidos asignados a su propio usuario.
DROP POLICY IF EXISTS "mandados_driver_read_assigned_orders" ON public.orders;
CREATE POLICY "mandados_driver_read_assigned_orders"
ON public.orders FOR SELECT TO authenticated
USING (
  assigned_driver_id = (SELECT auth.uid())
  AND (SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'driver'
);

-- Confirmación atómica: solo el transportista asignado puede confirmar un pedido
-- que esté En camino. El servidor guarda estado y hora.
CREATE OR REPLACE FUNCTION public.driver_confirm_delivery(p_order_id BIGINT)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  changed_id BIGINT;
BEGIN
  IF (SELECT auth.jwt()) -> 'app_metadata' ->> 'role' IS DISTINCT FROM 'driver' THEN
    RAISE EXCEPTION 'No tienes permisos de transportista';
  END IF;

  UPDATE public.orders
  SET status = 'delivered',
      delivered_at = NOW()
  WHERE id = p_order_id
    AND assigned_driver_id = (SELECT auth.uid())
    AND status = 'on_the_way'
  RETURNING id INTO changed_id;

  IF changed_id IS NULL THEN
    RETURN FALSE;
  END IF;
  RETURN TRUE;
END;
$$;

REVOKE ALL ON FUNCTION public.driver_confirm_delivery(BIGINT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.driver_confirm_delivery(BIGINT) TO authenticated;
