# THE WALL ! — Plan de pagos y envíos (España)

Fecha de decisión: 01-12-2026  
País inicial de operación y constitución previsto: España.  
Estado: diseño aprobado; integración técnica y cuentas externas todavía no activadas.

## Decisiones confirmadas

- País inicial: España.
- Proveedor de pagos elegido para la integración: Stripe Connect.
- Proveedor de logística elegido como primera integración: Sendcloud.
- El comprador pagará el envío durante el checkout.
- El creador preparará y entregará el paquete al transportista.
- THE WALL centralizará etiquetas, seguimiento, incidencias y devoluciones.
- La arquitectura de transporte será independiente del proveedor para poder cambiar o añadir transportistas sin rehacer el marketplace.
- Los productos digitales no generarán etiquetas ni envíos físicos.
- La expansión internacional será progresiva, país por país.

La elección de Stripe Connect y Sendcloud es reversible mientras se mantenga la capa de integración desacoplada.

## Estado actual verificado

- Existe `public.wall_orders` con RLS.
- Existe `public.create_fixed_price_order(uuid, integer)`, que crea una reserva temporal de 15 minutos.
- La reserva no cobra dinero y no descuenta definitivamente inventario.
- La interfaz informa expresamente de que todavía no se ha realizado ningún cobro.
- No existe todavía una integración de pagos ni una función de pujas.
- En `supabase/functions` solo se ha localizado `close-creator-account`; todavía no hay funciones de Stripe ni Sendcloud.

Por tanto, no se debe mostrar una compra como pagada, confirmar una venta, descontar stock definitivamente ni crear una etiqueta hasta que el backend confirme el pago.

## Arquitectura objetivo

### 1. Stripe Connect — pagos y liquidaciones

1. Crear el onboarding seguro de cada creador mediante Stripe Connect.
2. Guardar en Supabase únicamente el identificador de la cuenta conectada y su estado de onboarding/verificación; nunca datos de tarjeta.
3. Crear las sesiones de Checkout exclusivamente desde una función backend autenticada.
4. Calcular en servidor el precio, unidades, comisión de THE WALL, impuestos y envío. El navegador solo presenta el desglose devuelto por el servidor.
5. No confiar en la URL de éxito del navegador para confirmar pagos.
6. Confirmar el pago y actualizar el pedido únicamente mediante webhooks firmados de Stripe.
7. Verificar firma, importe, moneda, pedido y cuenta conectada; procesar cada evento de forma idempotente.
8. Registrar reembolsos, contracargos y fallos como eventos auditables.
9. Hacer que la liberación de inventario y la reserva temporal sean transaccionales para evitar sobreventas.

La modalidad exacta de cuenta Connect, el reparto de cargos/comisiones, los plazos de liquidación y quién asume reembolsos/contracargos se cerrarán al configurar la cuenta española y validar el modelo comercial.

### 2. Checkout y fiscalidad en España

El checkout debe mostrar separadamente:
- artículos y unidades;
- envío;
- comisión o cargos aplicables, cuando corresponda;
- impuestos aplicables;
- total y moneda.

No se aplicará un IVA fijo a todas las operaciones. El tratamiento fiscal puede variar según la condición fiscal del vendedor, la naturaleza física o digital del producto, la ubicación del comprador y el tipo de operación. Antes de activar cobros reales se debe validar con asesoría fiscal el papel de THE WALL (intermediario, vendedor u otro modelo), facturación, IVA, obligaciones informativas y tratamiento de comisiones.

El país inicial está decidido, pero todavía deben incorporarse los datos legales y fiscales reales de la entidad/actividad española en los proveedores. No inventar NIF, domicilio fiscal, forma jurídica ni datos bancarios.

### 3. Sendcloud — envíos físicos

Implementar un adaptador interno de transportistas. La aplicación llamará a funciones propias de THE WALL; solo el backend conocerá las credenciales de Sendcloud.

Flujo:
1. El comprador introduce la dirección de entrega durante el checkout.
2. El servidor valida si el destino y el producto son enviables y consulta tarifas disponibles.
3. El comprador selecciona el método y ve el coste antes de pagar.
4. Tras la confirmación del pago por webhook, se crea el envío y queda disponible para el creador.
5. El creador prepara el paquete y genera/descarga la etiqueta desde su panel.
6. Sendcloud comunica tracking y eventos mediante webhooks.
7. Comprador y creador ven el estado actualizado en THE WALL.
8. Las incidencias, entregas fallidas y devoluciones se gestionan desde el pedido.

