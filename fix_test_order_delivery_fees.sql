-- MandadosHN: corregir tarifa de entrega de dos pedidos de prueba.
-- Pedidos #2 y #3 tienen entre 1 y 10 unidades, por lo que corresponde L 100.

UPDATE public.orders AS o
SET delivery_fee = 100
WHERE o.id IN (2, 3)
  AND o.status = 'pending'
  AND o.assigned_driver_id IS NULL
  AND EXISTS (
    SELECT 1
    FROM public.order_items AS oi
    WHERE oi.order_id = o.id
    GROUP BY oi.order_id
    HAVING SUM(oi.quantity) BETWEEN 1 AND 10
  );

-- Verificar el resultado:
SELECT id, status, delivery_fee
FROM public.orders
WHERE id IN (2, 3)
ORDER BY id;
