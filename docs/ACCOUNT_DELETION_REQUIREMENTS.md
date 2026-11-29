# THE WALL ! — requisitos de eliminación de cuenta

**Estado: requisitos acordados; flujo NO implementado ni activado.**  
**Fecha de documentación:** 2026-11-29.

Este documento registra la política de eliminación acordada para las cuentas de THE WALL. No es una migración SQL ni autoriza a ejecutar borrados.

## Política acordada

1. **Solicitud y plazo de espera:** al solicitar la eliminación comienza un plazo de 30 días. La cuenta queda en estado de eliminación pendiente.
2. **Cancelación:** durante esos 30 días, el titular puede cancelar la solicitud y recuperar el estado anterior de la cuenta y sus publicaciones retiradas, siempre que no exista otro bloqueo legítimo.
3. **Publicaciones no vendidas:** se retiran de la parte pública de THE WALL al comenzar el proceso. No se borran físicamente durante el plazo de espera. La retirada debe poder revertirse si se cancela la solicitud.
4. **Operaciones pendientes:** no se completa la eliminación definitiva mientras existan pedidos, pagos, envíos, devoluciones o reclamaciones/disputas pendientes. El proceso debe quedar bloqueado y explicar qué operación necesita resolverse.
5. **Conversaciones:** se conservan los mensajes necesarios para documentar compras, ventas, envíos, pagos o reclamaciones. Las conversaciones estrictamente personales, sin relación comercial o legal, se eliminan al completar la eliminación, sujeto a las obligaciones legales aplicables.
6. **Perfil público:** al completar la eliminación, el perfil se anonimiza: nombre visible «Cuenta eliminada», foto retirada y biografía borrada. Se conservan únicamente los datos estrictamente necesarios para obligaciones legales, fiscales, contables, antifraude o de resolución de conflictos.
7. **Confirmación reforzada:** para iniciar la solicitud, el usuario debe reautenticarse introduciendo su contraseña y escribir exactamente `ELIMINAR MI CUENTA`.
8. **Alcance:** la política debe cubrir tanto perfiles CREATOR como CUSTOMER. Las diferencias de datos y operaciones de cada rol deben tratarse explícitamente.

## Requisitos técnicos obligatorios antes de activar

- La validación de identidad, permisos, plazos y operaciones pendientes debe realizarse en servidor; nunca confiar en comprobaciones hechas solo en JavaScript del navegador.
- No exponer ni incluir claves de servicio de Supabase en archivos públicos.
- Registrar de forma segura la fecha de solicitud, fecha límite, estado, cancelación y resultado de cada transición.
- Hacer que la solicitud, cancelación y finalización sean idempotentes: repetir una petición no debe duplicar ni adelantar el proceso.
- Usar una tarea de servidor programada para revisar solicitudes vencidas; no depender de que el usuario mantenga abierta una página.
- Volver a comprobar operaciones pendientes inmediatamente antes de la eliminación definitiva, dentro de una operación segura que evite carreras con nuevas compras o reclamaciones.
- Impedir nuevas ventas, compras u otras operaciones incompatibles mientras la cuenta esté pendiente, según reglas de negocio revisadas. No bloquear el acceso necesario para cancelar o consultar operaciones existentes.
- Preservar la integridad referencial y el historial comercial. No borrar en cascada pedidos, pagos, disputas ni mensajes que deban conservarse.
- Definir retención y anonimización por tabla y por proveedor externo antes de implementar el borrado.
- Probar el flujo completo en un proyecto Supabase de pruebas, incluyendo cancelación, plazo vencido, pedidos pendientes, reclamaciones, errores y reintentos.

## No confundir con el cierre de creador ya preparado

El repositorio contiene una Edge Function `supabase/functions/close-creator-account/index.ts` y propuestas SQL para marcar inmediatamente una cuenta CREATOR como `CLOSED` y bloquear su acceso. Ese mecanismo **no implementa** esta política: no tiene el plazo de 30 días, cancelación, revisión completa de operaciones ni anonimización final; tampoco cubre CUSTOMER.

Por tanto, no conectar ni activar ese cierre inmediato como si fuera la eliminación de cuenta acordada. Primero hay que diseñar e implementar el flujo de eliminación pendiente y su finalización segura.

## Próxima fase técnica

1. Obtener un inventario actualizado de tablas, claves foráneas, políticas RLS, triggers, funciones, buckets y estados de pedidos/pagos/envíos/reclamaciones.
2. Mapear qué datos se conservan, anonimizan o eliminan, con la justificación de retención correspondiente.
3. Diseñar la máquina de estados y las funciones de servidor para solicitar, cancelar y finalizar.
4. Preparar pruebas y migraciones aditivas revisadas.
5. Activar la interfaz únicamente cuando el backend y las pruebas estén completos.

**Regla de seguridad:** hasta completar estas fases, no mostrar un botón funcional que prometa eliminar la cuenta ni ejecutar borrados de usuarios o datos.
