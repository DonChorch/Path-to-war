# Catálogo de 20 capas de seguridad

Usa este catálogo en desarrollos nuevos y revisiones de proyectos existentes. Cada capa indica su condición de uso, el control y una comprobación observable. Evalúa primero si existe el riesgo y si las protecciones actuales ya lo cubren. La ausencia de una capa no es un hallazgo por sí sola. Adapta las medidas al stack y al riesgo; no agregues funciones que el producto no necesita. La numeración solo identifica los 20 controles de referencia.

## 1. Proteger API keys y secretos

**Cuándo:** el desarrollo usa credenciales privadas de APIs, bases, correo, pagos u otros servicios.

**Aplicar:** mantenlas en servidor o gestor de secretos, con privilegios mínimos y separación por entorno. Para desarrollo local, usa archivos excluidos de Git y ejemplos con valores ficticios. Una variable de entorno que se incluye en un bundle público deja de ser secreta.

**Verificar:** revisa referencias del código, bundles y respuestas pertinentes sin imprimir valores. Comprueba que una configuración incompleta falle de forma controlada y no active credenciales de respaldo inseguras. Distingue claves publicables intencionales de secretos, según la capa 3.

## 2. Retirar secretos de Git y tratar la exposición

**Cuándo:** hay credenciales en archivos versionados, historial, artefactos o logs publicados.

**Aplicar:** retira el valor del árbol actual y corrige su origen. Trata la credencial publicada como comprometida: prepara o ejecuta su revocación y reemplazo según la autorización existente. Ignorar un archivo no elimina lo ya versionado; borrar el último commit tampoco borra todas las copias. Prepara limpieza de historial solo si hace falta, considerando clones y referencias remotas.

**Verificar:** usa escaneo con salida redactada sobre las superficies disponibles; informa el alcance real del historial revisado. Distingue retirada del archivo, limpieza histórica y revocación efectiva. Mantén pendiente cualquier paso no comprobado. [OWASP: gestión de secretos](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html).

## 3. Usar claves publicables de base de datos cuando corresponda

**Cuándo:** el proveedor permite acceso desde clientes públicos mediante una clave diseñada para publicarse.

**Aplicar:** usa únicamente esa credencial y políticas de acceso efectivas. En Supabase, diferencia las claves publicables y las antiguas `anon` de las secretas y `service_role`; estas últimas quedan en servidor. Una clave publicable identifica la aplicación, no autentica al usuario. No expongas contraseñas de conexión ni crees acceso directo a una base tradicional para cumplir este punto.

