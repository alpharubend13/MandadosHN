-- MandadosHN: distribución de la tarifa de servicio entre plataforma y repartidor.
-- Ejecutar en Supabase SQL Editor antes de desplegar la actualización de los paneles.

CREATE TABLE IF NOT EXISTS public.app_settings (
  id BIGINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  platform_commission_percent NUMERIC(5,2) NOT NULL DEFAULT 50
    CHECK (platform_commission_percent >= 0 AND platform_commission_percent <= 100),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO public.app_settings (id, platform_commission_percent)
VALUES (1, 50)
ON CONFLICT (id) DO NOTHING;

ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "admin_manage_app_settings" ON public.app_settings;
CREATE POLICY "admin_manage_app_settings"
ON public.app_settings FOR ALL TO authenticated
USING ((SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'admin')
WITH CHECK ((SELECT auth.jwt()) -> 'app_metadata' ->> 'role' = 'admin');

GRANT SELECT, INSERT, UPDATE ON public.app_settings TO authenticated;

ALTER TABLE public.orders
  ADD COLUMN IF NOT EXISTS platform_commission_percent NUMERIC(5,2) NOT NULL DEFAULT 50,
  ADD COLUMN IF NOT EXISTS platform_commission NUMERIC(12,2) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS driver_earning NUMERIC(12,2) NOT NULL DEFAULT 0;

CREATE OR REPLACE FUNCTION public.set_order_earnings()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE pct NUMERIC(5,2);
BEGIN
  IF TG_OP = 'INSERT' OR NEW.delivery_fee IS DISTINCT FROM OLD.delivery_fee THEN
    SELECT platform_commission_percent INTO pct
    FROM public.app_settings WHERE id = 1;
    NEW.platform_commission_percent := COALESCE(pct, 50);
    NEW.platform_commission := ROUND(COALESCE(NEW.delivery_fee, 0) * NEW.platform_commission_percent / 100, 2);
    NEW.driver_earning := ROUND(COALESCE(NEW.delivery_fee, 0) - NEW.platform_commission, 2);
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_order_earnings ON public.orders;
CREATE TRIGGER trg_set_order_earnings
BEFORE INSERT OR UPDATE OF delivery_fee ON public.orders
FOR EACH ROW EXECUTE FUNCTION public.set_order_earnings();

-- Inicializar el reparto de los pedidos existentes con el porcentaje actual.
UPDATE public.orders
SET platform_commission_percent = (SELECT platform_commission_percent FROM public.app_settings WHERE id = 1),
    platform_commission = ROUND(COALESCE(delivery_fee, 0) * (SELECT platform_commission_percent FROM public.app_settings WHERE id = 1) / 100, 2),
    driver_earning = ROUND(COALESCE(delivery_fee, 0) * (100 - (SELECT platform_commission_percent FROM public.app_settings WHERE id = 1)) / 100, 2);
