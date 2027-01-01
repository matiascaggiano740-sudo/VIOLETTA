# VIOLETTA Android

Aplicación Android de demostración: conserva flujos existentes de venta, productos, caja y ajustes; los cambios de interfaz se aplican sobre ellos, no son una maqueta separada. UI local integrada en `app/src/main/assets/index.html` y cargada por `WebViewAssetLoader` en el origen seguro `appassets.androidplatform.net` (sin INTERNET ni página remota).

## Versión objetivo 0.16.2 (versionCode 18; APK de CI generada)

- Identidad visual propia VIOLETTA, marca del encabezado, vector drawable de launcher y ventana de inicio.
- Barra fija SVG con Inicio, Vender, Productos y Caja; el área segura se incorpora al padding inferior.
- Inicio compacto, estado de caja y acceso directo a las tres tareas.
- Tutorial desplegable encima de la pantalla actual: seis guías paso a paso e ilustraciones vectoriales propias.
- Acceso Soporte a vista tipo chat. Solo crea borradores locales marcados “no enviado”; NO es un servicio en vivo.
- Crear productos con validación de nombre/precio/stock/código; actualización manual del inventario de sesión.
- Escaneo Android de códigos de barras mediante Google Code Scanner; no se agrega permiso de cámara. En Vender, un código ya registrado agrega una unidad al carrito respetando stock; agotados no se agregan. Un código ausente permite iniciar el alta manual, y al guardarlo con stock positivo suma una unidad al carrito.
- La app necesita un teléfono/dispositivo con Google Play services y conexión para descargar/usar el módulo de escaneo; si falta, queda disponible la carga manual.
- Consulta informativa del código en Open Food Facts. El resultado no autocompleta ni guarda nombre, marca, contenido, stock o precio. Si no aparece o no hay conexión, permanece el código y se continúa con alta manual. El comercio carga nombre, stock y precio.
- Consulta online requiere conexión a internet; Open Food Facts es una base pública colaborativa, no una búsqueda integral de toda la web, y puede no tener todos los productos.
- Instrumentation cubre el escaneo en Vender (agregar existente y dar de alta ausente), la consulta informativa del código, el rechazo del autocompletado y el registro/consulta local de un cierre; la suite aún debe correr en un dispositivo/emulador disponible.
- Versión actual del proyecto: 0.16.2 (versionCode 18).
- La configuración de permisos de red se usa solo para la consulta de producto por código; ARCA aún no está conectada.
- Los cierres se guardan en el historial local del dispositivo y se pueden consultar desde Caja. El almacenamiento local no sincroniza a otros dispositivos ni ofrece copia en nube; se puede perder si se borran los datos o se desinstala la app.
- ARCA: se necesita integrar un servicio oficial de facturación, con certificado digital de producción, asociación del certificado al web service y autenticación/autorización WSAA; además hay que validar CUIT, punto de venta, tipos de comprobante, numeración, CAE y vencimiento. La clave privada/certificado no debe ir dentro del APK: hace falta backend HTTPS seguro para emitir y registrar respuestas; homologar antes de producción. Cada comercio debe autorizar la relación desde su Clave Fiscal. Esta app todavía no implementa ninguno de esos pasos ni conserva cierres.
- Referencias oficiales: [WSAA de ARCA](https://www.arca.gob.ar/ws/documentacion/wsaa.asp), [certificados ARCA](https://www.arca.gob.ar/ws/documentacion/certificados.asp) y [ayuda de factura electrónica](https://www.arca.gob.ar/fe/ayuda/webservice.asp). Guía del [Google Code Scanner](https://developers.google.com/ml-kit/vision/barcode-scanning/code-scanner) y [Open Food Facts](https://world.openfoodfacts.org/).
- Configuración conservada: comercio, logo, métodos/descuentos, arqueo, stock, tema y aviso de ARCA.
- Modo tutorial y diálogo participan en el botón Atrás de Android.
- `androidTest` de navegación/flujo en `app/src/androidTest/java/com/example/violetta/ViolettaNavigationTest.kt`.

## Backend de VIOLETTA y pendientes

- Proyecto Supabase propio: `wgpoehliposoaqtwzwor` (región São Paulo, `sa-east-1`). Faro está pausado temporalmente para respetar el límite free y se puede restaurar después.
- Migraciones SQL en `supabase/migrations/`: comercios, membresías de owner/manager/employee, ventas comerciales y cierres, RLS por comercio y reglas de permisos. Tablas creadas con RLS habilitado; todavía no hay filas ni usuarios VIOLETTA.
- La app aún no está conectada a Auth/Supabase: el historial sigue guardándose localmente y los perfiles aún no se pueden administrar desde la interfaz. Antes de usar con empleados hay que implementar login, vincular la sesión con el tenant, invitación/asignación segura de usuarios y sincronización de cierres/ventas; verificar reglas RLS con cuentas de prueba. No poner jamás la service-role key dentro del APK.

## Identidad, actualizaciones y firma

- Package/applicationId conservado: `com.example.violetta`.
- El APK debug de la versión 0.14.0 se firmó con un certificado Android Debug de SHA-256 `C6:DD:4F:24:3A:AA:2F:44:B5:CC:2A:C2:09:4F:F2:81:13:94:AD:85:2F:AD:27:CB:4A:4F:50:C4:B9:39:55:DC`. El nuevo APK debug solo actualiza una instalación previa si el certificado coincide; verificá el APK final. Para distribución directa estable hace falta un keystore release duradero y guardarlo en GitHub Secrets, nunca subirlo al repo. El workflow genera un AAB release de preview firmado con clave debug cuando no hay secretos: sirve para verificar la estructura, NO para subir a Google Play como release de producción. Para Play, configurá `VIOLETTA_RELEASE_STORE`, `VIOLETTA_RELEASE_STORE_PASSWORD`, `VIOLETTA_RELEASE_KEY_ALIAS` y `VIOLETTA_RELEASE_KEY_PASSWORD` con una clave apropiada, o activa Play App Signing y subí un AAB firmado con la upload key correspondiente. Nunca publicar desde esta build preview.
- Esta versión objetivo aumenta versionCode a 18. Para releases posteriores, incrementarlo en cada entrega. Android solo actualiza sobre una instalación si coinciden package y certificado compatible.
- Google Play: compilar un AAB firmado con el keystore de Play/App Signing en una ficha de Play; este workflow genera APK debug para prueba, no publica en Play.
- No descarga ni instala actualizaciones dentro de la app. Las funciones agregadas en 0.16.0 requieren instalar un APK nuevo; la APK 0.15.0 compartida antes no las contiene. La APK 0.16.0 no incluye el último aviso aclaratorio de Vender.

## Build y pruebas

`./gradlew assembleDebug` (JDK 17, Android SDK 35). CI compila APK debug y bundleRelease preview; el AAB preview firmado con debug NO sirve para producción Play. Para un release, aprovisioná un keystore permanente mediante los cuatro secretos VIOLETTA_RELEASE_* descritos arriba (sin commitear secretos) o usa Play App Signing con su upload key y publica en la ficha existente. Instrumentación: `./gradlew connectedDebugAndroidTest` requiere emulador/dispositivo; el workflow actual compila y ejecuta tests unitarios, no afirma QA físico. El proyecto de escaneo y consulta debe pasar el CI nuevo antes de dar APK como verificado.

## Dependencias fuera del APK

- Soporte en vivo: backend autenticado, endpoint HTTPS, persistencia de mensajes, identidades de usuario y panel del propietario. Hoy la UI guarda texto solo como borrador en memoria y lo rotula no enviado.
- ARCA: integración oficial y credenciales del contribuyente/configuración fiscal. Aún no conectada; nunca se simula autorización.
- Persistencia comercial restante: productos, stock y ventas siguen siendo datos demo en memoria; solo ajustes y el historial de cierres están en localStorage.
- Catálogo público de referencia no es completo ni está verificado para cada producto. La pantalla de venta conserva productos demo; no introducirlos como catálogo real.
- Build del proyecto 0.16.2 todavía debe pasar CI y generar nuevo APK/AAB; la última APK entregada no incorpora todavía el escaneo desde Vender.