**Verificar:** identifica el tipo de clave sin divulgar su valor y prueba permisos anónimos y autenticados. Comprueba que ningún secreto privilegiado llegue al cliente. [Supabase: API keys](https://supabase.com/docs/guides/getting-started/api-keys).

## 4. Aislar filas y organizaciones con RLS o políticas equivalentes

**Cuándo:** un motor con RLS protege datos por usuario u organización, especialmente con acceso desde cliente. En otros sistemas, evalúa reglas equivalentes en la capa que autoriza el acceso.

**Aplicar:** limita lectura y escritura según identidad verificada. En PostgreSQL, contempla `USING`, `WITH CHECK`, permisos de tabla y roles que pueden saltarse RLS. Deriva el tenant de una pertenencia validada. Con pools, limita el contexto de identidad a la transacción para no reutilizarlo entre solicitudes.

**Verificar:** con el rol real de ejecución, prueba anónimo, usuarios A/B y organizaciones A/B, incluyendo inserción y cambio de propietario. No pruebes solo como administrador o `service_role`. Revisa vistas o funciones privilegiadas si exponen esas tablas. [Supabase: roles y RLS](https://supabase.com/docs/guides/getting-started/api-keys#postgres-roles-and-row-level-security).

## 5. Cifrar datos sensibles

**Cuándo:** se almacenan o transmiten datos cuya exposición requiere protección criptográfica.

**Aplicar:** minimiza primero lo almacenado. Usa TLS en tránsito y cifrado gestionado para almacenamiento y respaldos cuando corresponda. Añade cifrado de campos si el modelo de amenazas lo necesita, con bibliotecas mantenidas, autenticación del ciphertext y claves separadas de los datos. Considera recuperación y rotación; no inventes algoritmos ni confundas Base64 con cifrado.

**Verificar:** identifica qué superficies protege realmente el proveedor y cuáles siguen expuestas a la aplicación o sus logs. Para cifrado de campos, comprueba recuperación autorizada y rechazo de datos alterados. Las contraseñas se tratan en la capa 10.

## 6. Exigir autenticación en operaciones privadas

**Cuándo:** la operación requiere identificar a una persona o servicio.

**Aplicar:** verifica la sesión en servidor con el mecanismo del proveedor. Para tokens, valida firma y los claims requeridos, como emisor, audiencia y vencimiento, mediante una biblioteca adecuada. Decodificar un JWT no lo valida. Define rutas públicas intencionales; los webhooks pueden usar firma de servicio en lugar de login de usuario.

**Verificar:** la llamada directa sin credenciales, con credenciales manipuladas o vencidas, no obtiene datos ni produce efectos privados. La sesión válida conserva el flujo esperado. La autorización del recurso se comprueba además en la capa 7.

## 7. Restringir el acceso a registros y recursos

**Cuándo:** un recurso tiene propietario, rol, organización o permisos específicos.

**Aplicar:** autoriza cada acción sobre el objeto en servidor o en una política efectiva, incluyendo listados, búsquedas, operaciones masivas, exportaciones y archivos. Deniega por defecto salvo permisos definidos. Un ID difícil de adivinar no reemplaza esta comprobación.

**Verificar:** cambia IDs y contexto de organización para leer, modificar y eliminar recursos ajenos; comprueba también endpoints alternativos y que no se produzcan cambios persistidos. Incluye al menos un caso autorizado. [OWASP: autorización](https://cheatsheetseries.owasp.org/cheatsheets/Authorization_Cheat_Sheet.html).

## 8. Bloquear la manipulación de campos privilegiados

**Cuándo:** el cliente envía objetos para crear o actualizar datos.

**Aplicar:** define campos admitidos por operación; evita pasar el body completo al modelo. Calcula o valida en servidor propietario, organización, rol, permisos, precio, saldo y estado de pago según el caso. Aplica estas reglas también a formularios, GraphQL, acciones de servidor e importaciones que modifiquen esos datos.

**Verificar:** añade y altera campos privilegiados, incluidos objetos anidados. Comprueba que se rechacen o ignoren según el contrato y que el recurso conserve los valores autorizados.

## 9. Proteger sesiones y cookies

**Cuándo:** el producto mantiene sesiones, cookies de autenticación o tokens de acceso.

**Aplicar:** para cookies de sesión web usa `HttpOnly`, `Secure` en HTTPS, alcance mínimo y `SameSite` compatible con el flujo. Si se necesita `SameSite=None`, acompáñalo de `Secure` y protección CSRF adecuada. Define expiración, renovación e invalidación según el proveedor; rota identificadores de sesión cuando corresponda. Evita trasladar tokens a almacenamiento accesible a JavaScript sin evaluar el modelo de sesión.

**Verificar:** observa `Set-Cookie` en el entorno pertinente y prueba login, callbacks, vencimiento y logout conforme a la semántica del proveedor. Comprueba solicitudes cruzadas que cambian estado; `SameSite` y CORS no sustituyen por sí solos una defensa CSRF. [OWASP: sesiones](https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html).

## 10. Hashear contraseñas

**Cuándo:** la aplicación almacena y verifica contraseñas propias. Con OAuth, passkeys o identidad gestionada, verifica la responsabilidad del proveedor; no agregues otra base de contraseñas.

**Aplicar:** usa el mecanismo mantenido del framework, preferentemente Argon2id para nuevos almacenamientos, con salt y costo apropiado. Consulta parámetros actuales y capacidad del entorno. Conserva compatibilidad y migración de hashes heredados. No uses texto plano, cifrado reversible, MD5 o SHA-256 directo como almacenamiento de contraseñas.

**Verificar:** contraseñas iguales producen hashes distintos, la correcta se acepta y la incorrecta se rechaza. Comprueba que ni contraseña ni hash aparezcan en respuestas o logs. [OWASP: almacenamiento de contraseñas](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html).

## 11. Limitar frecuencia y consumo

**Cuándo:** existen login, recuperación de cuenta, endpoints públicos, envíos o tareas con costo relevante.

**Aplicar:** fija límites según riesgo y uso esperado, combinando cuenta, IP, organización o credencial según corresponda. No dependas solo de IP para todo. En varias instancias o serverless usa un estado compartido o gateway adecuado. Configura proxies de confianza para evitar IP falsificada y acota tiempos, tamaños y concurrencia cuando sean relevantes.

**Verificar:** en pruebas controladas, el exceso produce la respuesta definida, normalmente `429` y `Retry-After`, sin impedir el uso normal. Comprueba el comportamiento entre instancias y ante fallos del limitador; no declares protección distribuida con contadores locales.

## 12. Proteger contra bots y automatización abusiva

**Cuándo:** hay riesgo concreto de spam, creación masiva de cuentas, scraping costoso o abuso de formularios.

**Aplicar:** combina límites y señales proporcionales al caso. Usa desafíos, honeypots u otras medidas solo cuando aporten valor y sean compatibles con accesibilidad. Si hay CAPTCHA, valida el resultado en servidor, su contexto y caducidad según el proveedor. Mantén autorización y cuotas aunque el desafío se supere.

**Verificar:** el desafío inválido, ausente o reutilizado se trata según el diseño; existe un flujo válido y accesible. No agregues CAPTCHA a todos los endpoints ni lo presentes como garantía contra bots.

## 13. Parametrizar consultas

**Cuándo:** entradas externas participan en consultas SQL u otros lenguajes de consulta.

**Aplicar:** usa parámetros enlazados del driver u ORM. Para identificadores y ordenamientos que no admiten parámetros, mapea opciones a una lista permitida. Revisa SQL crudo y construcción dinámica; un ORM no vuelve segura cualquier concatenación. En NoSQL, construye filtros desde un esquema en lugar de aceptar operadores arbitrarios del cliente.

**Verificar:** entradas con comillas, operadores y otros payloads de prueba se procesan como valores o se rechazan; no amplían resultados, alteran la estructura ni filtran errores internos.

## 14. Validar entradas

**Cuándo:** se reciben datos externos por body, parámetros, cabeceras, archivos, mensajes o integraciones.

**Aplicar:** valida en el límite de confianza con esquemas y reglas de negocio: tipo, longitud, rango, formato, estructura y tamaño total. El cliente puede ayudar a la experiencia, pero el servidor decide. Trata explícitamente campos desconocidos y conversiones; no permitas operadores o prototipos no esperados.

**Verificar:** prueba datos ausentes, malformados, fuera de rango, anidados y demasiado grandes. Deben fallar antes de efectos persistidos y sin devolver detalles internos. Validar una URL no basta para prevenir SSRF.

## 15. Renderizar y sanitizar contenido de forma segura

**Cuándo:** se muestra contenido no confiable en HTML, Markdown, URLs u otros contextos interpretados.

**Aplicar:** conserva el escape contextual del framework. Si se admite HTML enriquecido, usa un sanitizador mantenido con etiquetas, atributos y protocolos permitidos; evita regex caseras y no desactives el escape de forma global. Parametrizar SQL y sanitizar HTML resuelven riesgos distintos.

**Verificar:** contenido con scripts, manejadores de eventos y URLs peligrosas no se ejecuta en los contextos realmente usados; el contenido legítimo permitido sigue funcionando. Evita sanitizar indiscriminadamente todos los datos antes de almacenarlos.

## 16. Restringir archivos y almacenamiento

**Cuándo:** hay subidas, descargas, rutas aportadas por usuarios o buckets con datos privados.

**Aplicar:** limita tamaño, cantidad y tipos admitidos; contrasta extensión, MIME y contenido según el formato. Genera nombres internos, evita traversal y sobrescrituras, y almacena sin ejecución de contenido. Protege descargas y objetos privados con autorización o URLs firmadas acotadas. Para archivos que lo justifiquen, considera análisis antimalware y límites de descompresión.

**Verificar:** prueba tipo falso, archivo grande, nombre con rutas y acceso a un objeto ajeno. Comprueba acceso directo al almacenamiento y expiración de enlaces privados; no confíes solo en el filtro del selector de archivos. [OWASP: archivos](https://cheatsheetseries.owasp.org/cheatsheets/File_Upload_Cheat_Sheet.html).

## 17. Devolver solo datos necesarios

**Cuándo:** se serializan entidades, errores, exportaciones o respuestas con información privada.

**Aplicar:** selecciona campos explícitos por operación y permiso. Excluye credenciales, hashes, tokens internos, trazas y datos personales innecesarios. Evalúa caché y logs de respuestas privadas para evitar filtraciones entre usuarios u organizaciones.

**Verificar:** inspecciona la respuesta completa y rutas de error con identidades de prueba distintas. Comprueba que los campos sensibles no viajen por red aunque la interfaz no los muestre y que la caché no comparta respuestas privadas.

## 18. Configurar cabeceras de seguridad

**Cuándo:** se sirven páginas web o APIs mediante un servidor, proxy o plataforma con control de cabeceras.

**Aplicar:** define CSP adecuada al contenido, incluida protección de framing cuando corresponda; añade `X-Content-Type-Options`, `Referrer-Policy` y `Permissions-Policy` según capacidades y necesidades. Prefiere nonces o hashes para scripts cuando sea viable. Una API JSON no necesita la misma CSP que una página. Para CORS con credenciales usa orígenes explícitos y no reflejes cualquier origen.

**Verificar:** observa cabeceras efectivas, incluidas respuestas de error; comprueba scripts, fuentes, integraciones e incrustaciones legítimas. `Content-Security-Policy-Report-Only` observa pero no bloquea. No presentes CORS como autenticación. [OWASP: cabeceras HTTP](https://cheatsheetseries.owasp.org/cheatsheets/HTTP_Headers_Cheat_Sheet.html).

## 19. Forzar HTTPS en entornos publicados

**Cuándo:** el servicio transmite datos o sesiones por una red no confiable.

**Aplicar:** configura TLS y redirección segura en el punto que termina la conexión; elimina contenido mixto y verifica certificados. Confía en cabeceras de proxy solo desde proxies autorizados. Activa HSTS cuando HTTPS sea estable; evalúa subdominios antes de `includeSubDomains` y no inscribas preload sin una decisión informada. Mantén viable el desarrollo local.

**Verificar:** comprueba el comportamiento HTTP, HTTPS, cookies y recursos en el entorno publicado o de pruebas pertinente; para APIs, evita que clientes envíen credenciales inicialmente por HTTP. Una configuración local no demuestra TLS ni HSTS activos en producción.

## 20. Escanear y mantener dependencias

**Cuándo:** hay paquetes, imágenes u otros componentes externos en el alcance.

**Aplicar:** usa el escáner apropiado al stack y los lockfiles reales. Revisa dependencias transitivas y herramientas de build o CI, además de runtime. Prioriza avisos por impacto y exposición; aplica una actualización compatible o mitigación justificada. Evita comandos de reparación forzada sin revisar el diff y las incompatibilidades.

**Verificar:** registra herramienta, fecha, alcance y resultado, diferenciando escaneo fallido de escaneo sin hallazgos. Tras actualizar, ejecuta build y pruebas afectadas. Informa avisos abiertos y cobertura faltante; no inventes CVEs ni declares ausencia total de vulnerabilidades.

## Superficies adicionales: ampliar solo si existen

- **URLs consultadas por el servidor:** evalúa SSRF, destinos y protocolos permitidos, redirecciones y acceso a redes internas o metadatos.
- **Webhooks y pagos:** verifica firmas, integridad del evento y protección contra repetición e idempotencia según el proveedor; no aceptes el estado de pago del cliente.
- **Comandos, plantillas y deserialización:** evita ejecutar entradas como código, usa APIs seguras y parsers con restricciones apropiadas.
- **Recuperación de cuentas y operaciones administrativas:** evalúa tokens de un uso, expiración, enumeración y reautenticación o MFA según el impacto.
- **Auditoría de eventos:** registra acciones sensibles con permisos y redacción de datos; no guardes tokens, contraseñas ni cargas privadas completas por defecto.

Para estas superficies, consulta la documentación oficial de la tecnología y la [guía correspondiente de OWASP](https://cheatsheetseries.owasp.org/). No extiendas una tarea de forma automática a controles sin relación con el cambio.
