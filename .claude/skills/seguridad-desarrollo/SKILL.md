---
name: seguridad-desarrollo
description: "Revisa la seguridad de proyectos existentes y evalúa qué protecciones necesita un desarrollo nuevo o modificado según su arquitectura, exposición y riesgos. Úsala para auditorías, endurecimiento y cambios en autenticación, permisos, APIs, datos, secretos o archivos. Los 20 controles son un catálogo condicional; aplica solo los necesarios. No convierte cambios visuales sin impacto de seguridad en auditorías completas."
---

# Seguridad de desarrollos

Evalúa la seguridad de proyectos nuevos y existentes, incluidos los que ya están en producción. Determina primero qué protección necesita cada proyecto y comprueba los controles que ya tiene. Las 20 capas son un catálogo para orientar esa evaluación: su ausencia por sí sola no constituye una vulnerabilidad ni obliga a implementarlas.

## Alcance y activación

- En desarrollo de funciones, aplica los controles afectados por la función y sus límites de confianza. Conserva las protecciones existentes que ya sean adecuadas.
- En una auditoría o revisión de un proyecto existente, inspecciona su arquitectura, código, configuración y protecciones actuales dentro del alcance accesible. Entrega hallazgos con evidencia, controles necesarios y mejoras priorizadas. Modifica el proyecto cuando el usuario pida implementar o corregir, o ya exista esa autorización.
- En una revisión general, tanto de un proyecto en uso como antes de producción, considera el catálogo para identificar controles pertinentes. El catálogo no es exhaustivo: amplía solo ante una superficie concreta que lo justifique.
- No impongas autenticación a contenido que deba ser público, RLS a cualquier motor ni contraseñas propias a una aplicación con identidad gestionada.

## Entender antes de cambiar

Inspecciona instrucciones del repositorio, stack y versiones, rutas o funciones afectadas, proveedor de identidad, acceso a datos, almacenamiento y despliegue. Usa búsquedas acotadas; no muestres el contenido de archivos de secretos.

Identifica quién actúa, sobre qué recurso, qué datos cruza y dónde se verifica su permiso. Distingue navegador o cliente público, servidor, base de datos y proveedor externo; identifica usuarios, roles y organizaciones cuando existan.

Consulta documentación oficial del framework o proveedor para APIs, valores y capacidades que dependan de la versión. Las referencias son criterios de decisión, no configuraciones universales para copiar. Si falta acceso al entorno, avanza con código y configuración local, indicando qué verificación queda pendiente.

## Elegir las capas

Usa este mapa para seleccionar las secciones pertinentes de [controles.md](references/controles.md). Lee el catálogo completo para una revisión general; en cambios acotados, lee solo los controles relacionados. Seleccionar una capa para evaluarla no significa que deba incorporarse al proyecto.

| Superficie observada | Capas a evaluar |
| --- | --- |
| Credenciales, configuración, Git o paquetes | 1, 2, 3, 20 |
| Identidad, sesiones y acceso a recursos | 4, 6, 7, 8, 9, 10 |
| Datos sensibles, consultas y respuestas | 5, 7, 8, 13, 14, 17 |
| Endpoints públicos, automatización y operaciones costosas | 11, 12, 14 |
| Texto de usuarios, HTML, subidas y descargas | 7, 14, 15, 16 |
| Entrega web, navegador, dominios y proxy | 9, 18, 19 |

Para decidir si una capa es necesaria, relaciona la superficie existente, el escenario de abuso y su impacto con las protecciones actuales. Comprueba si el riesgo ya está cubierto por el framework, proveedor u otro control equivalente. Recomienda o implementa una capa adicional cuando reduzca un riesgo identificado de forma proporcional a su costo y efecto sobre el producto.

Explica si la protección es necesaria ahora, está cubierta, depende de una condición futura concreta o no corresponde al proyecto. Una mejora opcional no es una vulnerabilidad ni un requisito de lanzamiento. Justifica `No aplica` por la arquitectura observada; la falta de información o de herramientas significa `Pendiente`.

