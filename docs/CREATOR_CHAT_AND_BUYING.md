# Compras de creadores y chat entre creadores

Fecha: 28-11-2026

## Compras desde cuentas CREATOR
El flujo de compra de precio fijo usa la sesión autenticada y no exige que el perfil tenga rol CUSTOMER. Por tanto, las cuentas CREATOR pueden comprar publicaciones FIXED_PRICE de otros usuarios usando el mismo botón de pedido. La función existente impide comprar la propia publicación. No se habilitan cobros reales.

## Chat privado entre creadores
Archivos añadidos/actualizados:
- `chat.html`: bandeja de conversaciones y mensajes privados.
- `profile.html`: muestra «CHAT CON CREADOR» cuando un creador autenticado visita el perfil público de otro creador.
- `creator-dashboard.html`: acceso directo a Chat entre creadores.
- `my-wall.html`: enlace de navegación a Chat.

## Paso pendiente en Supabase
Ejecutar el SQL de:
`docs/PROPOSED_CREATOR_CHAT_SCHEMA.sql`

El SQL crea las tablas `creator_conversations` y `creator_messages`, activa RLS, limita lectura a participantes, restringe envío a cuentas CREATOR y crea la función segura `create_creator_conversation(uuid)`.

No se puede activar ni probar el chat real hasta que el propietario ejecute esta migración en Supabase y confirme el resultado final. La integración disponible permite editar GitHub, no entrar en la sesión privada de Supabase.

## Pruebas necesarias
1. Ejecutar el SQL y confirmar `conversations_table` y `messages_table` no nulos.
2. Confirmar `anon_can_start_chat = false` y `authenticated_can_start_chat = true`.
3. Iniciar sesión con dos cuentas CREATOR distintas.
4. Abrir el perfil público del segundo creador desde EXPLORE y pulsar CHAT CON CREADOR.
5. Enviar mensajes en ambas direcciones.
6. Comprobar con una tercera cuenta que no puede leer esas conversaciones.
7. Confirmar que un CUSTOMER no puede iniciar ni enviar mensajes.

El chat no incluye por ahora adjuntos, llamadas, bloqueo/reportes ni notificaciones push.
