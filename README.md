# VIOLETTA Android

Aplicación Android VIOLETTA con interfaz local en WebView y acceso HTTPS a Supabase para autenticación y sincronización. Mantiene la identidad del proyecto existente.

## Versión estable 0.20.0 (versionCode 24)

- Identidad visual propia VIOLETTA, marca del encabezado, vector drawable de launcher y ventana de inicio.
- Barra fija SVG con Inicio, Vender, Productos y Caja; el área segura se incorpora al padding inferior.
- Inicio compacto, estado de caja y acceso directo a las tres tareas.
- Tutorial desplegable encima de la pantalla actual: seis guías paso a paso e ilustraciones vectoriales propias.
- Soporte técnico VIOLETTA: bandeja privada para matiascaggiano740@gmail.com, agrupada por comercio/cuenta, con historial e hilos individuales. Usuario y administrador pueden finalizar; cierre automático tras 24 horas de inactividad. Notificaciones push todavía requieren Firebase/FCM y backend seguro.
- Productos y stock persistentes por comercio en Supabase. Owner/manager crean/actualizan productos y stock; ventas descuentan inventario atómicamente en servidor.
- Escaneo Android de códigos de barras mediante Google Code Scanner; no se agrega permiso de cámara. En Vender, un código ya registrado agrega una unidad al carrito respetando stock; agotados no se agregan. Un código ausente permite iniciar el alta manual, y al guardarlo con stock positivo suma una unidad al carrito.
- La app necesita un teléfono/dispositivo con Google Play services y conexión para descargar/usar el módulo de escaneo; si falta, queda disponible la carga manual.
- Consulta informativa del código en Open Food Facts. El resultado no autocompleta ni guarda nombre, marca, contenido, stock o precio. Si no aparece o no hay conexión, permanece el código y se continúa con alta manual. El comercio carga nombre, stock y precio.
- Consulta online requiere conexión a internet; Open Food Facts es una base pública colaborativa, no una búsqueda integral de toda la web, y puede no tener todos los productos.
- Instrumentación cubre escaneo en Vender, alta manual, consulta de código, tutorial compacto, roles de Ajustes y cierres locales. CI corre unit tests, no instrumentation ni QA física.
- Versión actual del proyecto: 0.19.0 (versionCode 23).
- La app usa Supabase Auth con sesión cifrada en Android Keystore, roles por comercio, invitaciones guardadas y correo prearmado en la app de email del dueño (debe tocar Enviar), ventas y cierres. El invitado crea la cuenta y confirma el email.
- Los cierres se guardan localmente y, al iniciar sesión con encargado, se sincronizan con el proyecto VIOLETTA. Dueño y encargado consultan todos los cierres del comercio; el empleado ve los propios. La copia remota requiere internet y el proyecto gratuito puede pausarse por inactividad.
- ARCA: se necesita integrar un servicio oficial de facturación, con certificado digital de producción, asociación del certificado al web service y autenticación/autorización WSAA; además hay que validar CUIT, punto de venta, tipos de comprobante, numeración, CAE y vencimiento. La clave privada/certificado no debe ir dentro del APK: hace falta backend HTTPS seguro para emitir y registrar respuestas; homologar antes de producción. Cada comercio debe autorizar la relación desde su Clave Fiscal. Esta app todavía no implementa ninguno de esos pasos ni conserva cierres.
- Referencias oficiales: [WSAA de ARCA](https://www.arca.gob.ar/ws/documentacion/wsaa.asp), [certificados ARCA](https://www.arca.gob.ar/ws/documentacion/certificados.asp) y [ayuda de factura electrónica](https://www.arca.gob.ar/fe/ayuda/webservice.asp). Guía del [Google Code Scanner](https://developers.google.com/ml-kit/vision/barcode-scanning/code-scanner) y [Open Food Facts](https://world.openfoodfacts.org/).
- Configuración conservada: comercio, logo, métodos/descuentos, arqueo, stock, tema y aviso de ARCA.
- Tutorial móvil compacto con selector de una guía y panel centrado, sin desplazamiento horizontal. Ajustes visibles para dueño/encargado autenticados; empleado solo conserva cuenta y equipo según rol.
- `androidTest` de navegación/flujo en `app/src/androidTest/java/com/example/violetta/ViolettaNavigationTest.kt`.

## Backend de VIOLETTA y pendientes

- Proyecto Supabase propio: `wgpoehliposoaqtwzwor` (región São Paulo, `sa-east-1`). Faro está pausado temporalmente para respetar el límite free y se puede restaurar después.
- Migraciones SQL en `supabase/migrations/`: comercios, roles, ventas, cierres, invitaciones, productos compartidos, stock atómico y soporte con RLS por comercio.
- El nuevo soporte requiere probarse con la cuenta admin y una cuenta usuaria real. No incluir service-role key ni credencial Firebase servidor dentro del APK.

## Identidad, actualizaciones y firma

- Package/applicationId conservado: `com.example.violetta`.
- Las APK generadas por GitHub Actions ahora usan una clave de firma persistente guardada como secretos protegidos del repositorio. Desde la primera APK firmada con esta clave, las siguientes pueden instalarse como actualización con mismo applicationId, firma y versionCode creciente. Las APK anteriores (0.17.0/0.17.1) tenían firmas temporales distintas: la primera transición requiere desinstalar la anterior y puede borrar datos locales. No hacerlo sin respaldo. El nuevo APK debug solo actualiza una instalación previa si el certificado coincide; verificá el APK final. Para distribución directa estable hace falta un keystore release duradero y guardarlo en GitHub Secrets, nunca subirlo al repo. El workflow genera un AAB release de preview firmado con clave debug cuando no hay secretos: sirve para verificar la estructura, NO para subir a Google Play como release de producción. Para Play, configurá `VIOLETTA_RELEASE_STORE`, `VIOLETTA_RELEASE_STORE_PASSWORD`, `VIOLETTA_RELEASE_KEY_ALIAS` y `VIOLETTA_RELEASE_KEY_PASSWORD` con una clave apropiada, o activa Play App Signing y subí un AAB firmado con la upload key correspondiente. Nunca publicar desde esta build preview.
- La versión estable 0.20.0/versionCode 24 compiló CI. El parche 0.20.2/versionCode 26 corrigió la bandeja admin. 0.21.1/code 28 agrega gastos asociados al turno y cierra contra cifras del servidor; compilar CI antes de distribuir. Incrementar versionCode en cada release. Android solo actualiza sobre una instalación si coinciden package y certificado compatible.
- Google Play: compilar un AAB firmado con el keystore de Play/App Signing en una ficha de Play; este workflow genera APK debug para prueba, no publica en Play.
- No descarga ni instala actualizaciones dentro de la app.

## Build y pruebas

`./gradlew assembleDebug` (JDK 17, Android SDK 35). CI compila APK debug y bundleRelease preview; el AAB preview firmado con debug NO sirve para producción Play. Para un release, aprovisioná un keystore permanente mediante los cuatro secretos VIOLETTA_RELEASE_* descritos arriba (sin commitear secretos) o usa Play App Signing con su upload key y publica en la ficha existente. Instrumentación: `./gradlew connectedDebugAndroidTest` requiere emulador/dispositivo; el workflow actual compila y ejecuta tests unitarios, no afirma QA físico. La cámara, la autenticación y sincronización remota requieren pruebas en dispositivo/cuentas de prueba.

## Dependencias fuera del APK

- Chat y bandeja de soporte de la app usan Supabase y están vinculados solo a la cuenta admin verificada. Push no incluido todavía; necesita aprovisionar Firebase/FCM y función Edge backend con secretos.
- ARCA: integración oficial y credenciales del contribuyente/configuración fiscal. Aún no conectada; nunca se simula autorización.
- Catálogo, stock, ventas y cierres se guardan por sucursal en la nube. Caja/turno en curso y algunos ajustes son locales al dispositivo; la app separa el estado de turno por sucursal. Verificar con varias cuentas/dispositivos antes de confiar en operación real.
- Catálogo público de referencia no es completo ni está verificado para cada producto. La pantalla de venta conserva productos demo; no introducirlos como catálogo real.
- Build estable 0.20.0 pasó CI; 0.21.1 debe pasar CI y generar APK/AAB antes de compartir. CI no ejecuta pruebas instrumentadas Android ni QA física de cámara.
