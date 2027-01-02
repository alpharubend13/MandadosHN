-- MandadosHN: permisos para que cada cliente consulte únicamente sus pedidos.
-- Ejecutar en Supabase SQL Editor.

ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "mandados_customer_read_own_orders" ON public.orders;
CREATE POLICY "mandados_customer_read_own_orders"
ON public.orders
FOR SELECT
TO authenticated
USING (customer_id = (SELECT auth.uid()));

DROP POLICY IF EXISTS "mandados_customer_read_own_order_items" ON public.order_items;
CREATE POLICY "mandados_customer_read_own_order_items"
ON public.order_items
FOR SELECT
TO authenticated
USING (
  EXISTS (
    SELECT 1
    FROM public.orders o
    WHERE o.id = order_items.order_id
      AND o.customer_id = (SELECT auth.uid())
  )
);

-- Activar eventos Realtime de orders sin intentar agregar la tabla dos veces.
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND schemaname = 'public'
      AND tablename = 'orders'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
  END IF;
END
$$;
