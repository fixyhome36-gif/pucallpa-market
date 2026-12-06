# Prototipo funcional · Pucallpa Market

Flutter nativo, independiente de Puntos Market. Conserva Lufga, las imágenes y animaciones aprobadas.
Identificador Android: `com.pucallpamarket.app`.

## Funciones conectadas a Supabase

- Registro/acceso por correo y contraseña, confirmación, recuperación y cierre de sesión.
- Perfil, favoritos y varias direcciones separados por usuario.
- Catálogo editable: alta de productos/comercios, precios, stock, visibilidad, apertura y tiempos estimados.
- Búsqueda por palabras/comercio, búsquedas recientes, disponibilidad, filtros de precio y ordenación.
- Carrito común con notas, preferencia para faltantes, eliminar/deshacer y entregas por comercio.
- Pedidos validados en servidor: stock, precios, descuentos, total e idempotencia. Se reservan las unidades de forma transaccional.
- Historial con precios/productos inmutables, entregas independientes, actividad, cancelación antes de preparar y volver a pedir.
- Recuperación de pedidos ante pérdida de respuesta, conservando ediciones posteriores del carrito.
- Soporte con solicitudes y respuestas dentro de la app.
- Administración de pedidos, entregas, catálogo, comercios y soporte.
- Aceptación y rechazo por comercio con motivo visible, devolución del stock y descuento de los productos y envío rechazados.
- Centro de avisos persistentes para pedidos y respuestas de soporte, con campana, contador y lectura individual o conjunta.

Los datos se actualizan cada 20 segundos mientras la app está en primer plano. También se puede deslizar hacia abajo para actualizar.
Los pedidos necesitan conexión; no se confirma un pedido únicamente en el dispositivo.

## Operación de pedidos y avisos

En **Cuenta → Administrar Pucallpa Market → Pedidos**, el administrador revisa los artículos, notas y preferencias de cada comercio. Una entrega pendiente puede aceptarse para preparar o rechazarse indicando un motivo de 5 a 250 caracteres. Después de aceptarla, puede avanzar a **En camino → Entregado**. Una entrega rechazada no puede avanzar.

El rechazo devuelve únicamente el stock de ese comercio y descuenta sus artículos y su tarifa de envío. Los importes originales se conservan como registro; el cliente ve el ajuste y el total vigente. Repetir la operación no vuelve a descontar ni a reponer unidades. Si quedan entregas pendientes, el cliente puede cancelarlas antes de que se acepte alguna; las ya rechazadas no duplican la devolución. Un pedido con todas sus entregas rechazadas queda con total cero.

La campana del home y **Cuenta → Avisos** muestran los 100 avisos más recientes de la cuenta. Abrir un aviso permite consultar el pedido o soporte y marcarlo como leído. Los eventos se generan en PostgreSQL y permanecen aunque el teléfono esté desconectado. Supabase Realtime actualiza los avisos mientras se usa la app, con la actualización periódica como respaldo. No se envían notificaciones del sistema con la app cerrada; esa integración requiere Firebase Messaging y queda pendiente.

Las migraciones `backend/order_operations.sql` y `backend/rejection_reason_required.sql` ya están aplicadas. `backend/verify_order_operations.sql` verificó transacciones reales, reposición de stock una sola vez, estados, avisos de soporte y permisos por propietario; revierte sus datos con `ROLLBACK`.

## Usar y administrar

El registro por correo solicita nombre completo y lo guarda en Auth. Google aporta su nombre y foto iniciales. El home saluda con el primer nombre; las ediciones guardadas en **Cuenta** tienen prioridad sobre Google.

En **Cuenta** se puede editar el nombre y celular, cambiar o quitar la foto, consultar el correo de acceso y gestionar las direcciones. El celular puede completarse más adelante; para confirmar entregas sí se exige un número válido. Las fotos admiten JPG, PNG o WebP hasta 2 MB y se guardan en el bucket privado `profile-photos`, con permisos por propietario y enlaces temporales. Quitar una foto también evita que vuelva a mostrarse la de Google.

`backend/profile_photos.sql` ya está aplicado. Las pruebas cubren el nombre del registro, los datos iniciales de Google, las ediciones, quitar foto, formatos/tamaño y limpieza al cerrar sesión. La selección de una foto desde la galería requiere comprobación manual en el teléfono.

