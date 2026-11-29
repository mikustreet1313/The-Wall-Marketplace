-- THE WALL ! — Notifications for fixed-price order creation
-- Creates notifications for both buyer and seller when a pending order/reservation is inserted.

BEGIN;

CREATE OR REPLACE FUNCTION public.notify_on_wall_order_created()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.wall_notifications
    (recipient_id, notification_type, title, body, link, metadata)
  VALUES
    (NEW.buyer_id, 'ORDER_CREATED', 'Pedido registrado',
     'Tu pedido de "' || NEW.product_title || '" está pendiente de pago y reserva durante 15 minutos.',
     'orders.html',
     jsonb_build_object('order_id', NEW.id, 'post_id', NEW.post_id, 'side', 'buyer'));

  INSERT INTO public.wall_notifications
    (recipient_id, notification_type, title, body, link, metadata)
  VALUES
    (NEW.seller_id, 'SALE_PENDING', 'Nueva venta pendiente',
     'Han reservado ' || NEW.quantity::text || ' unidad(es) de "' || NEW.product_title || '". El pedido está pendiente de pago.',
     'orders.html',
     jsonb_build_object('order_id', NEW.id, 'post_id', NEW.post_id, 'side', 'seller'));

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_on_wall_order_created()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS on_wall_order_created_notify
  ON public.wall_orders;

CREATE TRIGGER on_wall_order_created_notify
AFTER INSERT ON public.wall_orders
FOR EACH ROW
EXECUTE FUNCTION public.notify_on_wall_order_created();

COMMIT;