Ejemplos de decisión: un sitio estático público puede no necesitar login, RLS ni hashing de contraseñas; una aplicación con OAuth gestionado puede necesitar controles de sesión y permisos sin almacenar contraseñas propias; una API con autorización adecuada por objeto puede no requerir agregar RLS. Verifica las condiciones reales de cada caso.

Prioriza exposición de secretos, acceso entre usuarios u organizaciones, escalada de privilegios, inyección y filtración de datos. Valora explotación e impacto para este proyecto; no asignes criticidad solo por el nombre del control.

## Implementar dentro del alcance autorizado

- Refuerza el límite que toma la decisión: servidor, política de datos, gateway o proveedor. Ocultar botones y validar solo en el cliente no controla el acceso.
- Reutiliza mecanismos mantenidos del stack. Evita autenticación, criptografía o sanitizadores caseros; añade dependencias solo cuando aporten una protección necesaria.
- Prepara cambios locales concretos: código, configuración, políticas o migraciones según corresponda. Para cambios de datos o permisos, considera compatibilidad y recuperación.
- Una credencial expuesta necesita revocación o rotación además de retirarse del código. No la reproduzcas en informes, logs, comandos ni pruebas. No la pruebes contra servicios ajenos.
- Respeta la autorización existente. Rotación de credenciales, reescritura de historial, cambios en servicios o bases compartidas y despliegues requieren estar dentro de lo pedido. Si exceden el alcance, deja la corrección preparada y solicita únicamente la autorización que falte para esa acción concreta.
- Usa herramientas de análisis ya disponibles cuando sean apropiadas. Evita correcciones masivas automáticas, cambios de versión mayor o instalaciones globales por defecto.

## Verificar el comportamiento

Selecciona comprobaciones que demuestren el control, usando datos y entornos de prueba. En cambios de seguridad, comprueba tanto el flujo autorizado como el intento que debe denegarse; ejecuta las comprobaciones relevantes del proyecto.

Cuando aplique, prueba acceso directo sin sesión, sesión inválida o vencida, otro usuario u organización y campos privilegiados manipulados. Verifica el resultado y los efectos persistidos: una respuesta de error no basta si el dato igualmente cambió.

Comprueba políticas con el rol real de la aplicación. Para controles del hosting, proxy o base gestionada, separa la revisión del archivo de configuración de su comportamiento efectivo en un entorno accesible. No hagas pruebas de carga, fuzzing invasivo ni intentos sobre producción sin autorización que los incluya.

Un escáner sin hallazgos no demuestra ausencia de vulnerabilidades. Registra fallos de herramientas, cobertura parcial y restricciones de acceso; no los conviertas en resultados aprobados.

## Entrega y evidencia

En una revisión, presenta primero los hallazgos y su prioridad, explica qué protecciones ya son adecuadas y qué controles adicionales hacen falta, con su motivo. Si hubo implementación, explica qué riesgo se redujo, qué cambió y cómo se comprobó. Usa una tabla cuando ayude a revisar las decisiones:

| Capa | Necesidad y protección actual | Estado y evidencia | Prioridad y acción |
| --- | --- | --- | --- |

Enfoca el informe en los controles pertinentes y agrupa los que no correspondan con una justificación breve. No exijas que el proyecto implemente los 20 puntos ni que el informe tenga siempre 20 filas. Si el usuario pide cobertura completa del catálogo, incluye también las capas descartadas y su motivo.

Estados permitidos:

- **Verificado:** hay evidencia observada de las comprobaciones pertinentes; especifica entorno y alcance.
- **Implementado sin verificar:** hay un cambio concreto, pero falta comprobar su efecto.
- **Pendiente:** falta evaluar, corregir, obtener acceso o ejecutar una comprobación necesaria.
- **No aplica:** la arquitectura o el alcance justifican que no sea necesario.

Para hallazgos, indica ubicación, escenario de abuso, impacto y corrección. Usa rutas y líneas verificadas; identifica secretos por ubicación y tipo, nunca por su valor. Detalla riesgos residuales relevantes y decisiones pendientes sin afirmar que toda la aplicación es segura.