Para cada creador se configurarán los datos de remitente y devolución que correspondan. La dirección del comprador solo se mostrará a las personas y procesos que necesiten gestionarla para completar el envío.

No se contratará un plan ni se prometerá una tarifa hasta confirmar con Sendcloud el producto y las condiciones adecuados para un marketplace con múltiples vendedores. Revisar si hace falta su solución Marketplace/Enterprise o si existe una modalidad adecuada con cuentas/contratos de vendedores.

### 4. Datos y seguridad

Diseñar las tablas y políticas antes de migrar:
- `creator_payment_accounts`: usuario creador, identificador Connect, estado y fechas de sincronización.
- `order_addresses`: dirección de entrega y, si procede, dirección de devolución; acceso estrictamente limitado por pedido.
- `wall_shipments`: pedido, proveedor, identificadores externos, servicio, etiqueta, tracking y estado.
- `shipping_events`: eventos de seguimiento normalizados, fecha de proveedor y referencia externa.
- `payment_events`: identificador único del evento, proveedor, pedido, tipo, importe/moneda y resultado de procesamiento.
- `order_status_history`: historial de transiciones de pedido con actor y fecha de servidor.

Los nombres son propuestas, no tablas creadas. No ejecutar migraciones hasta revisar el esquema real y las políticas existentes.

Reglas obligatorias:
- RLS para que comprador y vendedor solo accedan a los datos del pedido que les corresponde.
- Las credenciales Stripe/Sendcloud y secretos de webhook solo en Supabase Secrets/entorno backend; nunca en HTML, JavaScript público o GitHub.
- Validar autorización, importes, moneda, stock y transiciones en servidor.
- Webhooks firmados, idempotencia, registros auditables y reintentos seguros.
- No registrar direcciones completas, secretos ni datos de pago en logs.
- Separar datos de envío de los datos públicos del perfil.

### 5. Estados del pedido

Propuesta de flujo:
- `PENDING_PAYMENT`: reserva temporal; aún no cobrado.
- `PAID`: pago confirmado por webhook.
- `PREPARING`: vendedor preparando el paquete.
- `LABEL_CREATED`: etiqueta creada.
- `SHIPPED`: transportista ha recibido el paquete.
- `IN_TRANSIT`: en tránsito.
- `DELIVERED`: transportista indica entrega.
- `COMPLETED`: recepción cerrada según la política de THE WALL.
- Estados alternativos: `EXPIRED`, `CANCELLED`, `PAYMENT_FAILED`, `REFUND_PENDING`, `REFUNDED`, `DISPUTED`, `DELIVERY_ISSUE`, `RETURN_REQUESTED`, `RETURN_IN_TRANSIT`, `RETURNED`.

Las transiciones permitidas se validarán en backend; no se permitirá que el navegador cambie directamente un pedido a PAID, SHIPPED, DELIVERED o REFUNDED.

## Orden de implementación

1. Revisar el esquema real de pedidos, stock, perfiles y RLS de Supabase.
2. Cerrar el modelo legal/fiscal español y las responsabilidades de THE WALL.
3. Crear onboarding Stripe Connect en modo de prueba.
4. Implementar checkout backend y webhooks firmados; probar pagos correctos, fallidos, duplicados, expirados y reembolsos en test.
5. Añadir cálculo de envío y selección de servicio con Sendcloud en entorno de prueba.
6. Añadir panel de preparación, etiqueta, tracking, recepción e incidencias.
7. Probar permisos de comprador, vendedor y terceros con cuentas separadas.
8. Implementar subastas y pujas seguras después de que los pedidos de precio fijo y sus pagos sean fiables.
9. Activar dinero real solo tras pruebas completas y revisión legal/fiscal.

## Bloqueos / datos que aún no deben inventarse

- Forma jurídica y datos registrales/fiscales reales de la actividad española.
- Configuración y verificación de la cuenta Stripe de THE WALL.
- Modelo Connect definitivo y responsabilidades contractuales.
- Plan/contrato Sendcloud adecuado para marketplace y acuerdos de transportistas.
- Política final de devoluciones, reembolsos, disputas y confirmación de recepción.
- Reglas fiscales para cada tipo de vendedor y producto.

## Límite de seguridad

Hasta completar los pasos anteriores, THE WALL seguirá en modo de reserva/prueba: no aceptar tarjetas, no afirmar que se ha cobrado, no crear etiquetas de envío reales y no habilitar pujas con dinero real.
