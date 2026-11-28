# THE WALL ! — Estado del flujo de pedidos
Fecha: 28-11-2026

## Preparado en Supabase (confirmado por resultados compartidos)
- Tabla `public.wall_orders` creada.
- RLS activado en `wall_orders`.
- Lectura limitada a comprador o vendedor del pedido.
- Escritura directa desde clientes bloqueada; lectura concedida a usuarios autenticados.
- Función `public.create_fixed_price_order(uuid, integer)` creada.
- Permisos comprobados: `anon` no puede ejecutar la función y `authenticated` sí.
- La función valida sesión, publicación visible, modalidad `FIXED_PRICE`, comprador distinto del vendedor, precio, moneda, formato y unidades disponibles.
- Las reservas pendientes cuentan durante 15 minutos. No se descuenta `stock_quantity` en esta fase.

## Preparado en GitHub
- `post.html`: selector de unidades y acción para crear un pedido con reserva temporal; solicita inicio de sesión si hace falta.
- `login.html`: admite volver a la publicación solicitada después de iniciar sesión y conserva el destino al elegir registrarse.
- `join.html`: pasa el destino al elegir el tipo de cuenta. El registro de cliente ya admite volver al destino; el retorno tras un registro nuevo de creador queda pendiente de ajustar.
- `orders.html`: nueva página privada para consultar pedidos como comprador y como vendedor; la consulta queda filtrada por RLS.
- `index.html` y `my-wall.html`: enlace a Mis pedidos.
- `creator-dashboard.html`: la tarjeta Mis ventas y pedidos abre la página de pedidos.

## Límites deliberados
- No se ha conectado un proveedor de pagos.
- No se capturan tarjetas ni datos bancarios.
- No se marca ningún pedido como pagado desde el navegador.
- No se descuentan definitivamente existencias.
- No hay todavía cancelación manual, reembolso, dirección de envío, entrega digital ni gestión de estados por el vendedor.
- Las subastas siguen sin sistema de pujas; esta función solo admite `FIXED_PRICE`.
- Un pedido pendiente caducado deja de contar como reserva activa, pero su estado histórico permanece `PENDING_PAYMENT` hasta que exista una función de expiración/cancelación.

## Pruebas pendientes con el usuario
1. Abrir una publicación pública de tipo `FIXED_PRICE` y comprobar que aparecen los controles.
2. Como visitante, pulsar crear pedido y verificar que se solicita iniciar sesión.
3. Iniciar sesión y volver a la publicación. Si se crea una cuenta nueva de cliente, comprobar también el retorno a la publicación.
4. Crear un pedido de prueba con una cuenta distinta a la del creador.
5. Confirmar que aparece en `orders.html` como compra y que el creador puede verla como venta.
6. Comprobar que otro usuario no puede consultar ese pedido.
7. No usar dinero real: el flujo todavía no procesa pagos.

## Nota operativa
El repositorio de GitHub se puede editar desde la integración conectada. La sesión privada de Supabase no está disponible para esta integración; cualquier migración SQL adicional debe ser ejecutada por el propietario del proyecto. Los cambios de frontend no se consideran verificados en producción hasta probarlos en la web publicada.