El asesor de Supabase informa una advertencia de Auth preexistente sobre [protección contra contraseñas filtradas](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection); no se modificó la configuración de contraseñas en este cambio.

1. En la primera visita: **Splash → Bienvenida (3 pantallas) → Crear cuenta**, con correo y contraseña propios. También puedes elegir **Iniciar sesión**.
2. Confirma el correo abriendo el enlace en el mismo teléfono e inicia sesión.
3. Completa tu perfil, guarda una dirección y confirma un pedido desde el carrito.
4. Consulta cada entrega desde **Pedidos**.

El administrador es **20001995david@gmail.com**. Una vez registrado y confirmado el correo, aparece **Cuenta → Administrar Pucallpa Market**.
El permiso se comprueba en PostgreSQL contra el correo confirmado de Auth. Los metadatos editables del usuario no conceden privilegios.
El cliente no tiene botones para simular o adelantar entregas. El operador las avanza desde administración.

## Bienvenida y acceso con Google en Android

El splash y el icono usan la misma bolsa con la «P» de Pucallpa. El flujo es **Splash → Bienvenida → Registro / inicio de sesión → Mercado**. Se requiere autenticación para entrar. La bienvenida se completa una sola vez por dispositivo (clave `pucallpa_market_onboarding_v2`); las instalaciones que completaron la versión anterior la verán de nuevo si no tienen sesión. En aperturas posteriores: splash y acceso, o entrada directa si la sesión sigue activa.

Registro, acceso y recuperación tienen su propia pantalla, sin carrito ni pestañas. Crear una cuenta sin sesión mantiene la pantalla de confirmación del correo. Un enlace o código de recuperación exige guardar la nueva contraseña antes de entrar. Cerrar sesión o perderla destruye las rutas protegidas y vuelve al acceso; Atrás no permite regresar al catálogo. Los carritos se restauran únicamente para la cuenta conectada; no se migran carritos de invitados.

El logo editable está en `assets/brand/pucallpa-market.svg`; el exportador Windows es `tools/export_brand.ps1`.

El registro por correo y el acceso con Google están activos. Android utiliza el selector nativo de cuentas (Credential Manager mediante `google_sign_in`) e intercambia su ID token con Supabase. El mercado se abre únicamente al recibir una sesión de Supabase. El usuario confirmó en el teléfono conectado que el selector nativo abrió y lo llevó al mercado.

Configuración ya aplicada, sin necesidad de volver a crear los clientes:

- Proyecto de [Google Auth Platform](https://console.cloud.google.com/auth/clients?project=pucallpa-market): `pucallpa-market`, nombre **Pucallpa Market**.
- Cliente Web / Supabase: `340077075821-r4d955b8j37fdkoc4d6qbp6t2fcp50f3.apps.googleusercontent.com`.
- Cliente Android de desarrollo: `340077075821-6rp904vskr2vdgnj4gonlv98ad63hfr5.apps.googleusercontent.com`.
- Paquete: `com.pucallpamarket.app`. Firma SHA-1: `2E:59:6A:29:3D:AC:91:4E:B6:71:D5:11:9C:56:5E:2D:60:1F:34:7C`.
- Callback Web: `https://jdxezwayxhtpxxrelfiu.supabase.co/auth/v1/callback`.
- Ambos IDs están registrados en el [proveedor Google de Supabase](https://supabase.com/dashboard/project/jdxezwayxhtpxxrelfiu/auth/providers?provider=Google), con Web primero. El secreto está guardado únicamente en Supabase; no se incluye en Flutter ni en este repositorio.
- Las comprobaciones de nonce siguen activas y se requiere correo. El consentimiento es externo en modo **Prueba**, con **20001995david@gmail.com** agregado como usuario de prueba y contacto de soporte.

El ID Web público ya es el valor predeterminado en `lib/native_google.dart`. `flutter run -d DMPNMFOZ6HL7W8UC` conserva Google activo. Para otro entorno se puede sustituir usando `--dart-define=GOOGLE_WEB_CLIENT_ID=ID_WEB_REAL`; ese ID también debe estar autorizado por el Supabase de destino.

Para probar otras cuentas mientras Google esté en modo Prueba, agrégalas a **Google Auth Platform → Público → Usuarios de prueba**. Antes de distribuir mediante Google Play registra su firma de distribución y revisa la publicación del consentimiento. Web sigue ofreciendo acceso por correo.

Verificación: el conjunto actual incluye 22 pruebas Flutter, incluidas cinco del selector nativo/intercambio del token (éxito, cancelación, token ausente, rechazo y respuesta sin sesión), más la prueba real del usuario en Android para Google.

Referencia: [integración del SDK Android de Flutter](https://pub.dev/packages/google_sign_in_android) y [validación del token con Supabase](https://supabase.com/docs/reference/dart/auth-signinwithidtoken).

## Alcance del piloto

Los 3 comercios y 7 productos iniciales son un catálogo piloto editable. No hay integración con sistemas externos de vendedores ni reparto contratado.
El operador recibe y gestiona los pedidos desde el panel. Cada comercio genera una entrega; la comida puede avanzar sin esperar al resto.
Las zonas iniciales son Centro (S/ 4 por comercio) y Yarinacocha (S/ 6 por comercio). Validar tarifas, cobertura y estimaciones antes de invitar clientes externos.

**Pagos pospuestos:** los pedidos tienen `payment_status = deferred`. No hay tarjetas ficticias, saldo, recargas ni venta de suscripciones.
Se cobra el precio regular en el resumen salvo que exista una membresía vigente en el servidor. Los precios de miembro son referenciales mientras no se habiliten las suscripciones.

**Confirmaciones por correo:** el remitente predeterminado de Supabase es de prueba. Para admitir clientes externos:

1. Verifica un remitente o dominio de Pucallpa Market con un proveedor de correo transaccional. Completa los registros DNS que indique el proveedor.
2. En [SMTP de Pucallpa Market](https://supabase.com/dashboard/project/jdxezwayxhtpxxrelfiu/auth/smtp), habilita SMTP personalizado e introduce el remitente verificado, servidor, puerto y credenciales del proveedor. Guarda el secreto allí; no se usa en Flutter.
3. Prueba con un buzón externo propio: pide el enlace desde **Reenviar confirmación**, comprueba la entrega en el proveedor, abre el mensaje en el mismo dispositivo y verifica que puedes iniciar sesión. Una respuesta aceptada de Auth no acredita entrega al buzón.

Si el reenvío indica que el servicio rechazó la dirección, comprueba el destinatario y el código de Auth antes de volver a intentarlo. Un rechazo por dirección inválida no equivale a un límite de frecuencia ni a un rechazo SMTP. Consulta la [guía de correo de Supabase](https://supabase.com/docs/guides/auth/auth-smtp).
Quedan fuera de esta versión pagos, notificaciones push, ubicación GPS del repartidor y carga de fotografías nuevas (el catálogo usa las imágenes disponibles).
Las vistas cargan los 100 pedidos/solicitudes más recientes; el histórico completo permanece en la base de datos.

## Ejecutar y verificar

```powershell
flutter pub get
flutter test
flutter analyze
flutter run -d DMPNMFOZ6HL7W8UC
flutter build apk --debug
flutter build web
```

- `test/widget_test.dart`: animaciones, adaptación a 320 px, stock, tarifas y compra sin pasarela; revisión del total cuando cambia.
- `test/backend_client_test.dart`: integración HTTP del cliente, recuperación tras perder una respuesta y aislamiento al cambiar de cuenta durante una consulta.
- `test/order_operations_test.dart`: totales y progreso tras rechazos parciales, cancelación de entregas pendientes, lectura de avisos por propietario y adaptación de avisos/formulario de rechazo a 320 px.
- `backend/verify.sql`: pruebas reales de PostgreSQL de precios, stock, idempotencia, cancelación, estados, RLS y administración. Los datos de verificación se revierten con `ROLLBACK`.

## Backend instalado

Proyecto `jdxezwayxhtpxxrelfiu`, organización **1995david-afk's Org**.
Las migraciones de `backend/` ya están aplicadas. Son scripts iniciales; no ejecutarlos nuevamente sobre la misma base. `verify.sql` solo verifica y revierte sus datos.
Todas las tablas públicas tienen RLS. Las operaciones de pedido se validan en funciones privadas que comprueban la identidad.
El cliente contiene únicamente la clave publicable. No contiene claves secretas ni `service_role`.

Redirecciones de Auth: `pucallpamarket://auth-callback`, `http://127.0.0.1:8771`, `http://localhost:8771`.
Añadir la URL exacta cuando se publique una web. El carrito y borrador se guardan por cuenta en el dispositivo; los antiguos pedidos y saldo de la demo no se importan como datos reales.
